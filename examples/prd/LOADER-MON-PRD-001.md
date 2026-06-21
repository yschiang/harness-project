# Loader Monitoring PRD

| 欄位 | 值 |
|---|---|
| 編號 | LOADER-MON-PRD-001 |
| 版本 | v0.9 (Draft) |
| 狀態 | 待 review |
| 範疇 | Data loader job 的執行完整性與時效監測 |
| 前置 | 承接「Airflow → K8s CronJob 遷移」評估 |
| 設計細節 | 三層架構、偵測方法論、狀態機 → 見 LOADER-MON-ARCH-001 |

> **約定:** 章節名英文、內容中文;PRD 只回答 what / why,how（架構、演算法、狀態模型）在 Architecture 文件（LOADER-MON-ARCH-001）。

> **術語:** loader 依 queue 可觀測性分兩級——**Class-O**（Observable,queue 深度看得到,可走守恆型偵測）、**Class-P**（Opaque,看不到,只能走 baseline）。詳見 R4。

> **Status & Next Action:** 本文件已達 review 標準,可用於對齊與啟動實作。**下一步不是再改文件,而是執行盤點**——核心不確定性（Class-O / Class-P 實際分佈、各門檻值、SLA 清單）不在文字裡,在那 50 個尚未盤點的 loader 裡。盤點任務見附錄;在盤點完成前,本 PRD 的承重假設（R4 的 25/25、P1/P2）維持「待驗證」狀態。

---

## §0 Context & Premise

### §0.1 Thesis

**背景:** 部門接手約 50 個 Airflow job,面臨抉擇——**完整遷移 Airflow**,或**拆成獨立 job**。完整遷移的代價是運維一套既有 infra 不存在的 tech stack（Airflow scheduler / worker + Postgres metadata DB 等有狀態系統,團隊無人熟悉）;因此選擇**拆成獨立 job**。

但 Airflow 把兩個能力綁在那套重型系統裡——**orchestration**（排程 / 觸發 / 重試）與 **observability**（執行與資料完整性的監測）。拆 job 等於解綁,須在**既有棧內**（K8s + 既有觀測,不新增外來 tech stack）各自重建這兩個能力。其中 orchestration 由 K8s CronJob 承接（**另案**）;**本 PRD 負責 observability 這一半。**

> **命題:** 將 loader 的「成功」定義,從**外殼跑完**（process 沒 crash）擴展為**外殼 OK ＋ 內容物消化乾淨**（該處理的東西全部、準時處理完）,讓任何缺口——沒發車、啟動失敗、內部不完整、滯留、超時——都無法靜默發生;**以此補齊拆 job 後缺失的 observability,使「拆 job 而非遷移 Airflow」成為一條可運維、可信任的路。**

### §0.2 Assumptions

> 攤開「結論賴以成立的假設」,讓它們成為被監看、可被推翻的條件,而非埋沒的隱含前提。每條標明「若不成立會怎樣」。

「拆 job 而非遷移 Airflow」的成本優勢,依賴以下假設成立;**若任一不成立,決策需重審**:

- **P1 遷移改寫最小化** — 將 job 脫離 Airflow 的改寫,限於「抽出獨立 entrypoint + 將 Variables / Connections 換成 ConfigMap / Secret」這類機械性調整,**不涉及重寫 job 的業務邏輯**。（此為拆 job 的固有成本,免不了,但須維持最小。）
- **P2 監測接入不加重負擔** — 補上 observability **不要求**額外改 job:Tier 0/1 零改 code 即覆蓋外殼與 Class-O 內容物,僅 Tier 2 的精確化才動 code,且為漸進、可選。
- **P3 既有棧足以承接** — orchestration（CronJob）與 observability（本 PRD）所需能力,**落在既有 K8s + 觀測棧內**,不需引入外來 tech stack（如 Airflow 所需的 Postgres metadata DB）。

> ⚠️ **若 P1 / P2 不成立**（多數 job 需大規模重寫才能拆出、或監測必須侵入式改造）,「拆 job」成本將逼近甚至超過「遷移 Airflow」,當初取捨應重新評估。P2 / P3 的可達成性由 Solution（§4）的三層架構佐證（零改 code 起步）。

### §0.3 Problem

承上,選擇拆 job 後,Airflow 原本提供的 observability 隨之消失。現行替代監測只看「外殼」,有四個盲區,**各自傷到不同的人**:

| 盲區 | 誰受害 | 怎麼受害 |
|---|---|---|
| 沒看發車 | 維運者 | job 沒被觸發時無任何訊號,整批資料默默沒進來 |
| 發車 ≠ 啟動 | 維運者 | 排程了但沒跑起來,外層看似正常 |
| 外殼成功 ≠ 內容物完整 | 資料下游 | 一次 run 含數百至 1500+ 項目,綠燈但裡面沒全跑完 |
| 跑太久 | 資料下游 | 超時 / 錯過下游時間窗,但缺基準難以定義「太久」 |

**病灶:loader 不是「一個動作」,是「一批 N 個動作」;現行成功定義是「外殼沒爆」而非「裡面 N 個都成了」——此即綠燈謊言。**

### §0.4 Domain Reality

決定整份設計的四項硬約束:

- **R1 痛在資料層** — 真正的痛是「資料不能信」,非單純 crash → 主軸是內容物完整性,外殼只是地基。
- **R2 同質批次** — 批次內 N 個項目同質,完整 = 目的地筆數對得上 → 完整性化約為「數數」。
- **R3 Queue 模式無乾淨分母** — loader 處理「時間窗內 queue 累積的項目」,發車那刻沒有固定「該處理 N 筆」→ 完整性改用守恆型指標,不用「做了÷該做」。
- **R4 Class-O 與 Class-P 各半** — 50 個中約半數 queue 深度可觀測（Class-O）、半數不可（Class-P） → 分級:Class-O 走守恆、Class-P 走聰明 baseline。⚠️ **「各半（25/25）」為待驗證估計,實際分佈待團隊盤點（見 OD-5/7/9、附錄 Provisional Parameters）。**

---

## §1 Users & Core Flow

### §1.1 Users

| 角色 | 在意什麼 |
|---|---|
| **維運者** | loader 有沒有正常跑、出事我能不能即時知道並下鑽排查 |
| **資料下游** | 我依賴的資料今天有沒有完整、準時進來 |
| **Loader owner**（對方部門） | 我的 job 搬過來後還活著嗎、要我配合什麼 |

### §1.2 Core Flow — One Loader Run

只給「一次 run 的時序怎麼走」;各偵測手段的方法論（為何用守恆）見 §4。

```
排程觸發 → 發車 → 啟動 → 消化 queue
                          ├─（Class-O）監測端讀 pending 表 → 算殘留/進出守恆/最舊年齡
                          └─（Class-P）比對分時段 baseline
                     → 殘留趨近 0 且守恆成立 → COMPLETE ✓
```

### §1.3 Anomaly Path — How a Gap Reaches a Human

```
偵測到缺口（殘留>門檻 / 守恆缺口 / 滯留 / 超時 / 未發車）
   → 判定 run 結果（含「部分完成」這個合法結果,見 D-12）
   → 告警分流（依 criticality;同源聚合;Class-P 標降級）
   → 車隊呈現（進異常清單）
   → 維運者下鑽該 run 日誌 → 處置
```

> 一句話:**監測在 run 的每個關卡設檢查點,任何缺口都導向「分流告警 → 車隊可見 → 可下鑽」,杜絕靜默。** （內部狀態模型見 Architecture 文件。）

---

## §2 Success Criteria

### §2.1 Primary Metric

> **靜默缺口事件數 → 0**（綠燈但實際有積壓 / 滯留 / 漏接 / 不完整的次數）。

**量測限制（誠實標註盲區）:** 「靜默缺口」需事後確認,而本部門僅少數 loader 有下游回報。有回報者（少數）用事後校正真量（客訴 / 對帳抓漏網）,可驗證,作校準的金標準樣本;無回報者（多數）只能用代理指標（量攔截到的缺口數）。

> ⚠️ 無回報 loader 的「0」不代表沒缺,只代表偵測沒報;「縮小盲區」列入 roadmap。

衡量週期:以**月**為單位計靜默缺口事件數,目標趨近 0。⚠️ 數值待盤點(見附錄)。

### §2.2 Constraint (Ceiling, Not a Co-Primary Metric)

> **false alarm 率 < 門檻（暫定 < 5%）**。誤報不算主成績,但主指標的追求須在此前提下達成。⚠️ 5% 為模擬暫定值,待團隊盤點現況誤報率後校準（見附錄）。

兩者互斥——偵測太敏感則誤報暴增,太鬆則真缺口溜走;以分級 / 分層調和（Class-O 激進、Class-P 保守）,對外只報一個數。

### §2.3 Leading Indicator

> **守恆覆蓋率 = 可精確偵測（Class-O）的 loader ÷ 50**,25/50 → 50/50;反映 Class-P→Class-O 進度,每週可見動態。

---

## §3 Scope

### §3.1 In Scope

監測載入的**完整性與時效**:發車 / 啟動偵測、批次完整性、滯留偵測、時效守門、告警分流、車隊呈現。

> **範圍邊界提醒:** 本 PRD 只負責「拆 job 後缺失的 observability」。**orchestration（排程 / 觸發 / 重試）由 K8s CronJob 另案承接,不在此 PRD。**

### §3.2 Out-of-Scope

> Scope creep 的解藥是明確寫下「不做什麼」。任何新功能提案,先對照此清單問:這在範圍內,還是又一次 creep?

| 項目 | 裁決 | 理由 |
|---|---|---|
| orchestration（排程 / 觸發 / 重試） | **另案（CronJob）** | 與 observability 是兩個交付,混寫稀釋焦點 |
| 資料內容值正確性（值對不對） | **不做（留 v2）** | 全量驗證需懂語意、必改 code、會暴漲 |
| 全量逐筆驗證 | **不做** | 同上;v2 改以輕量取樣切入 |
| 業務邏輯對錯 | **不做** | 屬 loader 自身職責,非監測職責 |
| 下游如何使用資料 | **不做** | 監測止於「載入」這一步 |
| schema drift 偵測 | **留 v2** | 與取樣式 correctness 一起做 |

**v2 預留門:** correctness 以輕量取樣切入（sampling + 關鍵欄位:非空 / 值域 / schema）,落在 Tier 2（改 code）之後。

---

## §4 Solution

> 此處只給**思路概述**,讓讀者懂解法的方向與精神;完整的架構 matrix、偵測演算法、狀態模型在 Architecture 文件（LOADER-MON-ARCH-001）。

**如何接住四個盲區:** 外殼盲區（沒發車、發車≠啟動）由外部觀察解;內容物盲區（外殼成功≠完整）由守恆型偵測解;時效盲區（跑太久）由時間窗 / SLA 守門解。三者分三層漸進交付,零改 code 起步。

**1. 三層漸進,零改 code 起步:** 監測能力分三層交付——Tier 0 純 K8s 外部觀察即覆蓋外殼與時效（發車 / 啟動 / 時長 / crash / 超時,50 個立即);Tier 1 監測端讀 loader 的 DB,讓 Class-O 拿到內容物完整性,仍不改 code;Tier 2 才改 code,做精確守恆與 Class-P 升級。把需改 code 的部分隔離在最上層,前兩層立即見效。（此處「零改 code」指監測接入;loader 脫離 Airflow 的最小遷移改寫見 P1。）

| Tier | 改 code | 覆蓋 |
|---|---|---|
| Tier 0 | 否 | 外殼 + 時效,50 個全覆蓋,today |
| Tier 1 | 否（連 DB） | Class-O 內容物完整性 |
| Tier 2 | 是 | 精確守恆、Class-P→Class-O 升級 |

**2. 完整性靠「守恆」而非「數總數」:** Queue 模式沒有「該處理 N 筆」的固定分母,故不用「做了÷該做」。Class-O 改看「進出平不平、殘留有沒有清掉、最舊項目卡多久」這類跟系統自身比的守恆指標（天生抗流量波動誤報）;Class-P 看不到 queue,退用分時段 / 動態 baseline（非固定平均,後者正是本部門誤報根因）。Class-O 走守恆、Class-P 走聰明 baseline。

**3. 時效守門:** 對有 SLA 的 loader 偵測是否準時;無 SLA 者偵測執行時長相對基準的異常放大。

> ⚠️ **誠實標註:** Class-P（約半數 loader）的 baseline 偵測本質是降級方案,會有誤報;治本是逐步升級成 Class-O（P3）。Solution 對這半邊提供的是「可用但不精確」的過渡,非終局。

---

## §5 Features & Requirements

> **寫法約定:** 以 feature 分組;每條需求講清楚「**誰 / 做什麼 / 為什麼**」（看得懂優先,不強制 user story 句型）;AC = 驗收條件;標註所在 Tier 與 Class-O / Class-P 差異。**Feature 是分組維度（breakdown 時當 epic 標籤）,不是獨立描述條目。**

**Feature 優先序與風險一覽**（六個 feature 重要性 / 難度不一,此表給全局,細節見下）:

| Feature | 重要性 | 難度 / 風險 | 何時可做 |
|---|---|---|---|
| Shell Monitoring | 中（地基） | 低 | P0,today（零改 code） |
| Digestion Completeness | **高（核心）** | **高**（Class-P 半邊為降級妥協） | P1（Class-O）→ P3（精確化） |
| Stuck-Item Detection | 中 | 中（僅 Class-O 可得） | P1 |
| Timeliness Gate | 中 | 低 | P0 |
| Alert Routing & Noise Reduction | 高（綁 false alarm 約束） | 中 | P1 |
| Fleet Visibility | 中（取代 Airflow UI） | 中（UI 工） | P0 基礎 → 漸進 |

> 一眼判斷:**quick win 是 Shell Monitoring / Timeliness Gate（P0、零改 code）;硬骨頭是 Digestion Completeness（核心且 Class-P 半邊降級）。**

### Shell Monitoring

`Tier 0` · all classes

**為何存在:** 維運者要在 loader 沒發車 / 沒啟動 / crash 時即時知道,以免整批資料默默不見。

| ID | 需求（誰 / 做什麼 / 為什麼） |
|---|---|
| FR-1 | 維運者能在 loader 超過預期排程仍未觸發時收到「未發車」告警,以免漏掉整批。 |
| FR-2 | 系統能區分「已排程」與「已實際啟動」,讓「發車了卻沒跑起來」被偵測到。 |
| FR-3 | 每次 run 的執行時長被記錄,供時長異常判斷。 |
| FR-4 | 每次 run 的終止狀態（正常 / crash / 非零退出）被記錄。 |

**AC:**
- 超過預期間隔未觸發 → 產生「未發車」訊號
- 排程後 N 秒（暫定 5 min ⚠️）未啟動 → 產生「啟動失敗」訊號
- duration、終止狀態可於呈現層查得
- 以上全部不需 loader 改 code（純 K8s / 外部觀察）

### Digestion Completeness

`Tier 1→2`　本 PRD 的核心 feature。

**為何存在:** 資料下游要確認「一次 run 把該處理的 N 個項目全消化了」,而非只是 process 沒掛（綠燈謊言）。

| ID | 需求 | 級別 |
|---|---|---|
| FR-5 | 維運者能在「處理後 queue 殘留 > 健康水位」時收到告警 | Class-O |
| FR-6 | 系統比對時間窗內 enqueue ≈ dequeue,差額超容忍即告警並報缺口量 | Class-O（Tier 2 精確化） |
| FR-7 | Class-P 以分時段 baseline 偵測處理量異常,告警**標註為降級** | Class-P |

**AC:**
- （Class-O）處理窗後 pending 殘留 > 健康水位（暫定 pending < 10 或 < 日均量 1% ⚠️） → 告警
- （Class-O）殘留連續 K 窗（暫定 3 ⚠️）單調上升 → 告警（堆積）
- （Class-O）|enqueue − dequeue| > 容忍 → 告警並報缺口量
- （Class-P）偏離分時段 baseline > X%（暫定 30% ⚠️） → 告警（標降級 / 可能誤報）
- （Class-O）Tier 1 不需改 code（外部讀 DB）;Tier 2 由 loader 吐進出計數精確化

### Stuck-Item Detection

`Tier 1` · Class-O only

**為何存在:** 維運者要抓到「總量看似正常,但有個別項目卡死」這種總數掩蓋不了的漏接。

| ID | 需求 | 級別 |
|---|---|---|
| FR-8 | 系統偵測 queue 內最舊 pending 項目的等待時間超過門檻 | Class-O |

**AC:**
- （Class-O）`MIN(created_at WHERE pending)` 等待 > 門檻（暫定 2× 正常處理週期 ⚠️） → 告警
- Class-P 無 queue 可視,**v1 不提供**,標「待升級後可得」

### Timeliness Gate

`Tier 0+` · all classes

**為何存在:** 資料下游要確保載入趕得上它的時間窗,不是跑完就好,而是「準時跑完」。

| ID | 需求 |
|---|---|
| FR-9 | 設有 SLA 的 loader,系統偵測是否在截止時間前完成 |
| FR-10 | 無 SLA 者,系統偵測 duration 相對近期基準的異常放大 |

**AC:**
- 有 SLA 者未於截止前完成 → 告警
- duration > 近期基準 M 倍（暫定 2× ⚠️） → 告警
- 後果（僅慢 / 將 miss 下游 SLA）於告警中可區分嚴重度

### Alert Routing & Noise Reduction

`cross-tier`

**為何存在:** 維運者已被 false alarm 燒過——50 個 loader 的告警若不分流,會訓練人忽略所有告警,比沒告警更危險（直接綁 §2.2 約束）。

| ID | 需求 |
|---|---|
| FR-11 | 依 loader criticality（high / med / low）決定通知強度與通道 |
| FR-12 | 同一根因導致多 loader 同時告警時,聚合為單一通知 |
| FR-13 | Class-O 採激進門檻、Class-P 採保守門檻,平衡偵測力與誤報 |
| FR-14 | Class-P 告警標明「降級偵測 / 可能誤報」,供收件人判讀 |

**AC:**
- low criticality 不主動推播（僅進呈現層）
- N 個同源失敗 → 收到 1 則聚合通知,非 N 則
- Class-O / Class-P 套用不同門檻 profile
- false alarm 率可量測並對照 §2.2 約束門檻

### Fleet Visibility

`cross-tier`

**為何存在:** 遷離 Airflow 後失去「一頁看完所有 job」的統一視野;維運者要能在單一畫面掌握 50 個 loader,並下鑽排查。

| ID | 需求 |
|---|---|
| FR-15 | 車隊健康總覽:一眼看出 N healthy / M failing / K stale + 整體成功率 |
| FR-16 | 例外驅動:預設只列出異常 loader,健康者不佔視線 |
| FR-17 | 全車隊矩陣:50×狀態色塊（類 Airflow grid）,可下鑽至單次 run |
| FR-18 | 維度篩選:按 team / criticality / 級別（Class-O / Class-P） |

**AC:**
- 單畫面顯示車隊整體健康數字
- 異常清單僅含非健康者,新增第 51 個自動納入
- 矩陣任一格可下鑽至該 run 日誌

---

## §6 Non-Functional Requirements

> 品質要求須逐項想過,不可漏。下列每個面向都給出本專案的要求;不適用者也明寫「不適用」,代表已評估過。（不寫品質正是 scope 蔓延與上線才爆的根源。）

| Quality Aspect | Requirement |
|---|---|
| **Performance / Latency** | 從缺口發生到告警的偵測延遲 < 一個排程週期（暫定 ≤ 15 min ⚠️）;且監測本身不拖慢 loader 執行 |
| **Failure Handling** | **核心**:推送 / 查詢 / 告警故障時,loader 執行**完全不受影響**（監測是觀察者,非依賴） |
| **Scalability** | 偵測 / 告警 / 呈現在 50 個 loader 規模下成立,新增 loader 不需改架構,並可隨 Class-P→Class-O 遷移演進 |
| **Reliability / False Alarm** | false alarm 率維持於 §2.2 約束門檻下（暫定 < 5% ⚠️） |
| **Operability / Dependencies** | 由現有團隊維運;複用現有 K8s + 觀測棧,**不引入新的有狀態系統**、不新增運維負擔（呼應 §0.2 P3） |
| **Adoptability** | 新 loader 套標準封裝即**自動納管**,無需逐一手工設定 |
| **Invasiveness** | 對既有 loader 的修改要求:Tier 0/1 **零修改**,僅 Tier 2 精確化需 loader 配合（呼應 §0.2 P2） |
| **Honesty / Explainability** | 任何降級偵測（Class-P baseline）、觀測盲區（無下游回報）須在告警與呈現層**明確標註**,不讓使用者誤信 |
| **Security / Access** | 不適用（內部監測,沿用既有叢集權限） |

---

## §7 Roadmap

| 階段 | 內容 | 對應 |
|---|---|---|
| P0 立即止血 | Tier 0:50 個外殼監控 + 時效 + 基礎呈現 | Shell Monitoring, Timeliness Gate, Fleet Visibility |
| P1 Class-O 守恆 | Tier 1:Class-O loader（暫估 25 個 ⚠️）接 DB,殘留 / age / 進出 + 告警分流 | Digestion Completeness(Class-O), Stuck-Item Detection, Alert Routing |
| P2 Class-P baseline | Class-P loader（暫估 25 個 ⚠️）啟用分時段 baseline,標降級 | Digestion Completeness(Class-P) |
| P3 精確化 + 升級 | Tier 2:Class-O 改 code 吐進出計數;啟動 Class-P→Class-O 升級 | Digestion Completeness 精確化 |
| P4 盲區治理 | 擴大下游回報覆蓋,讓主指標更可驗證 | §2.3 |
| v2 | 輕量取樣 correctness（sampling + 關鍵欄位） | §3.2 |

**兩條治本曲線並行:** 守恆覆蓋率 25/50→50/50;回報覆蓋率 少數→多數。

---

## §8 Open Decisions

| ID | 決策項 |
|---|---|
| OD-1 | 殘留「趨近 0」健康水位門檻（統一 or 個別） |
| OD-2 | 進出守恆容忍值（絕對 / 比例） |
| OD-3 | PARTIAL 處置:整批重跑 / 補跑缺口 / 按比例 |
| OD-4 | Class-P baseline 演算法（分時段切法 / 動態窗） |
| OD-5 | criticality 分級準則（50 個如何歸 high / med / low） |
| OD-6 | 群發聚合「同源」判定（時間相近 / 共同上游） |
| OD-7 | SLA 來源（哪些有 SLA、誰提供截止時間） |
| OD-8 | 啟動訊號機制（Tier 0 不改 code 如何取得「已啟動」） |
| OD-9 | Class-O pending 表識別欄位（batch_id / 時間範圍 / status 欄） |
| OD-10 | 回報管道納入準則（哪些優先建回報） |

---

## §9 Decision Log

| ID | 決策 | 理由 |
|---|---|---|
| D-0 | 拆 job 而非遷移 Airflow;本 PRD 補 observability 半邊 | 避免運維外來 tech stack（Postgres 等）;orchestration 由 CronJob 另案 |
| D-1 | 痛點定位資料層,非執行層 | 痛是「綠燈但資料不能信」;執行層既有 wrapper 已解 |
| D-2 | 成功 = 外殼 OK + 內容物消化乾淨（兩層） | 外殼仍須監控,內容物疊加其上 |
| D-3 | 批次同質,完整性化約數數 | R2 |
| D-4 | Queue 無乾淨分母,改守恆型指標 | R3 |
| D-5 | Class-O / Class-P 分級:Class-O 守恆、Class-P baseline | R4 |
| D-6 | 三層漸進架構,零改 code 起步 | 立即止血 + 隔離協作成本;佐證 P2 |
| D-7 | 主指標 + 約束（靜默缺口 / false alarm） | 兩者互斥,以分級分層調和 |
| D-8 | 主指標按回報管道分割可驗證性,標盲區 | 無回報的「0」是盲的 |
| D-9 | 過程指標 = 守恆覆蓋率 | 反映 Class-P→Class-O 進度,每週可見 |
| D-10 | 範圍排除 correctness,v2 取樣切入 | 全量必改 code 且暴漲 |
| D-11 | 設計細節（三層 matrix / 偵測演算法 / 狀態機）置於 Architecture,PRD 只留 Solution 概述 | PRD 回答 what / why,how 歸 Architecture,兩者分離 |
| D-12 | 「部分完成」（如 1000 跑了 700）是合法結果,不一律當失敗 | 影響成功判定與處置;處置方式見 OD-3,內部狀態模型見 Architecture |

---

## §10 Appendix — Provisional Parameters

> ⚠️ 下列數值全為**模擬暫定值**,用以讓成功準則 / 偵測門檻可被校準,**非實測基線**。團隊盤點 50 個 loader 後,於此表統一更新,並回填正文對應處。每列指向其待定來源（OD）。

| 參數 | 暫定值 | 用於 | 待定來源 |
|---|---|---|---|
| Class-O / Class-P 分佈 | 25 / 25 | R4 分級、Roadmap P1/P2 工作量 | OD-5 / OD-7 / OD-9 |
| false alarm 率目標 | < 5% | §2.2 約束、NFR 可靠性 | 盤點現況誤報率後校準 |
| 偵測延遲上限 | ≤ 15 min（一個排程週期） | NFR 效能 | OD（依排程週期定） |
| 啟動失敗判定 N | 5 min | Shell Monitoring AC | OD-8 |
| 殘留堆積窗數 K | 3 | Digestion Completeness AC | OD-1 |
| 健康水位門檻 | pending < 10 或 < 日均量 1% | Digestion Completeness AC | OD-1 |
| 進出守恆容忍值 | 待定 | Digestion Completeness AC | OD-2 |
| baseline 偏離 X% | 30% | Digestion Completeness AC（Class-P） | OD-4 |
| 滯留年齡門檻 | 2× 正常處理週期 | Stuck-Item Detection AC | OD-1 |
| duration 異常倍數 M | 2× | Timeliness Gate AC | 盤點各 loader 基線後定 |
| 靜默缺口衡量週期 | 月 | §2.1 主指標 | — |

**盤點任務（交團隊）:** 逐一盤 50 個 loader 的 ① queue 可觀測性（定 Class-O / Class-P）② 是否有 SLA 及截止時間 ③ criticality 分級 ④ pending 表識別欄位 ⑤ 現況誤報率與處理基線。完成後本表所有「暫定 / 待定」轉為實測值,移除正文 ⚠️ 標記。
