# PM-FILECHK-ARCH-001
# 機台復歸文件一致性驗證系統 System Design

| Field | Detail |
|---|---|
| Spec ID | PM-FILECHK-ARCH-001 |
| Status | Draft v0.7 |
| Date | 2026-06-13 |
| 上游文件 | PM-FILECHK-PRD-001 v1.2 |
| 詞彙 | 見 `PM-FILECHK-CONTEXT.md`（glossary 單一真相;本文件只用詞、不定義） |

---

## 1. Architecture Overview

### 1.0 Design Objectives（設計導向；定義以 PRD 為準）

> 完整定義以 PRD 為準：AC 見 §0.1、G1 / G2 見 §2、優先序見 §2.7。本節不重複定義。

本設計服務三項目標，優先序 **AC > G2 > G1**：

1. **AC（絕對約束）**：本系統任何異常或不可用，皆不得導致機台無法 run lot。異常時 fail-open，退回等同未部署本系統之路徑。此約束凌駕其餘兩項。
2. **G2（正確性）**：本可由預驗攔截之壞 recipe，不得因系統異常而漏放；預驗未攔者由 track-in 第二層兜底。
3. **G1（時間，效益目標）**：將文件比對移至機台 up 後背景執行，縮短復歸前等待。**此為本系統存在之理由（metrics）**，常態下全力追求；僅於與 AC / G2 真實衝突時退讓，非可任意犧牲。

> **優先序 ≠ 平時犧牲 G1**：AC > G2 > G1 僅定義**衝突時**之讓步順序，且讓步為最後手段。常態下三者並行追求——分層降級（NFR-9）之用意正是**盡量救援、保住 G1 效益**，而非動輒 fail-open 棄效益。

**設計承接**：fail-open 守 AC，其代價為提高 alarm 機率（傷 G2）；故異常須分層救援、不輕易 fail-open（NFR-9），並嚴格監控、於 fail-open 發生前預警（NFR-10）。決策樹與指標見 §5。

### 1.1 4-step 總覽（先讀此建立時序框架）

本系統為 high zone Conductor 編排之 4-step workflow。機台狀態與各步職責如下：

| Step | 機台狀態 | 做什麼 | 進入下一步之 gate |
|---|---|---|---|
| **1 切 down** | up → **down** | 切 state 到 down，停派工 | dispatcher 已停派該機台 |
| **2 priority 比對** | down | 比對 **priority list**（user config 明確給定之 k 個 recipe）逐項 PASS | priority list 全 PASS |
| **3 切 up** | down → **up** | 切 state 到 up（pre：先註冊 constraint + 暖機 ready 才切，詳 §3.5） | state = up |
| **4 背景預驗** | **up** | 對 golden 全集中未 PASS 之 recipe 按三層優先序（撞未驗 > preempt > FIFO，§3.7）持續預驗，結果寫 Oracle；gate 於 low zone 把關每個 lot 派工（解禁才放行） | **終態：golden 全集全數 PASS → 復歸完成 → 本系統退場（de-register constraint、停預驗、case done），此後下貨回既有 track-in，詳 D11**|

> 各 step 之完整 precheck / procedures / postcheck 見 §3.5（本表為時序速覽，不展開 pre/post 細節）。

> **時序關鍵（避免兩個常見誤解）**：
> - **「up」在 Step 3 切**，非 Step 4。Step 4 是 up *之後* 的穩態。
> - **暖機**邏輯上是 Step 3 之 precheck（gate 住切 up），但物理上其動作（取 lookahead、展開 recipe）**可早至 Step 2 尾段平行啟動**——越早啟動，Step 3 越不卡在等暖機。能否於 Step 2（機台仍 down）取 lookahead，取決於 A1（down 時 lookahead 可得性）。
> - **priority list（Step 2）vs Step 4 lot**：前者 user config 明確給定；後者由 lookahead 動態取得、需展開 lot→recipe（A6）。二者差異僅在**取得方式**（config 給定 vs lookahead 推導）；**正確性保證相同**——全集皆驗、終態全 PASS（FR-22），不分強弱批次。

### 1.2 Context（L0：系統與外部世界）

最外層視角：本系統（High A / Low A）與外部角色（user、tech support、機台、dispatcher、constraint、edge、golden）之關係。跨區細節見 §1.3。

```mermaid
%%{init: {"theme":"neutral", "themeVariables": {"background":"#FFFFFF"}}}%%
flowchart LR
    U([User<br/>equipment engineer]):::ext
    TS([Tech support]):::ext
    subgraph HZ[High Zone · 1 serve 多 low]
        HA[High A · workflow / case 管理]:::ours
    end
    subgraph LZ[Low Zone · critical / 機台 communications]
        LA[Low A · 驗證與機台 domain service]:::ours
        CS[Constraint System<br/>下貨控制點]:::ddisp
        D[Dispatcher<br/>業務優先序來源]:::ddisp
        ES[Edge Server<br/>Low A↔機台中介]:::dedge
        M[機台]:::ext
    end
    U -->|建 case / trigger / 監看| HA
    TS -->|介入 OD-4| HA
    HA ==>|domain service API（比對）· 單向 high→low<br/>含 config-time 查詢| LA
    LA <-->|track-in 比對 / fetch local| ES
    ES <-->|機台協定| M
    HA -->|"註冊 constraint（OD-21 a，High A orchestrate）"| CS
    CS -->|"答「此 lot 解禁沒?」（Low A 答詢）"| LA
    HA -.->|"lookahead 查後續 lot（OD-23 b，High A 直連）"| D
    D -->|派送前詢問| CS
    style HZ fill:#FFFFFF,stroke:#16222C,stroke-width:2px,color:#16222C
    style LZ fill:#FFFFFF,stroke:#16222C,stroke-width:2px,color:#16222C
    classDef ours fill:#1565D8,stroke:#0B3C8C,stroke-width:2px,color:#fff
    classDef dedge fill:#1E8E55,stroke:#0F5C36,stroke-width:2px,color:#fff
    classDef ddisp fill:#E8821E,stroke:#9C5410,stroke-width:2px,color:#fff
    classDef ext fill:#FFFFFF,stroke:#9AA7B0,stroke-width:1px,color:#16222C,stroke-dasharray:4
```

### 1.3 Container（L1：High / Low Zone 內部與介面）

展開兩 zone 內部元件與跨區介面（I1/I2 比對、I6 切 state、constraint、lookahead）。

> **Low A 至少兩個實體部署**（同源比對 code，見 NFR-3、D8）：**新建部署**（Low A Domain Service）做預驗、並答 constraint 之 gate 查詢；**既有 full-auto 部署**負責下貨 track-in、**不與 High A 溝通**。兩部署共用 edge / golden / Oracle。
> - **constraint 兩端分屬不同主體（OD-21 已定 (a)）**：**註冊 / de-register = High A orchestrate**（編排知識歸 High A；high→low，經 High A 跨區 client）；**gate 答詢「此 lot 解禁沒?」= Low A**（讀 Oracle 推導，low zone 內，gate 環自持，C9 不破）。
> - **constraint 接「哪個 Low A 部署」= OD-16（部署設計，待定）**：確定不接 full-auto；「新建部署 vs 另開獨立第三部署」未定（PRD 傾向第三獨立以避 noisy neighbor）。**故部署數至少二、未綁死**——若 OD-16 收斂為第三部署則為三部署。本系統邏輯不綁定特定部署數。

```mermaid
%%{init: {"theme":"neutral", "themeVariables": {"background":"#FFFFFF"}}}%%
flowchart TB
    subgraph HIGH["High Zone（user-facing，1 serve 多 low）"]
        UI[User UI<br/>case / config / diagnosis view]:::ours
        CON[Conductor 服務<br/>workflow 編排 / fan-out 驅動]:::ours
        HAPI[High A Domain API 服務<br/>跨區 client：I1/I2 比對 + constraint 註冊/de-register · 冪等 · 重試]:::ours
        MDB[(MariaDB<br/>workflow 事實權威)]:::ours
        UI --- CON
        CON --- MDB
        CON -->|呼叫（編排時驅動跨區）| HAPI
    end

    subgraph LOW["Low Zone（critical，機台 communications）"]
        LAW[Low A · Domain Service<br/>新建部署：與 High A / constraint 溝通，預驗]:::ours
        LAF[Low A · Full-auto 部署<br/>既有：下貨 track-in，不與 High A 溝通]:::ours
        DIS[Dispatcher]:::ddisp
        CS[Constraint System]:::ddisp
        ES[Edge Server<br/>Low A↔機台唯一中介]:::dedge
        M[機台]:::ext
        GS[(Golden Storage<br/>cloud copy · Low A 持有)]:::ours
        ORA[(Oracle<br/>驗證事實權威 · 兩部署共用)]:::ours
        ES <--> M
        DIS -->|"可派 (機台, lot, recipes)?"| CS
        %% 新建部署：預驗 + 答 constraint gate 查詢 + 共用儲存（註冊改由 High A，見圖下跨區線）
        LAW <-->|fetch local| ES
        LAW --- GS
        LAW --- ORA
        CS -->|"此 lot 解禁沒?（答詢端 = Low A，讀 Oracle）"| LAW
        %% 既有 full-auto 部署：下貨 track-in / 共用儲存，不連 high
        LAF <-->|track-in 比對 / fetch local| ES
        LAF --- GS
        LAF --- ORA
    end

    HAPI ==>|"I1 + I2：比對之跨區通道（本系統新增）"| LAW
    HAPI -->|"註冊 / de-register constraint（OD-21 已定 (a)：High A orchestrate）"| CS
    CON -.->|"lookahead 查後續 lot（OD-23 b 已定：High A 直連；⚠ down 期可得 A1/OD-19）"| DIS
    style HIGH fill:#FFFFFF,stroke:#16222C,stroke-width:2px,color:#16222C
    style LOW fill:#FFFFFF,stroke:#16222C,stroke-width:2px,color:#16222C
    classDef ours fill:#1565D8,stroke:#0B3C8C,stroke-width:2px,color:#fff
    classDef dedge fill:#1E8E55,stroke:#0F5C36,stroke-width:2px,color:#fff
    classDef ddisp fill:#E8821E,stroke:#9C5410,stroke-width:2px,color:#fff
    classDef ext fill:#FFFFFF,stroke:#9AA7B0,stroke-width:1px,color:#16222C,stroke-dasharray:4
```

**High Zone 元件**

| Component | Storage / Tech | Responsibility |
|---|---|---|
| Conductor 服務 | （workflow 引擎） | - 4-step workflow 編排<br/>- fan-out 驅動<br/>- case 管理 |
| High A Domain API 服務 | （無狀態，可多 replica） | - Conductor 之跨區 client（封裝 I1/I2 比對 + constraint 註冊/de-register）<br/>- Idempotency + Retry |
| MariaDB | MariaDB（既有主從） | - workflow / 進度 / audit 事實權威 |

**Low Zone 元件**

| Component | Storage / Tech | Responsibility |
|---|---|---|
| Low A · Domain Service（新建） | Oracle / golden（共用） | - 預驗比對<br/>- 結果寫 Oracle<br/>- 與 High A / constraint 溝通 |
| Low A · Full-auto（既有） | Oracle / golden（共用） | - 下貨 track-in 即時比對<br/>- 不與 High A 溝通 |
| Oracle | Oracle（驗證權威） | - **(機台, recipe) × golden_version** 之驗證結果權威（per-機台、跨機台不共享）<br/>- 兩部署共用 |
| Golden Storage | cloud（Low A 持有） | - recipe 正本（比對基準） |
| Edge Server | （另部門） | - Low A↔機台唯一中介<br/>- fetch local<br/>- 通知 A track-in |
| Dispatcher | （既有） | - 派工<br/>- 派送前詢問 constraint |
| Constraint System | （既有） | - by 機台 id 註冊<br/>- 回答派工 ok / hold |
| 機台 | — | - lot 經 track-in 通過後進入運轉 |

**跨區通訊之失敗行為**（補上圖未表達之降級語意）：

| Flow | Carrier | 失敗時 |
|---|---|---|
| High → Low | High A domain API → Low A domain API（command + pull，Idempotency + Retry，無跨區 queue） | 重試；持續失敗 → 流程無法發起，**不影響在跑的 low zone 把關** |
| Low → High | **無（零出站）**。Step 2 進度由 High A job 寫自己 MariaDB；穩態 view 經 I2 由 High A pull | high pull 失敗 → view stale；**不影響 low zone 把關** |

> **High → Low 之跨區路徑（多條，方向皆 high→low）**：(1) **比對 I1/I2**（經 domain API）、(2) **constraint 註冊 / de-register I3a**（OD-21 (a)，經 High A 跨區 client）、(3) **lookahead I4**（OD-23 (b)，High A 直連 dispatcher）、(4) **機台 state 切換走 I6** 既有積木（不經 domain API，兩控制源協調為既有範疇，見 §3.6 紀律 8）。**C9 保證的是「無 low→high 出站」（方向），而非「單一 high→low 通道」**——gate 答詢（constraint→Low A→Oracle）為 low zone 內、不出站，故不破 C9。

UI stale 判定：穩態 view 靠 High A pull 進度，若 high pull 中斷（超過 X 秒無心跳），UI 顯示 **stale**（資料過時）而非報錯——避免 user 誤判機台卡死。

### 介面總表（Interface Catalog）

本系統跨元件介面之單一定義出處（§1.2 L0、§1.3 圖、§10 trace 之 I# 均引用本表）。**sync/async 之 ⚠ 僅落在我方新加之跨區行為（I3a/I3b/I4）；I1/I2 為我方自主介面、I5/I6 為既有機制（我方只消費）。**

| I# | 介面 | 端點 / 方向 | sync/async | 狀態 |
|---|---|---|---|---|
| **I1** | compare command（觸發單-recipe 比對；Step 2/4） | HAPI → Low A，high→low | async（202 + 內部非同步）；冪等（idem-key） | 本系統自主；async/202/冪等之性質由 ARCH 定（牽動 D3 + 重試正確性）|
| **I2** | status / progress pull（Step 2/4 進度、穩態 view、config-time 存在性查詢、miss log 子查詢） | HAPI → Low A，high→low | pull（輪詢，零 low→high 出站） | 本系統自主；架構性質（pull / 零出站）由 ARCH 定，method 切分屬實作層（見 API spec）|
| **I3a** | constraint 註冊 / de-register | HAPI → CS，high→low | **⚠ 待 CS team** | 方向已定（OD-21 a：High A orchestrate）；同步性待談 |
| **I3b** | constraint gate 查詢「此 lot 解禁沒?」 | CS → Low A，**low zone 內** | **⚠ 待 CS team** | 方向已定（答詢端 = Low A，讀 Oracle 推導）；同步性待談 |
| **I4** | dispatcher lookahead（查後續 N 個 lot，餵 §3.7 優先佇列） | HAPI / Conductor → dispatcher，high→low | **⚠ 待 dispatcher owner** | actor 已定（OD-23 b：High A 直連）；down 期可得性 ⚠ A1/OD-19 |
| **I5** | recipe 內容搬運：fetch local + track-in 即時重比（**永不碰 state**） | Low A ↔ edge ↔機台，low zone 內 | 既有 edge 協定（消費，非我方定義） | 既有 |
| **I6** | 機台 state 控制：切 down/up + 補償 + 讀回（**永不碰 edge**） | workflow 既有積木 →機台（+讀回） | 既有積木（消費，非我方定義） | 既有 |

- **互斥邊界**：機台 state 永不走 edge（I6）；edge 只搬 recipe 內容、永不碰 state（I5）。
- dispatcher → constraint「可派?」為**既有鏈，非本系統介面，不編號**。

---

## 1.5 設計假設（外部前提）

本節列「本設計暫定相信、但須外部證實」之前提，與 §11 / PRD §8 之 OD 區別如下：

- **OD** = **我方**未定之**設計選擇**（決定權在團隊）。
- **本節假設** = **外部世界**未證實之**前提**（決定權在外部 owner；我方只能去問、然後相信或退路）。

每條標【驗證者】（誰能證實／推翻）與【不成立時崩什麼】（破壞半徑）。**假設被推翻 → 對應設計段落須重做**，非微調。

> 下表按維度排列（編號維持原識別碼，僅依維度排序）：
> - **A1–A2**（lookahead 取得）：問得夠遠、順序穩否
> - **A6–A7**（recipe 清單品質）：推得出、與 track-in 一致否
> - **A3 · A5**（內容凍結）：驗後到用之間 local/golden 是否變動（防 TOCTOU）
> - **A4 · A8**（外部 constraint 行為）：timeout 可否 fail-open、生命週期可否自動失效

| ID | Assumption | Consequence if false | Fallback | Status |
|---|---|---|---|---|
| **A1** | dispatcher 一次 lookahead 即可回傳**足夠深**之後續 lot 清單，不需持續追問 | **效能旋鈕（非正確性前提）**：A1 充分 → preempt 提前驗到「即將派」之 recipe → hold 少；A1 不足 → 更多 lot 撞未驗 → **hold 增多**（及 fail-open 暴露面增）。**不影響終態 / 完整性**——終態 = golden 全集全 PASS（D11 / FR-22），由 §3.7 FIFO 墊底兜底、與 lookahead 深度無關 | A1 不足僅損 G1（hold↑）；可改持續 poll（§3.7-alt）提升 preempt 命中、降 hold；**無終態誤判之虞** | 待證實 |
| **A2** | 一次問到之清單，其**派工順序在復歸期間穩定**（機台 up 後不被插單／改派重排） | 靜態拉取優先序保證失效 → 該先驗者未先驗 → gate hold 變多 → 落第二層 fail-open 機會升（鏈見 §5「兩層保證」）→ **G1（加速 up 效益）打折** | 退 §3.7-alt 持續 poll 重建佇列（機制詳 §3.7「順序穩定性」列）| **待證實，風險高** |
| **A6** | **lot→recipe 相依清單「可得」**：給定 lot 能取得其相依 recipe 清單。「可得」與「從何取得」待工程師確認（來源候選見表下註） | **效能旋鈕（非正確性前提）**：A6 服務 **gate（FR-6：lot 之 recipe 是否 PASS）+ preempt 排序**。不足 → 不知「即將派之 lot 需哪些 recipe」→ preempt 排不準 → **hold 增多**。**不影響完整性**——全集清單來自 Oracle 既有（§7.3，非 lot 推導），FIFO 兜底全驗（FR-22）。**取不到於暖機階段（Step 3 pre）當場發現**（loud，相對 A7 之 silent，見 A6/A7 註記）| A6 不足僅損 G1（hold↑）；完整性與終態不受影響 | **待確認（含取得來源）** |
| **A7** | **recipe 清單「完整」**：預驗之 recipe 清單（Oracle 全集 / A6 推導），**與 track-in 時機台實際比對之 recipe 集合一致**（無漏、無多） | **G2 全集正確性漏（非局部）**——清單漏項則該 recipe 未被預驗、gate 放行、track-in 撞未驗 recipe → alarm。**漏項不會當場報錯，要到 track-in 才暴露**（相對 A6 之早而明顯，見 A6/A7 註記）| 無，僅 track-in 地板兜底（alarm 而非 false PASS）。機制詳 A6/A7 註記 | **待確認，風險中高** |
| **A3** | PM 起至復歸完成（**含機台 up 後之背景預驗窗口（Step 4）**），機台 local 與 cloud golden 凍結，不被第三方變動 | TOCTOU（Time-of-Check to Time-of-Use，驗後到用前之變動窗口）成真實風險 → **正確性強保證失效**（golden 於 case 期間發版 → 穿透預驗 + track-in 兩層〔均鎖 V0〕，§2.2）| **同 A5 退路**（因 A3 ⊃ A5，golden 會變必含發版）：退「逐 recipe 鎖版本」+ gate 即時校驗當前 golden——case 級鎖 V0 在 golden 會變時**擋不住**（預驗鎖 V0、gate 亦只知 V0，無人讀當前真實版本），須 gate 即時讀當前版本比對 PASS 是否過期（接 §3.3 / C8）。⚠ **凍結範圍須對齊**：原 OD-13 僅「至復歸完成」，本假設要求涵蓋 up 後窗口 | 待證實（原 OD-13 升級範圍）|
| **A5** | 整個 case 期間（含機台 up 後之背景預驗，Step 4），cloud golden 不發新版（D10 鎖一次 V0 之前提） | D10「case 級鎖版本」失效 | 退「逐 recipe 鎖版本」+ gate 即時讀當前 golden 校驗 PASS 是否過期（同 A3，接 §3.3 / C8）| 待證實 |
| **A4** | constraint 之既有行為符合本系統 gate 模型之**兩前提**：**(i) 註冊才生效**——未註冊之 lot 預設放行（非 always-on 擋），故「Step 3 註冊才開始擋、de-register 後即不擋」成立；**(ii) 故障 fail-open**——constraint / dispatcher 不可用 / timeout 時既有行為可配置為 fail-open（非預設 hold / fail-safe） | **(i) 不成立 → gate 模型垮**：未註冊即擋 → Step 1~2 機台動不了、且未啟用本系統之機台亦受影響（AC 於常態即違反）、D11 de-register 後仍擋（撤不掉）；**(ii) 不成立** → D4/D7 故障期反擋貨（AC 於故障期違反）、§5-e 分支無法落地 | (i) 須改用別的 gate 機制（不能靠 constraint 註冊語意）；(ii) 改 fail-safe 或自建 gate 取代既有 constraint（機制詳 §2 D4/D7）| 待證實（原 OD-11）|
| **A8** | constraint system 提供**自動失效機制**（lease/TTL 或等價）：註冊之 constraint 可經續約過期 / TTL 到期自動清除，不全靠我方主動 de-register | **異常路徑 constraint 清除無外部兜底**——lease（D9 層3）與絕對 TTL（層4）無法靠 constraint 自身落地 → 須我方自建 watchdog（其 zone / liveness / 自我存活為待設計子問題，見 OD-B §4.4） | 我方自建 watchdog：持續檢查我方註冊之 constraint 對應 case 是否已死/逾時，主動 de-register（見 OD-B / D12）| **待確認（constraint owner）；⚠ 預判很可能不支持，watchdog 應預先設計、非備案** |

**通用（跨所有假設）**

> **驗證者（外部依賴清單）**：本表多數假設須**外部** owner 確認——A1/A2 → **dispatcher owner**（A2 另涉製造現場）；A3 → **製造流程 owner**；A4 · A8 → **constraint owner**；A5 → **golden storage / 發版流程 owner**；A7 → **track-in/機台邏輯 owner**；**A6 → 工程師先確認「來源 a/b/c」**（若 (a) 自有映射則我方自決，若 (b) DB/Oracle 或 (c) dispatcher 則牽涉對應 owner）。**A6 之來源一旦定，A7 之同源對象隨之確定。** ⚠ A4 與 A7 之 owner 不同（constraint owner vs 機台邏輯 owner），勿問錯人（A7 之風險與優先序見下「A6 與 A7」條）。**by-owner 聚合索引（含 OD 與介面 ⚠）見 Appendix A。**

> **與 OD 之關係**：原 PRD §8 之 OD-11 / OD-13 為外部前提性質，已在此重列為 A4 / A3（OD-11 對應 **A4(ii)** 故障 fail-open；**A4(i) 註冊才生效無對應 OD，僅此處追蹤**）；OD 表保留其追蹤條目以維持編號連續，但其「外部前提」之性質以本節為準。各假設接續之設計：A3 接 §3.3 / C8（TOCTOU）；A5 接 §3.3 / §3.7 / T5（golden_version 鎖定層級，case 級鎖版本，見 D10）；A4 接 §5 之 e 分支與 §2 D4/D7。

**【lookahead 取得：A1–A2】**

> **A1 vs A2 為兩個獨立假設，勿合併**：A1 是 dispatcher **能力**（問得到多深），A2 是業務**現實**（問到的順序穩不穩）。A1 成立不蘊含 A2 成立——可問到未來 N 個 lot（A1 ✓）但其順序仍被插單打亂（A2 ✗）。「只問一次」此簡化**同時依賴 A1 與 A2**。

**【recipe 清單品質：A6–A7】**

> **A6 來源候選（待工程師確認）**：(a) 本系統自有靜態映射（lot 類型→recipe 集合）、(b) 某 DB / Oracle 對應表、(c) dispatcher 另一 API。⚠ 來源決定 A7 之驗證對象與漏項風險來向。

> **A6 與 A7 正交，且 A7 是 silent 地基（合讀此條）**：A6 量「**有無**」（lot→recipe 清單能否取得，決定 gate / preempt 精度）、A7 量「**對錯**」（取到的與 track-in 實際比的是否一致，決定 G2 有沒有洞）——**二者正交、互不蘊含**（可取到清單 A6 ✓ 但漏項 A7 ✗），應分頭並行確認、勿當單一 pipeline 或遞進層次。**關鍵不對稱**：A6 失敗為 **loud**（展不出清單即刻發現，僅損 gate / preempt 精度 → hold↑，**不影響完整性**）；A7 失敗為 **silent**（清單看似完好實則漏項，至 track-in alarm 才暴露，**打穿全集正確性**）。A7 為何打穿正確性：PRD §2「同一執行者同一邏輯」僅指**比對執行者**同一，**未涵蓋比對清單來源**（預驗清單來自 A6 推導 / Oracle 全集、track-in 清單來自機台既有邏輯）——執行者同一 ≠ 清單同源。故 A7 是全局地基、非局部細節，確認優先序最高（PRD §2 已補述此前提）。

> **完整性不綁 A1 / A2 / A6**：全集驗證完整性（FR-22）來自 Oracle 既有全集（§7.3）+ FIFO 兜底，**與 lookahead 深度 / 順序 / lot→recipe 可得無關**——A1 / A2 / A6 僅影響 hold 率（效能）。「golden 缺檔」由比對之 **FR-5 MISSING** 攔（全集皆驗，不待 track-in）。〔原 config-time 擴存在性檢查（§3.1）已判冗餘待移除，PRD §2.5〕

**【內容凍結：A3 · A5】**

> **A3 與 A5 之關係（勿混）**：A3 = **local + golden 雙邊**凍結（防 TOCTOU 之 *correctness* 前提，範圍「兩邊都不動」）；A5 = **golden 單邊**不發版（「case 級鎖版本」之 *實作簡化* 前提）。**A3 成立蘊含 A5 成立**（雙邊不動 ⊃ golden 不動），反之不然。A5 為 A3 之子集投影，但綁定之設計決定不同（A5 綁鎖定層級、A3 綁 TOCTOU），故獨立編號。實務上若能一次向 owner 確認「PM 復歸全程 local 與 golden 皆凍結」，則 A3 ∧ A5 同時成立，case 級鎖版本安全。

---

## 2. Design Decisions

| ID | Decision | Rationale | Satisfies |
|---|---|---|---|
| D1 | **Invariant 改寫**：由「全部驗完才 up」→「每個 lot 執行前，其相依 recipe 必驗證 PASS」。機台 up（**Step 3 切**）僅代表開始接受派工詢問，correctness 由 **Step 4 之 per-lot gate**（詳 §3.3）保障 | 把驗證 latency 藏進派工佇列，縮短 down-to-up；gate 補回安全性 | G1、FR-6 |
| D2 | **把關環閉合於 low zone**：safety-critical 把關（track-in gate：dispatcher↔constraint↔Low A↔Oracle）零 high zone 依賴。high 不可用時之降級行為見 §3.4 / §6 | 共用單點（1 serve 多 low）絕不允許拖垮 low 把關，且不應擋下貨（AC） | NFR-1 |
| D3 | **跨區通訊嚴格單向**：所有跨區呼叫皆 high→low、**零 low→high 出站**（方向寫死於 topology，不靠自律）。high→low **非單一通道**：比對走 domain service API（I1 冪等 command + I2 pull）、constraint 註冊走 High A 跨區 client（I3a，OD-21 a）、lookahead 走 High A→dispatcher（I4，OD-23 b）、機台 state 走既有積木（I6）；皆無跨區 queue、進度由 high pull。完整路徑見 §1.3 / C9 | 守住 D2；topology 上寫死方向，不靠自律 | NFR-1 |
| D4 | **Fail-open（⚠ 待團隊確認，重要）**：本系統元件（預驗、編排、Low A 比對）不可用 / timeout / 斷線 → **視為「無此功能」、不擋下貨**（gate fail-open；既有 constraint 鏈不可用之 fail-open 見 D7）。**底線**：放行之 lot 進機台時仍經**既有 track-in 比對**（不一致即 alarm），故 fail-open 最壞結果 = 退回「未裝本系統」之狀態，不會比沒裝更糟。**代價**：本系統不可用期間 G2（alarm=0）降級，僅餘 track-in 地板。**不採 fail-safe（hold）**：用本系統故障去擋貨將違反 AC。**fail-open 為分層處理之最後一層**（能救援先救援，見 §5 / NFR-9），非第一反應 | 本系統是預驗加速層、非把關地板；地板是既有 track-in。寧退回地板，不可用故障擋貨 | AC（PRD §0.1）、NFR-1、NFR-9、（G2 降級）|
| D5 | **Auto transition 僅 happy path**：任一 step 失敗 → halt（failed state），不自動前進；機台留 down（Step 3 前）或相依 lot 持續 hold（Step 4）。**halt 之收尾須含 de-register constraint**（若該 case 已註冊；D12 層2）——否則 case 卡 failed 而 constraint 永久掛 | 「全自動」與「故障 fail-open」不打架：step 失敗是 halt（停在 failed，等人），非元件故障之 fail-open（OD-1 待確認 auto-remediate）。halt 不只是停，還須清掉已註冊之 constraint（D12）| FR-2、FR-2.1、D12 |
| D6（proposed） | **逃生門不繞過 track-in 比對**：人可 abort / pause / 手動切 state / 手動標 verified 來解卡脫困，但 lot 進 track-in 時 Low A 仍即時重比，**手動覆寫不影響 track-in 這道地板**。 | 逃生門讓人脫困；track-in 比對為不可拆之地板，保證脫困之代價上限是 **alarm（看得見、可擋）**，而非 **false PASS（壞 lot 靜默進機台）**（OD-5 待拍板） | G2、FR-12、FR-13 |
| D7 | **既有 constraint 鏈不可用 → 同樣 fail-open（與 D4 一致）**：constraint system 本身不可用時，視為「無 constraint」＝ 不擋、照常派工。與 D4 同方向（皆 fail-open），D7 將此原則延伸至**既有 constraint 鏈**（非本系統建之部分）。代價同 D4：此期間僅餘 track-in 既有地板，G2 降級。**依賴既有 dispatcher 行為亦為 fail-open（OD-11，AC 硬前提，待對外確認）** | AC > G2：不得卡 lot | AC、OD-11 |
| D8 | **Low A 雙重身分**：(a) track-in 即時比對＝既有業務前提（lot 進機台本就存在之門，不在 AC 豁免）；(b) 預驗 + 編排＝本系統新建（AC 豁免）。(b) 不可用 → 退回無預驗、不擋；(a) 不可用 → lot 依既有規則無法進機台，不算違反 AC | 釐清「Low A 掛 = 違反 AC?」之歸屬 | AC、NFR-1 |
| D9 | **Constraint 註冊採 lease/TTL**：Step 3 註冊之 constraint 帶租約，由 Low A（或 high job）定期續約；本系統異常 / Low A 死 → 租約過期 → constraint 自動失效 → 回到未註冊（不擋）狀態。避免孤兒 constraint 永久 hold 違反 AC。**此機制依賴 A8（constraint system 須支持 lease）；A8 不成立則退 D12 之 watchdog**。⚠ **續約者尚未定**（「Low A（或 high job）」之「或」待拍板）——續約者決定覆蓋哪種死：僅 Low A 續則漏「High A 死」、僅 high job 續則漏「Low A 死」，須雙邊或加 watchdog 兜（同 §5-f 之 liveness 盲點結構）。實作細節依 constraint owner 提供之機制（OD-15） | 落實 AC：本系統死，gate 須隨之解除 | AC、A8、D12、OD-15 |
| D10 | **golden_version 採 case 級鎖版本**：T5 落地時鎖 `golden_version = V0`（⚠ 此 V0 鎖 / case_local 之**儲存歸屬**待拍：Oracle vs MariaDB，見 §10 T5 註），整個 case 生命週期（含機台 up 後背景預驗，Step 4）皆比對 V0，**不逐 recipe 重取版本**。§3.3 gate / §3.7 去重之「version 相符」檢查保留為**防禦性**（A5 凍結下正常不應觸發），非常態把關路徑。殘餘風險（萬一 golden 仍變動）由 track-in 即時重比兜底（C8）——代價為 alarm 而非 false PASS | **押在 A5**（golden 於 case 生命週期不發版）+ track-in 地板雙層防護；A5 證偽 → 退**逐 recipe 鎖版本**（每 recipe 鎖 + gate 即時校驗，見 A5 破壞半徑） | G2、A5、（逐 recipe 鎖版本為 fallback）|
| D11 | **Step 4 有明確終態：golden 全集全數 PASS 即復歸完成，本系統退場交棒**。終態條件 = 該機台在 Oracle 之 recipe 全集（含本輪用不到者）**全部 PASS**（= PRD FR-22 完整性；**非「第一批 lookahead 比完」**——lookahead 僅定排序、不定終態，見 §3.7）。**復歸期 vs 常態運營為兩階段**：復歸期本系統介入（High A 編排 + 預驗 + gate 加速）；終態後本系統**退場**——(a) **de-register constraint**（by 機台 id，撤復歸期 gate）、(b) 停背景預驗 job、(c) case done。此後 lot 下貨回到**既有 full-auto track-in**（Low A full-auto 比 local vs golden，與 High A 無關，§1.3）——此既有防線一直都在，本系統僅交還棒子。本系統為「復歸加速器」非「常態把關器」。**終態不依賴 lookahead 深度**：全集由 §3.7 三層之 FIFO 墊底掃完、終會驗完，故 A1 不足僅增 hold、**不致過早退場**——A1 由正確性前提降為效能旋鈕（見 §1.5 A1）。**依賴 A4(i)**（註冊才生效）：de-register 能解除 gate 之前提是「未註冊即不擋」，A4(i) 不成立則撤了仍擋、退場形同虛設（見 A4 後果 (i)）。**constraint 之清除採多層兜底，見 D12** | 收掉「無終態 → constraint 永久掛、預驗 job 永久跑」之資源洩漏；明確本系統退場邊界；對齊 FR-22 全驗完整性 | AC、FR-22、A4(i)、D12、OD-2（已定）|
| D12 | **constraint de-register 採多層兜底**（防「Step 4 異常 → de-register 未執行 → constraint 永久掛 → dispatcher 永遠問一個廢 constraint」）。constraint 注冊後插在 dispatcher 派工路徑上，**用完／異常都必須清**。四層：**層1 正常**——D11 終態主動 de-register；**層2 case halt**——D5 halt 之收尾含主動 de-register（見 D5）；**層3 組件死**——lease 續約過期（D9，⚠ 依賴 A8 constraint 支持 lease）；**層4 絕對兜底**——不論前三層因何失效，constraint 終須被清。**層3/層4 依賴 A8（constraint 是否支持 lease/TTL）**：A8 成立 → 用其 lease/TTL；**A8 不成立 → 我方自建 watchdog**：獨立看門狗持續檢查「我方註冊之 constraint 對應 case 是否已死/逾時」，主動 de-register。**watchdog 子問題（待設計）**：(i) zone 歸屬（清 low zone 之 constraint，跨區則經 domain API）、(ii) 判據（case 多久無進展算死）、(iii) watchdog 自身 liveness（誰看門狗）——避免無限套娃，傾向「無狀態 + 短週期掃描 + 多 replica」| 任一異常路徑都不得讓 constraint 永久掛（AC：廢 constraint 雖不直接擋貨，但語意/資源不潔，且若其行為非 fail-open 則反成擋貨來源）| AC、A8、D9、D5、D11 |

---

## 3. 核心流程

### 3.1 Config-time（high zone）

1. User 基於 template create case，設定機台 id + priority recipe list。
2. 系統逐項 check recipe 存在於 cloud storage（cloud 側存在 + 可讀），不存在即擋下。
3. **注意**：config 期僅驗 cloud 側，不代表 runtime PASS。且 config 期所見 cloud 必須與 low zone runtime 比對的 golden 為同一來源 / 同一版本概念（OD-7 相關）。
4. **⚠ 此步待 FR-5 一併重看（PRD §2.5 已判定冗餘，全驗模型下更明確）**——全集皆驗（§7.3 / FR-22），「golden 缺檔」由內容比對之 **FR-5 MISSING** + **FR-16**（Step 4 mismatch 處置）攔下，**獨立存在性檢查不增 coverage**。待 FR-5 三類化落地後移除 / 重整（FR-5 卡 track-in owner，見 §11）。〔原設計：對 lookahead 可達 lot 之 recipe 於 config 階段查 golden 存在性，綁 A6——全驗下此步無必要，存在性由全驗本身 + FR-5 MISSING 覆蓋。〕


```mermaid
%%{init: {"theme":"neutral", "themeVariables": {"background":"#FFFFFF"}}}%%
sequenceDiagram
    autonumber
    actor U as User
    box rgb(234,241,252) High A
        participant C as High A
    end
    box rgb(244,246,248) Low Zone
        participant API as Low A API
        participant G as Golden Storage
    end
    U->>C: 建立 priority list config object（填 recipe 清單）
    loop config job：for each recipe
        C->>API: 查 golden storage（唯讀）
        API->>G: 存在?
        API-->>C: ✓ 存在 / ✗ 不存在
    end
    alt 任一 ✗
        C-->>U: 擋下，標錯誤列（config 不可用於 trigger）
    else 全 ✓
        C-->>U: config object 就緒，可供 trigger
    end
```
### 3.2 Runtime：4-step auto transition

```mermaid
%%{init: {"theme":"neutral", "themeVariables": {"background":"#FFFFFF"}}}%%
sequenceDiagram
    actor U as User
    box rgb(234,241,252) High A（Conductor + domain API + MariaDB）
        participant C as High A
    end
    box rgb(244,246,248) Low Zone
        participant A as Low A + Oracle
        participant ES as Edge
        participant D as Dispatcher
        participant CS as Constraint
        participant M as 機台
    end

    U->>C: trigger case
    C->>A: trigger 重查 priority list golden 存在性（FR-19，不沿用 config-time 結果）
    A-->>C: 全存在 → 續行 / 任一缺檔 → 擋下（不切 down）
    C->>C: step1 切 down（workflow 既有積木，自有路徑→機台）
    Note over C,A: Step 2：起 job，自 MariaDB 取 priority list
    C->>C: retrieve priority list（MariaDB）
    loop step2 job：4 threads 並發 for each recipe
        C->>A: compare(doc_i)
        A->>ES: 取 local（經 edge）→ 單-recipe 比對
        A-->>C: PASS / MISMATCH
        C->>C: 寫 MariaDB（進度+結果，不寫 Oracle）
        break 任一 MISMATCH（⚠ 暫定 fail-fast）
            C->>C: 停派新 recipe；in-flight 跑完或 T_compare 逾時（結果棄置）→ step2 failed → halt
        end
    end
    Note over C: join：全 PASS → 續行 / MISMATCH → halt（D5）
    Note over C,CS: Step 3 pre-steps（兩項並行，皆 ready 才切 up）
    par 註冊 constraint（High A 直連，OD-21 (a)）
        C->>CS: step3.precheck-a：註冊 constraint（by 機台 id）
        CS-->>C: 讀回確認生效 → ready
    and 暖機
        C->>C: step3.precheck-b：啟動背景預驗 job
        C->>D: prefetch lookahead（取後續 N 個 lot，OD-23 b：High A 直連，⚠ OD-19）
        Note over C,D: ready = job 已啟動且 lookahead 已取得（非等預驗跑完）
    end
    C->>C: step3 切 up（workflow 既有積木，自有路徑→機台）
    C->>A: step4.activate：啟用背景預驗 job（workflow 結束，但 case 尚未 done）
    Note over C,M: 穩態：背景預驗 ‖ track-in gate 並行運轉（gate 全程不停）
    par 背景預驗 job：4 threads 持續分發
        C->>D: 查 lookahead（後續 N 個 lot）→ 排優先佇列
        C->>A: compare(recipe)
        A->>A: 比對 → Low A 就地寫 Oracle（PASS+version）
    and track-in gate（low zone 自持）
        D->>CS: 可派?
        CS->>A: 此 lot 解禁沒?（A 查 Oracle：相依 recipe 全 PASS 才解禁）
        CS-->>D: ok / hold
        Note over D,ES: ok → lot released，進入 track-in
        ES->>M: track-in 通過 → lot 進機台 / 不一致 → alarm
    end
    Note over C,A: ▼ 終態偵測：golden 全集全數 PASS（D11 / FR-22；狀態機見 §4.1）
    A-->>C: 全集全 PASS（終態條件達成）
    C->>CS: 退場收尾①：de-register constraint（撤復歸期 gate，D12 層1；High A 直連，OD-21 (a)）
    C->>C: 退場收尾②：停背景預驗 job
    C->>C: case done（交棒回既有 full-auto track-in，D11）
    Note over C,M: 此後下貨僅經既有 track-in（Low A full-auto 比 local vs golden，與 High A 無關）
```

### 3.3 Per-lot gate 細節

**Gate 語意（解禁模型）**：constraint 持有「lot → 是否仍受 constraint（鎖）」。dispatcher 派送前問 constraint「可派?」；constraint 轉問 **Low A「此 lot 解禁沒?」**；Low A **依 Oracle 推導**——該 lot 之**所有相依 recipe 在 Oracle 全 PASS = 解禁**，否則 hold。constraint 自身不直接讀 Oracle，由 Low A 推導後回答。

- Constraint 註冊：by 機台 id，於 **Step 3 pre**（切 up 前）由 **High A orchestrate**（OD-21 (a)：High A 經跨區 client 直連 constraint；Low A 不參與註冊，僅答 gate 查詢）。
- 詢問語意：request-reply，明確 timeout；**timeout / constraint 不可用 → fail-open**（視為無 constraint、不擋；D4/D7，⚠ 待團隊確認）。底線為既有 track-in 比對。
- 回答依據：Oracle 中 verification status 表，**綁 golden/manifest version**。version 不符視為未驗證（防 TOCTOU——constraint 回 ok 到 lot 進機台之間，local recipe 或 golden 任何變動都會使舊結果失效）。**鎖定層級採 D10 case 級鎖版本（鎖 V0）**：A5 凍結下 Oracle 紀錄之 version 恆等於 V0，此檢查為**防禦性**（正常不觸發）；A5 證偽則此檢查升為必要把關（逐 recipe 鎖版本，gate 須即時取當前 golden version 比對）。

### 3.4 Step 4 背景預驗與 gate 的關係

Low A 比對服務為**單-recipe**：一次呼叫只比一個 recipe。「比 N 個」之迴圈在 **high zone job**，由 job 依 dispatcher 後續 lot 順序，逐 recipe 呼叫 Low A 分發（並發上限 2–4，見 §3.6）。

兩個動作須分清，這是 Step 4 的核心：
- **背景預驗**（high job 持續分發）：主動將後續 lot 之相依 recipe 比好、PASS 寫入 Oracle。
- **track-in gate**（low zone）：dispatcher 派送前 → constraint → Low A **只讀 Oracle** 既有 PASS 紀錄即時推導 ok/hold，不觸發比對。

關係：背景預驗寫的 PASS 紀錄，正是 gate 放行的依據。預驗追上派工 → lot 命中 PASS → ok → 派送；預驗未追上 → Oracle 無紀錄 → gate hold → lot 不派送（此為「lot 尚未驗完」之正常等待，非元件故障；故障走 D4 fail-open）。

**穩態自持邊界（D2 之適用範圍）**：Step 4 之背景預驗迴圈在 high zone，故 high zone 不可用時背景預驗停止。此時退回「未導入本系統前」的把關方式——**lot 進機台時仍走既有 track-in 比對**（edge 觸發 Low A 即時比 local vs golden，不一致即 alarm）。即：失去的是「預先驗證」之效益，**既有 track-in 比對地板不受影響、驗證不中斷**。結論：high zone 於 Step 4 不可用 = 失去預驗效益、退回既有把關（安全態），非危險。D2「low zone 自持」之強保證涵蓋 **track-in gate 與既有比對**，不涵蓋 **本系統新增之背景預驗迴圈**（該迴圈停止僅損效益，不損安全）。

目標仍為**背景預驗速度穩定超前派工速度**，使 gate 幾乎不擋人；受並發上限（2–4）與資源競爭（OD-12）約束。

### 3.5 Step Precheck / Procedures / Postcheck（承 PRD FR-2.1）

| Step | Precheck (gate to start) | Procedures | Postcheck (gate to transition) |
|---|---|---|---|
| **1 切 down** | case config 有效（機台 id 存在）；**trigger 時重查 priority list 之 golden 存在性（FR-19，不沿用 config-time 結果；任一缺檔則擋、不切 down）**；機台當前狀態允許切 down（讀 state） | 切機台 state → down，走 **workflow 既有積木（I6）**——非 domain API / 非 Low A / 非 edge | **讀回確認 state = down（I6）**；dispatcher 已停派該機台 |
| **2 priority 比對** | Step 1 postcheck = down 已確認；golden version 已鎖定（case 級 V0）且 low zone 可取得 | high job 依 priority list 逐 recipe 經 **I1（compare command）/ I2（progress pull）** 呼叫 Low A 單-recipe 比對（並發 2–4，NFR-11 上限內；Low A 內部 fetch local 經 **I5**）；結果回 Conductor，**Conductor 寫 MariaDB [M]**（進度+結果，High A 自用，**不寫 Oracle**；§7.1。HAPI 只傳訊不碰 DB；Low A 不寫）。任一**不一致**（⚠ **現僅 PASS/MISMATCH 兩態；MISSING/EXTRA 三類化 = FR-5，未落地，見 §11**）→ fail-fast halt（⚠ A/B 待定 OD-1） | list 全數 PASS、零不一致 |
| **3 切 up**（pre 兩項並行，皆 ready 才切） | Step 2 postcheck = 全 PASS；並行兩項：<br/>**(a) 暖機**——背景預驗 job 起 + lookahead 已取得（經 **I4**，High A 直連 dispatcher，OD-23 b）；**可提早至 Step 2 末平行啟動**（⚠ down 期 lookahead 可得性 + 跨區路可通 → **dispatcher owner**：A1 / OD-19 / OD-23 feasibility；不可得則退「up 後才暖機」）<br/>**(b) 註冊 constraint**——經 **I3a**（High A orchestrate，OD-21 a）+ 讀回確認生效（⚠ sync/async 待 **CS team**）；**維持 Step 3 pre，不隨 (a) 提早** | 切機台 state → up，走 **workflow 既有積木（I6）** | **讀回確認 state = up（I6）** |
| **4 背景預驗** | 機台 = up（讀 state）；dispatcher 可詢問 | high job 對 golden 全集中未 PASS 之 recipe 排三層優先序（撞未驗 > preempt〔問 dispatcher 後續 lot，經 **I4**〕 > FIFO）→ 逐 recipe 經 **I1/I2** 呼叫 Low A 預驗 → **Low A 就地寫 Oracle [O]**（鍵 (機台,recipe)，綁 version）；low zone gate（**I3b**）持續運作 | **終態 = golden 全集全數 PASS**（FR-22 完整性；終態不依賴 lookahead 深度，A1 僅影響 hold，見 D11）→ 退場收尾：**de-register constraint（I3a）** + 停背景預驗 job + case done，交棒回既有 track-in（D11）|

> 關鍵：Step 3 pre 兩項並行前置之**時機不同**：(a) **暖機**（啟背景預驗 + 取 lookahead via I4）——若 up 後才暖機則 gate 撲空；暖機「就緒」= job 已啟動且 lookahead 已取得（**非**等預驗跑完，否則切 up 又卡）。**(a) 可提早至 Step 2 末啟動**（越早 Step 3 越不卡等暖機），惟須 down 期 lookahead 可得（⚠ A1/OD-19，dispatcher owner；不可得退「up 後才暖機」）。(b) **註冊 constraint**（via I3a）——若先 up 才註冊存在派出未驗證 lot 之空窗（直通 alarm）；**註冊維持 Step 3 pre、不隨 (a) 提早**（編排知識歸 High A，OD-21 a）。

任一 precheck / postcheck 失敗 → 依 D5 halt，不自動前進。

### 3.6 Workflow Task Decomposition（worker 切法）

前提：worker 在 high zone（Workflow 層），執行體在 low zone。Workflow **不直接跨區**——所有 I1/I2 呼叫經 **High A domain API**（跨區 client，集中 Idempotency + Retry）。Worker 不做 compute，只「呼叫 High A domain API + 推進狀態」。I1 為 async（202 + 內部非同步），故每個機台動作天然拆為**觸發 + 等待**兩段。Low A 比對為單-recipe，故 Step 2/4 的「比 N 個」為 **high job 的 fan-out 迴圈**。

```
step1.setState(down) → step2.compareAll → step3.precheck(查 constraint ready)
   → step3.setState(up) → step4.activate → DONE(case done, D11)
                                              ↓
                  (step4 背景預驗 job 持續分發至全集驗完，獨立於本 workflow task、惟受 case 生命週期框住)

  step1/step3.setState：workflow 既有積木，自有路徑切機台 state，不經 domain API / Low A / edge
  step2.compareAll：單一 worker 取得 job，job 內部 thread pool（4 threads）並發處理 priority list 之 recipes，
                    每個 recipe 經 High A domain API 呼叫 Low A 單-recipe 比對
  step4：背景預驗 job 同模式（worker + 內部 threads）持續分發
```

| Task | Type | Responsibility | Failure / Retry |
|---|---|---|---|
| `step1.setState(down)` | SIMPLE | **workflow 既有積木**，自有路徑切機台→ down；不經 domain API / Low A | 既有積木之既有重試/確認語意 |
| `step2.compareAll` | SIMPLE（worker） | **單一 worker 取得 job**；自 MariaDB 取 priority list；thread pool（4 threads）並發 for-each recipes，每 recipe 經 domain API 呼叫 Low A 單-recipe 比對 → 結果寫 MariaDB | 單 recipe 技術失敗 → job 內重試（冪等鍵）；**任一 recipe MISMATCH → fail-fast：停派佇列中尚未開始之 recipe；已在 flight 之 sibling thread 因 Low A 無即時中斷能力（§6.1）只能跑完或 T_compare 逾時，其結果棄置 → job 失敗 → halt（D5）**（⚠ 暫定 A，待確認）；MISMATCH 為業務失敗，不 retry 比對 |
| `step3.precheck` | SIMPLE | **(a) 暖機**：啟動背景預驗 job + prefetch lookahead（I4，High A→dispatcher，OD-23 b）；**(b) 註冊 constraint**（I3a，High A→CS，OD-21 a）+ 讀回確認生效 | 任一未 ready → 不前進（halt）；查詢失敗 = liveness |
| `step3.setState(up)` | SIMPLE | **workflow 既有積木**，自有路徑切機台→ up；不經 domain API / Low A | 既有積木之既有語意 |
| `step4.activate` | SIMPLE | 經 domain API 啟用背景預驗 job + 標 case done | 成功即 workflow 結束 |
| `abort.compensate` | SIMPLE | terminate 觸發；以 step1 既有積木確保 down | 對齊 TA1/TA2 |

紀律（八條）：
1. **`*.trigger` / `compare` 必須冪等**（idem-key = case+step+recipe+attempt），low zone 去重；Conductor retry 不得造成重切 state / 重啟比對。
2. **並發 = job 內部 thread pool size（4 threads）= Low A 並發上限（2–4）**。step2.compareAll 與 step4 背景 job 皆為單一 worker + 內部 threads；thread 數受 Low A 單-recipe 服務可承受並發之硬限，超過會壓垮。
3. **技術失敗 vs 業務失敗分流**：API timeout 等靠 retryCount；比對 MISMATCH 由 task 回 status=failed 走 failure path。混用會導致「比對不過卻一直重打 low zone」。
4. **WAIT/poll timeout 僅為 liveness**：high 等太久 → case stalled + 通知，**不**推斷 low 失敗、**不**動機台 state（NFR-1）。
5. **進度來源 = job 自身**：迴圈在 high job，diagnosis view 直接取 job 執行狀態（比到第幾個、每個耗時），不需 low→high 上報。
6. **Step 4 fire-and-leave**：`step4.activate` 啟動背景預驗 job 後 **workflow（4-step template）task 結束**，但 **case 仍 RUNNING（尚未 done）**——case 至 golden 全集全 PASS 始 → TERMINATING → DONE（D11 / §4.1）。背景預驗 job 由 case 持有、跑至全集驗完即停（**非永久穩態**），**無 `step4.monitor` 之類常駐 workflow task**（fire-and-leave 指脫離 workflow step 編排、**非脫離 case 生命週期**）。job 之擁有 / 全集終態偵測歸屬見 **OD-14**。
7. **Abort = signal 非 task**：以 Conductor terminate + `abort.compensate` 補償（以既有積木確保 down），可於任意 step 中斷。
8. **State 切換與比對分流**：step1/step3 切機台 state 走 workflow 既有積木之既有路徑（非 domain API、非 Low A、非 edge）；compare（step2/step4）經 domain API → Low A（I1/I2）。**註冊 constraint（I3a，High A→CS）與 lookahead（I4，High A→dispatcher）為另兩條跨區路徑、不經 domain API**（皆 high→low，見 D3 / §1.3）。機台 state 因此存在兩條控制源（workflow 既有路 + 既有 full-auto），兩者協調為既有範疇。

> ⚠ **待確認（OD-1 子項）**：step2 內部遇 MISMATCH 之行為。暫定 **A：fail-fast**（停派佇列中尚未開始之 recipe；in-flight sibling 因 Low A 無即時中斷能力（§6.1）只能跑完或 T_compare 逾時 → halt）。替代 **B：collect-all**（比完所有 recipes、彙總全部 diff 一次回報再 halt）。B 對「全部一致才 up」之場景往返較少（user 一次看完所有壞檔），但單輪耗時較長。**A 之一個隱性代價**：因 in-flight sibling 在 MISMATCH 後仍跑完，A 回報之 diff 清單 = 觸發之 MISMATCH + 該批 in-flight 碰巧完成者，**清單邊界依 thread 時序而非確定**（B 之清單恆完整）；故 A 省時間但 diff 不完整且不可重現，B 反之。待 J 拍板。

> Step 4 背景預驗 job 之歸屬待定（OD-14）：它在 high zone、獨立於 workflow step 編排（fire-and-leave），但**受 case 生命週期框住**（case RUNNING 期間跑、全集全 PASS 即停）。是另一條長駐 Conductor workflow、或 high zone 獨立排程服務，須拍板——決定「**S4 期間誰持有預驗分發 + 誰偵測『全集全 PASS』終態以觸發 case 退場**」（非「case done 後」——case 未 done 時 job 即在跑）。

---

### 3.7 Step 4 優先序實作（基於 dispatcher lookahead）

**這節要解什麼**：Step 4 是 up 後的背景預驗，機台已在生產，預驗在背景跑、由運轉時間吸收。問題在於待驗 recipe 眾多，而「先驗哪個」直接決定成敗——順序若錯，dispatcher 此刻要派的 lot 其相依 recipe 尚未驗好，gate 只能 hold，於是擋住派工、G1 加速效益打折。因此需要「優先序」：讓即將被派的 lot 之 recipe 優先驗，使驗證穩定超前派工，gate 幾乎不擋人。本節即此優先序之實作。

優先序的排序依據，來自 dispatcher 的 lookahead（可查後續 N 個即將派送之 lot，OD-17 確認既有能力）。但有個限制要先記住：lookahead 只回 `lot + 機台 id`，**不回 recipe 清單**——故 lot→recipe 之展開須另尋來源（見 §1.5 A6 候選 a/b/c）。

環繞此目標，本節依序回答四件事：**§3.7.1** 排序依據怎麼取（lookahead 取得策略）、**§3.7.2** 已被 gate 擋下的 lot 如何補驗插隊（gate-miss log 與雙來源佇列）、**§3.7.3** thread 如何調度、卡住怎麼辦（調度與搶占語意）、**§3.7.4** 何時啟動才不撲空（暖機時機）。

#### 3.7.1 工作集與三層優先序

> **工作集 = golden 全集**（該機台在 Oracle 之所有 recipe，含本輪用不到者）；背景對全集中**未 PASS** 之 recipe 持續比對，至全集驗完（終態 = 全集全 PASS，D11 / FR-22）。**lookahead 不定義工作集、只定義 preempt 之排序。**

**三層優先序（高 → 低）**：
1. **撞未驗插隊（反應式，最高）**：已被 gate 擋下（lot 要派、recipe 未 PASS）之 recipe → 拉最高優先趕驗（gate-miss log，§3.7.2 / FR-7.1）。
2. **lookahead preempt（預測式）**：dispatcher lookahead 之「即將派」lot 之相依 recipe → 搶先比，使派到時多半已 PASS（壓 hold）。
3. **其餘全集 FIFO（墊底）**：全集中無派工壓力之 recipe（含用不到者）→ 穩定掃完，服務 G2 完整性。**僅此層為「最終全驗」之保證；層 1+2 為 G1 加速。**

> **速率**：層 1+2（有派工壓力）須跟上派工速率，否則要下之貨 gate hold；**層 3 無此壓力**（無 lot 等待），僅受「case 內全集比完」約束（影響 constraint window，§2.5 tradeoff）。

**lookahead 取得策略（preempt 層之排序來源）**：

> **依 §1.5 A1 / A2 採「一次拉取（靜態快照）」**：暖機時向 dispatcher 問一次 lookahead，取足夠深（A1）順序穩（A2）之清單，定 preempt 排序，不於背景持續追問。v1 簡化，條件 = A1 ∧ A2。**A1 不足僅使 preempt 命中低 → hold 增多，不影響完整性**（全集由層 3 FIFO 兜底）。
>
> ⚠ **A2 證偽（up 後吃插單 / 改派）→ §3.7-alt（持續 poll）**：靜態快照順序失效，改週期性重拉 lookahead 重建 preempt 排序，新增 pull 週期 T 旋鈕。判準：「gate hold 中 lot 不在快照前段」之發生率。**A2 未證實前不得寫死靜態快照為唯一路徑。**

**recipe 為獨立比對個體（不去重）**：每個 `(機台, recipe)` 獨立——不設「查 Oracle 已 PASS 即跳過」（§7.3 per-機台、跨機不共享）。同機台內多 lot 共用同一 recipe 可能重比（為簡化換取，量計入容量）。

實作要素：

| Element | Design |
|---|---|
| 工作集 | **golden 全集**（Oracle 該機台未 PASS 之 recipe，含用不到者）。lookahead（暖機拉一次，A1）僅供 preempt 排序、不定義工作集。〔§3.7-alt：週期性重拉 lookahead〕 |
| 排序 | **三層優先佇列**：撞未驗插隊（gate-miss）> preempt（lookahead 位置越前越優先）> 全集 FIFO（墊底，含用不到者） |
| 並發 | 4 threads 自優先佇列取 recipe → 經 domain API 呼叫 Low A → Low A 就地寫 Oracle |
| 去重 | **不做**——每 `(機台, recipe)` 獨立比對（§7.3）；不設「已 PASS 跳過」優化 |
| 順序穩定性 | **依 A2，dispatcher lookahead 只問一次（快照），不重問 dispatcher**——派工*意圖順序*信任初始快照。**但優先佇列與迴圈本身持續運轉、非靜止**：迴圈不停從佇列取 recipe 比對，且 gate-miss log 會持續往此活佇列注入（插隊，見 §3.7.2）。即「靜態的是 dispatcher 來源、活的是佇列與迴圈」，二者不矛盾——插隊之來源是 miss log（low zone 內生），非重問 dispatcher。〔A2 證偽 → §3.7-alt：連 dispatcher 亦須週期性重問、重建佇列〕 |
| 追不上之降級 | 若某 lot 已要 track-in 但其 recipe 未預驗完 → gate 走 §5-b：回 hold + 寫 **gate-miss log**（此為「lot 尚未驗完」之正常等待，非元件故障；故障走 D4 fail-open）。**補比機制**：High A 迴圈下一輪 pull gate-miss log → 插隊補比（詳 §3.7.2；FR-7.1 之落地，對應 OD-18 定案）|

#### 3.7.2 gate-miss log 與雙來源優先佇列（機制 1，救援採 A 案落地）

承 §5-b/c：gate 走到「未驗完 / 查無」時，Low A 不於 gate path 觸發比對（受 C9 / §3.4 約束），而是寫一筆 **gate-miss log** 於 low zone，由 High A 迴圈下一輪拉取後插隊補比。

**佇列模型**：優先佇列為**單一、持續存在**之結構；非每輪重建。兩個來源以不同節奏注入同一佇列：

```
初始化（一次，A2）：
  問 dispatcher lookahead 一次 → 展開 recipe → 填入優先佇列（lookahead 來源）

迴圈持續運轉（不停，這才是插隊的載體）：
  每輪：
    1. pull low zone gate-miss log（I2）→ 有新 miss → 注入同一佇列（高權）
    2. 任一 thread 空出 → 從佇列取最高優先 recipe → domain API → Low A 比對 → 寫 Oracle
    3.（in-flight 比對不中斷；該 recipe 比完出佇列；對應 miss log 條目作廢）
  ※ 不重問 dispatcher——lookahead 來源維持初始快照（A2）；活的是佇列與 thread，非 dispatcher 來源
```

> **關鍵澄清（消 §3.7「一次拉取 vs 插隊」之表面矛盾）**：「一次拉取」省的是**重複問 dispatcher** 之成本，**非**迴圈運轉。插隊之來源是 **gate-miss log（low zone 內生）**，不需重問 dispatcher 即可發生。故 A2（dispatcher 來源靜態）與插隊（佇列動態）可並存。

#### 3.7.3 thread 調度與搶占語意

**搶占語意（承上「任一 thread 空出即取」之展開）**

| Element | Design | Nature |
|---|---|---|
| 中斷正在跑的? | **否——非搶占**。in-flight 比對不中斷：中斷會浪費已進行之 edge fetch（跨網路重操作）、可能留半途機台 state（§3.6 紀律 8），且被中斷之 recipe 仍須重跑、淨省甚微。**另：Low A 亦無「立刻中斷」之能力**——故 hang recipe 之 thread 釋放靠 **Low A 自我 timeout（T_compare）**，非外部砍（見 §6.1） | **Invariant**（對正常進行中之比對；hang 之釋放走 T_compare） |
| 插隊等待多久? | 等「**任一** thread 空出」（非等整批 4 個跑完）= 最短剩餘比對時間。一旦有 thread 空，自佇列頂取 = miss recipe（高權） | **Invariant** |
| 插隊如何發生? | **無須特製邏輯**：只要 (a) 佇列為優先佇列、(b) miss recipe 入佇列 key 設高、(c) thread 非搶占跑完即取下一個 → 插隊自然湧現 | **Invariant** |
| miss vs lookahead 分額 | 4 threads 採 **3:1 起始**（3 偏 miss、1 保底 lookahead）。**保底之目的**：防 miss 暴增時 lookahead 全餓死 → 預驗只補洞不前進 → 原地打轉 → 撞 §5-f T_backstop → fail-open 暴增 → **G2 崩**。即此分額是 G2 之上游防線，非單純公平問題 | **Directional invariant；比例為旋鈕**（依指標 #10 miss 深度、指標 #6 落後、指標 #5 alarm 調） |
| miss 之間順序 | 按 **miss_ts FIFO**（先 hold 先補）；不另排緊迫度——能進 miss log 即表 dispatcher 正派，皆急，FIFO 足矣 | 起始選擇 |

**miss log 結構與機制**

| Element | Design |
|---|---|
| miss log 儲存 | **low zone 獨立表**（不寫 Oracle，維持 §7.3 Oracle 單一用途：僅 Step 4 驗證結果）。內容：`(lot, recipe, miss_ts, reason=b\|c, in_snapshot)` |
| 寫入者 | Low A（gate 走 b/c 時就地寫，low zone 內，無跨區） |
| 讀取者 | High A 迴圈，經 **I2**（status/progress 查詢之子查詢，不新增 I 編號）；方向 high→low pull，不破 C9 |
| 條目作廢 | 對應 recipe 轉 done-PASS 後，下次 pull 不再帶出（Low A 比完即清，或 High A 確認後標廢） |
| 補比延遲上界 | = High A 一個 pull 週期。此延遲在 High A 健康時可接受；**High A 死 → 無下一輪 → miss 永不補**，由 §5-f backstop（Low A 本地計 miss 滯留超 T_backstop → fail-open）封住 |
| **A2 證偽探針**（白賺） | miss log 條目記 `in_snapshot`（該 miss lot 是否在初始 lookahead 快照內）。**`in_snapshot=false` 占比高 = A2 證偽之直接鐵證**——表示 miss 多來自「快照沒料到的派工」（插單/改派），非單純速度落後。較 §3.7-alt 原判準（「hold lot 不在快照前段」）更精確，可作切 §3.7-alt 之觸發信號 |

> **設計張力（誠實標注，未定）**：上表預設「miss 高權於 lookahead」，但**反向論點存在且未排除**：miss 之 lot 是 dispatcher *已在派* 的，就算 hold，其 track-in 仍有既有比對兜底（不一致才 alarm）；而 lookahead 前段是*尚未派、先驗好才能避免將來 miss* 的真正預防點。若採此觀點，lookahead 前段反該高權、miss 低權（接受其 hold 等下一輪）。**兩種權重策略指向相反，須以實測 miss 率與 alarm 率取捨**——v1 暫採「miss 高權 + 分額防飢餓」，列為穩態調優旋鈕之一，待數據修正。

#### 3.7.4 暖機時機（OD-19）

背景預驗 job 之啟動列為 **Step 3 pre-step（與註冊 constraint 並行，切 up 前）**——此處 **OD-19-B 方案**（與 §1.5 之 A1~A4 假設編號無關，勿混）。重點非速度（recipe 比對總耗時不變），而在**確定性**：避免切 up 後才發現拿不到 / 來不及拿 next-run list 而 gate 卡住；OD-19-B 在 up 前先取得 list 並暖機，up 時 list 已在手。前提：機台 down 時 dispatcher 給得出 lookahead（屬 A1 範疇——down 時即須問得到足夠深之 list）；若 down 時 lookahead 為空，退回 **OD-19-A**（up 後才啟動）。Step 2 本身仍只寫 MariaDB；暖機 job 寫 Oracle，分流不亂。

與 KPI 之關係：lookahead 深度 N 與並發（4）共同決定「超前量」。N 太小或並發不足 → 預驗追不上派工 → gate 頻繁 hold → G1（加速 up 效益）打折。N、並發、throttle（OD-12）、**T_compare**（Low A 單次比對 timeout）為穩態調優之旋鈕。**T_compare 之權衡**：設短則 hang recipe 快釋放（thread 不被佔、3:1 分額穩），但正常慢 recipe（大檔 / edge 暫擁塞）可能被誤判超時、多一次無謂 retry；設長則不誤殺但 hang 佔 thread 久。為旋鈕（待實測正常 recipe 比對時間分布調，設於高百分位外，如 p99 × 安全係數）。

## 4. 狀態機與生命週期管理

本章先將本系統之**狀態**形式化（case 生命週期、constraint 生命週期），作為終態（D11）、de-register（D12）與 §5 監控所掛靠之**地基**——§3 流程已非正式用到這些狀態，§5 監控更直接建於其上。**本系統擁有兩台狀態機**：case（§4.1）+ constraint（§4.2），二者連動（§4.3）。**機台 up/down 為既有狀態、經 I6 驅動 + 讀回（非本系統擁有）**；**per-(機台, recipe) 為資料生命週期（§7.3）**、gate 讀它當解禁條件——二者皆非本系統之協調狀態機。

> **為何狀態機先於監控**：監控之本質為「觀察狀態轉移，尤其異常轉移」。無明確狀態，則「過期」「異常」「兜底觸發」無從定義、無從監控。故 de-register 與其可觀測性、§5 之監控指標，皆以本章狀態機為地基——**本章故置於 §5（異常 / 監控）之前**。

### 4.1 case 狀態機

case 之生命週期。**復歸期 vs 常態運營為兩階段**（D11）：本系統僅在復歸期（CREATED→DONE）介入，DONE 後退場，交棒回既有 track-in。

> **Orchestrator 角色釐清**（Conductor 對三類 state 之關係不同，勿混為「接管」）：Conductor **擁有** case 狀態機（本節）；**驅動**（非擁有）機台 state 切換——經 **I6** 既有積木、讀回確認，機台 up/down 之控制權與既有 full-auto **共有**，本系統**不接管**（否則撞 §3.6 紀律 8、超 scope、風險 AC）；**讀** 機台 state 作為 step 推進之 gate 條件（各 step pre/post 之讀回，見 §3.5）；**觸發** constraint 狀態機（註冊/de-register，I3a，§4.2）與**抓** lookahead（I4）。

**先看全局（外圈 case / 內圈 loop）**，再看形式化狀態機（下）：

```
trigger
   │
   ▼
┌── 外圈：case 生命週期（本系統擁有，CREATED → DONE）
│
│   S1 down  →  S2 priority list 全 PASS  →  S3 up + 註冊 constraint
│      │
│      ▼
│   ┌── 內圈：S4 背景預驗 loop（受 case 框住、不 outlive）
│   │
│   │     取全集中未 PASS 之 recipe   ◄┐
│   │        │                     │
│   │        ▼                     │
│   │     三層優先序                 │   ↺ 仍有未 PASS
│   │     （撞未驗 > preempt > FIFO） │      → 續比
│   │        │                     │
│   │        ▼                     │
│   │     Low A 比對 → 寫 Oracle    ─┘
│   │
│   └── loop 持續至「全集全 PASS」
│      │
│      ▼   全集全 PASS（D11 / FR-22）
│   TERMINATING：de-register + 停 loop
│
└── case 結束
       │
       ▼
   DONE：退場，交棒既有 track-in
```

> **內圈 loop 在外圈 case 之內**：背景預驗 loop 僅於 case RUNNING 時跑、全集全 PASS 即隨 case → TERMINATING 而停，**不 outlive case**（`step4.activate` 之 fire-and-leave 指脫離 workflow step 編排、非脫離 case 生命週期，§3.6 紀律6）。下為形式化狀態機（與此圖同一 case，補齊各狀態 / 轉移 / constraint 連動）：

```
   [*]
    │  trigger case
    ▼
 CREATED
    │  step1 切 down
    ▼
 RUNNING   (S1 → S2 → S3 → S4；step3 後 constraint = ACTIVE)
    │
    ├──[任一 step 失敗 D5]──►  HALTED   (暫停，非終結；constraint 保留，gate 不拆，AC)
    │                            │
    │                            ├──[resume：人處理後續跑]──►  回 RUNNING
    │                            │
    │                            └──[abort：人放棄]────────►  ABORTED ──► [*]
    │                                                        (主動 de-register)
    │
    └──[golden 全集全 PASS，D11 終態]──►  TERMINATING   (de-register + 停預驗；
                                            │             帶動 constraint → DEREGISTERED)
                                       [收尾完成]
                                            ▼
                                          DONE   (退場，交棒既有 track-in)
                                            │
                                            ▼
                                           [*]
```

| 狀態 | 意義 | constraint 連動 |
|---|---|---|
| **CREATED** | case 已起，未動機台 | 未註冊 |
| **RUNNING** | step1–4 推進中（step3 註冊 constraint、step4 背景預驗） | step3 後為 ACTIVE |
| **TERMINATING** | golden 全集全 PASS（D11），執行退場收尾 | **主動 de-register**（→ DEREGISTERED）|
| **DONE** | 復歸完成、本系統退場，交棒既有 track-in | 已 DEREGISTERED |
| **HALTED** | step 失敗暫停（D5），**非終態、可 resume** | **保留 ACTIVE**（暫停不拆 gate，AC）|
| **ABORTED** | 人放棄此 case（HALTED 後決定不救） | **主動 de-register**（→ DEREGISTERED）|

> **HALTED 不 de-register（重要，AC 要求）**：halt 是「暫停待處理」，可 resume 續跑。若 halt 當下即撤 constraint，gate 立失、未驗 lot 直衝 track-in——出問題反而拆保護，違反 AC。故 constraint 於 HALTED **保留**，僅 **TERMINATING（正常終態）或 ABORTED（放棄）**兩個轉移才主動 de-register。resume 路徑 constraint 不動。

### 4.2 constraint 狀態機

constraint 注冊後插在 dispatcher 派工路徑上（dispatcher 派工前問它），**用完／異常都必須清**，否則永久掛（資源洩漏 + 若其行為非 fail-open 則反成擋貨）。

```
   [*]
    │  register（Step 3）
    ▼
 ACTIVE
    │
    ├──[主動撤：case TERMINATING / ABORTED]──►  DEREGISTERED  ──► [*]
    │                                          (正常終點，case 收尾主動觸發)
    │
    └──[兜底清：case 異常死、無人正常撤]──────►  EXPIRED  ──► [*]
                                               (異常終點 ⚠ 實作待 A8：lease 過期
                                                或我方 watchdog D12；此轉移必須
                                                被監控 NFR-10 = 復歸異常死亡之信號)
```

| 狀態 | 意義 | 觸發 / 實作 |
|---|---|---|
| **ACTIVE** | 已註冊，gate 生效，dispatcher 派工前查它 | Step 3 register |
| **DEREGISTERED** | **正常終點**——主動撤 | case TERMINATING（D11）或 ABORTED 帶動；確定可落地（不依賴外部）|
| **EXPIRED** | **異常終點**——case 異常死、無人主動撤，靠兜底清 | ⚠ **實作待 A8**：constraint 支持 lease/TTL 則用之，否則我方 watchdog（D12）|

> **DEREGISTERED vs EXPIRED 為兩個不同終點（監控之關鍵）**：前者正常（case 走完收尾主動撤）、後者異常（case 異常死、靠兜底）。二者分開，監控才能區分「正常清 vs 異常兜底清」——進 EXPIRED 之數量 > 0 即「有復歸異常死亡」之信號，須告警調查（見 §4.4）。

### 4.3 兩狀態機之連動

case 之收尾轉移**帶動** constraint 之清除——二者非獨立：

| case 轉移 | constraint 連動 | 性質 |
|---|---|---|
| RUNNING → TERMINATING（全集全 PASS） | ACTIVE → DEREGISTERED（主動）| 正常 |
| HALTED → ABORTED（人放棄） | ACTIVE → DEREGISTERED（主動）| 正常（異常結束但有序收尾）|
| HALTED → RUNNING（resume） | 不動（保留 ACTIVE）| 正常（暫停後續跑）|
| **case 異常死亡**（crash，未走到任何收尾轉移）| ACTIVE → **EXPIRED**（兜底）| ⚠ 異常，實作待 A8 |

關鍵：**只有「case 異常死亡」（連 ABORTED 之有序收尾都來不及）才落 EXPIRED 兜底**。正常終態、人為放棄、暫停續跑，皆由 case 主動帶動 constraint，不靠兜底。EXPIRED 是「主動路徑全失效」之最後防線。

### 4.4 待決點（本章未定、須拍板 / 確認者）

本章之狀態與轉移**邏輯已定**，但下列實作點待決——**狀態機本身不因實作而變**（不論怎麼實作，EXPIRED 都是「ACTIVE→異常清」這個轉移）：

| # | 待決點 | 性質 | 依附 |
|---|---|---|---|
| OD-A | **EXPIRED 之實作機制**：constraint 支持 lease/TTL（用之）或都不支持（我方建 watchdog）| 待**外部確認** | A8（constraint owner）|
| OD-B | **若走 watchdog**：watchdog 之 zone 歸屬、判據（case 多久無進展算死）、自身 liveness（傾向無狀態 + 短週期掃描 + 多 replica，避免套娃）| 待**我方設計**（A8 確認不支持後）| D12 |
| OD-C | **lease 續約者**（若 A8 支持 lease）：Low A / high job / 雙邊——決定覆蓋哪種組件死（單邊必漏另一邊，同 §5-f liveness 盲點）| 待**拍板**（A8 支持 lease 後）| D9 |
| OD-D | **EXPIRED 轉移之監控指標**：進 EXPIRED 之計數（+ 關聯 case 上下文，供調查）；為「復歸異常死亡」之信號，> 0 告警 | 待**我方設計**（依附狀態機，可先定）| NFR-10、§5 |

> **可先做 vs 須等外部**：OD-D（監控）依附狀態機本身，**狀態機一定，即可設計**（不等 A8）。OD-A/B/C 皆卡在 A8（constraint 能力）——**A8 為解鎖鑰匙，須先問 constraint owner**。在 A8 答覆前，EXPIRED 之轉移確定存在（設計意圖），但其落地方式（lease/TTL/watchdog）不定。



## 5. 異常處理與監控（Gate 分層降級 + Monitoring，proposed，承 NFR-9 / NFR-10）

**動機**：fail-open 是底線安全（不擋貨），但 fail-open 越常發生，越多未驗證 lot 流到 track-in → alarm 機會越高。故 fail-open 須為**最後手段**：能救援的先救援，唯有機制真正不可用才 fail-open。並以嚴格監控在 alarm 前介入。

> **本節 = PRD §2.6.2 之實現層**：a–f 決策樹 = PRD **L2（自動補救）**；監控 #1–11 = PRD **L4（監控驅動介入）**。PRD 之 **L1（精準把關）** 見 gate 語意 §3.3 / case a、**L3（人工脫困）** 見 §9 / 逃生門、**底線 fail-open** 見 D4。
> ⚠ **兩套分層勿混（不同切面）**：本節之「**自救層 / 地板層**」（本系統加速層自救 vs 既有 track-in 安全地板，見下）與 PRD §2.6.2 之 **L1–L4**（四層縱深）非逐層對應——本節兩層為 PRD「L2 + 底線」之展開，非 PRD 全部四層。

**兩層保證之全貌（先讀此，再看決策樹）**：gate 撞到未驗 lot 後，**並非「hold 即 fail-open」之直線**，而是先嘗試「加速層自救」，唯自救失敗才落「安全地板」。兩層性質不同：

```mermaid
%%{init: {"theme":"neutral", "themeVariables": {"background":"#FFFFFF"}}}%%
flowchart TD
    G[gate 撞到未驗 lot]:::n --> H[hold + 寫 gate-miss log<br/>§5-b/c]:::hold
    H --> Q[High A 迴圈下一輪<br/>pull miss log → 插隊補比<br/>§3.7.2]:::n
    Q --> D{補比是否<br/>在 T_backstop 內<br/>追上?}:::dec
    D -->|追上：路徑A<br/>常態| P[recipe 變 PASS → 下次 gate 解禁<br/>→ 正常放行 → track-in 必過<br/>✓ 無 alarm、無額外成本]:::ok
    D -->|沒追上：路徑B<br/>例外，High A 死/太慢| F[§5-f backstop<br/>→ fail-open 放行未驗 lot]:::fo
    F --> C[既有 track-in 當場即時比對]:::floor
    C -->|一致| C1[track-in 過<br/>白擋一場但安全]:::ok
    C -->|不一致| C2[⚠ tool alarm<br/>成本高：需人介入]:::alarm

    subgraph SELF [自救層：加速層自救（本系統）]
        H
        Q
        D
        P
    end
    subgraph FLOOR [地板層：安全地板（既有 track-in）]
        F
        C
        C1
        C2
    end

    classDef n fill:#FFFFFF,stroke:#555
    classDef hold fill:#FFF4D6,stroke:#B8860B
    classDef dec fill:#E8EEF7,stroke:#3A6EA5
    classDef ok fill:#DFF5E1,stroke:#2E8B57
    classDef fo fill:#FBE3D6,stroke:#C1622E
    classDef floor fill:#F0F0F0,stroke:#555
    classDef alarm fill:#F9D6D6,stroke:#B22222
    style SELF fill:#FFFFFF,stroke:#3A6EA5
    style FLOOR fill:#FFFFFF,stroke:#C1622E
```

| 層 | 機制 | 性質 | 走到的條件 |
|---|---|---|---|
| **第一層：加速層自救** | hold + 插隊補比（§5-b/c → §3.7.2） | 本系統的價值：盡量讓 lot 走「正常解禁」，**避免落到 fail-open** | gate 撞未驗 lot 即進此層（常態） |
| **第二層：安全地板** | fail-open + 既有 track-in 即時比對（§5-f → D4） | 犧牲「零 alarm」換「不卡貨」（AC > G2）；最壞 = 退回「未裝本系統」狀態 | **僅第一層自救失敗**（補比超時 T_backstop）才落此層（例外） |

> **關鍵心智模型（修正「hold→fail-open 直線」之誤解）**：
> - **fail-open 不是 hold 的必然下一步**。插隊補比**追上**（路徑 A）即正常解禁、無 alarm、無額外成本——這應是**常態**。fail-open（路徑 B）只在「插隊也救不回」（High A 死/太慢，補比滯留超 T_backstop）才觸發，是**例外**。
> - **alarm 成本之精確範圍**：tool alarm 只發生在「路徑 B **且** track-in 真的不一致」之**交集**。路徑 A 無成本；路徑 B 但 track-in 一致（白擋一場）亦無 alarm，僅虛驚。真正付 alarm 成本者，是「補比沒追上 **AND** 該 recipe 真有差異」之少數。
> - **此成本非本系統新增**：未裝本系統時，**每個** lot 皆走 track-in，該 alarm 者照樣 alarm。本系統價值為使**多數** lot 於 track-in 前驗好（走路徑 A），僅少數漏網落 track-in。故本系統**降低** alarm 機率，fail-open 最壞僅退回「沒裝系統」之地板（D4）。
> - 但 fail-open 相對「一直 hold 等驗完」確實**提高** alarm 機會——故 NFR-9 要求極力以第一層自救避免落第二層；§5-f 之 T_backstop 即「自救多久算失敗」之門檻（OD-26）。

**決策樹之雙 owner 拆分（重要）**：此樹橫跨兩個 owner，勿視為單一元件之邏輯——

- **Low A 決定（a/b/c/d/f）**：Low A 收到 constraint 之「解禁沒?」後，依 Oracle 與自身狀態回應。
- **constraint 決定（e）**：e 之定義為 constraint **打不到 Low A**（Low A 無回應），故此分支之 fail-open 由 **constraint 端**執行，**非 Low A**。此依賴 constraint 既有 timeout 行為可設為 fail-open（**A4，待 constraint owner 確認**）；若 constraint 預設 hold，則 e 無法 fail-open，須走 A4 破壞半徑之退路。

**救援不經 gate path 觸發比對（採 A 案）**：b/c 之補比**不**由 gate path 即時發起——因比對迴圈在 high zone（§3.4/§3.6），Low A 為被動單-recipe 比對器，無法自發比對；若由 Low A 反向通知 High A 將違反 C9（low→high 零出站）。故 b/c 之 Low A 僅 (1) 回 hold + retry-after，(2) **將該 recipe 寫入 low zone 之 gate-miss log**；補比由 High A 迴圈下一輪 pull miss log 後插隊完成（機制見 §3.7）。代價：補比延遲 = High A 一個 pull 週期，綁 High A liveness——此延遲之失控情況（High A 死）由 f 列 backstop 封住。

**分層決策**

| # | Case | Decision basis | Action | Nature | Owner |
|---|---|---|---|---|---|
| a | 已解禁 | Oracle 有紀錄、相依 recipe 全 PASS | 回 **ok**（解禁、可派） | 正常 | Low A |
| b | 在 Oracle、未比完 | Oracle 有此 recipe，狀態 pending / running | 回 **hold + retry-after**；**寫 gate-miss log**（標記待 High A 迴圈插隊補比）。**不於 gate path 觸發比對** | 救援（記錄待補） | Low A |
| c | Oracle 查無此 recipe | Oracle 無此 recipe 紀錄 | 同 b：回 hold + retry-after、寫 gate-miss log。**另須分辨**：若該 recipe 不可導出至有效 golden（golden 無此檔），則非「待補」而是缺陷 → 走 d（明確 error）。**監控須區分 c-正常待補 vs c-recipe 不存在**（見指標 #11）。**全驗模型下此分支收斂**：全集皆驗（§7.3 / FR-22），golden 缺檔由 **FR-5 MISSING** 於背景全驗時即攔（不待 track-in）；c-recipe 不存在 > 0 表 golden manifest 缺漏 | 救援（self-heal）/ 缺陷 | Low A |
| d | Low A 系統異常 | Low A 自知出錯（DB 連不上、內部錯、c 之 recipe 不可導出） | 回明確 error → **fail-open**（constraint 視為無此功能、不擋） | fail-open（最後手段） | Low A |
| e | Low A 收不到請求 | **constraint 端** timeout（打不到 Low A） | **constraint 端** timeout → **fail-open**（依 A4） | fail-open（最後手段） | **constraint** |
| f | **miss log 補比逾時（High A 迴圈死之 backstop）** | **Low A 本地**偵測：某 recipe 進 gate-miss log 超過 T_backstop 仍未轉 PASS（= High A 迴圈未在推進，疑已死） | 對該 lot **fail-open**（不再無限 hold）。此判斷**不依賴 High A 自報健康**，純 Low A 本地計時 → 封住「High A 死但 Low A 活、lease 仍續、lot 永久 hold」之 AC 違反 | fail-open（liveness backstop） | Low A |

> **關鍵**：b / c **不直接 fail-open 亦不即時比對**——機制仍活著，記錄待補，由 High A 迴圈下一輪插隊（§3.7）。唯 d / e（機制真正不可用 / 不通）即時 fail-open；f 為「補比遲遲不來」之超時 fail-open。此分層大幅壓低 fail-open 發生率。fail-open 之底線仍為既有 track-in 比對（D4）。
>
> **f 與 D9 lease 之分工（High A 迴圈死之完整解）**：D9 lease 防「Low A 死 → 租約過期 → constraint 自動解除」；但 D9 之觸發鍵為 **Low A liveness**，**涵蓋不到「Low A 活、但 High A 迴圈死」**——此時 lease 照續、Oracle 不推進、b 分支永遠 hold。f 補此洞：以 **recipe 在 miss log 之滯留時間**（而非元件健康自報）為鍵，滯留超時即 fail-open。**D9（Low A 死）+ f（High A 迴圈死）合計才完整覆蓋 fail-open 之 liveness 保證。** T_backstop 之值與 retry-after 上限同列 OD-26。（**全驗模型下 constraint window 長**〔∝ 全集，§2.5 tradeoff〕，故 D9 / f / D12 之 liveness 兜底須跨長 window 持續有效——**機制不變、僅作用時程拉長**。）
>
> retry-after 之語意與次數上限待定（OD-26）；其與 f 之 T_backstop 須一致設計（retry 次數 × 間隔 ≤ T_backstop，否則 constraint 還在 retry、Low A 已 fail-open，語意打架）。

**Monitoring 指標（嚴格監控，承 NFR-10）**

| # | Metric | Signals | Note |
|---|---|---|---|
| 1 | constraint 回「未驗完」(b) 次數 / 趨勢 | 預驗追不上派工（勉強運作但落後） | high job 可記 |
| 2 | constraint 打不到 Low A (e) 次數 | 跨區不通 | **需與 constraint system 做 metrics federation**（OD-25） |
| 3 | 機制整體失效（MariaDB / High A 異常） | 系統級故障 | 既有平台監控 |
| 4 | **fail-open 實際發生次數 / 比率**（分 d / e / f 三類） | G2 降級之直接量化；**分類**可定位是 Low A 壞（d）、跨區斷（e）、或 High A 迴圈死（f） | 最直接指標 |
| 5 | **track-in 實際 alarm 次數** | fail-open 兜底失敗之最終結果 | 終極代價指標 |
| 6 | 預驗落後幅度（積壓量、最老未驗等待時間） | 落後趨勢（比指標 #1 更早預警） | 查 Oracle / MariaDB |
| 7 | constraint lease 過期 / 孤兒數 | 註冊了卻未解禁 / 未清（呼應 D9） | OD-15 |
| 8 | 單次比對 timeout / 重試率 | 機制未整體掛但開始變慢之早期信號 | Low A↔edge/golden |
| 9 | Oracle 寫入延遲 / 失敗率 | 預驗寫 Oracle 慢 → gate 查不到剛驗結果（假性未驗完） | — |
| 10 | **gate-miss log 深度 / 最老 miss 滯留時間** | **逼近 fail-open 之領先信號**（NFR-10 核心）：miss 堆積或滯留變長 = High A 迴圈追不上或將死，**早於 f 觸發、早於 track-in alarm** | low zone 計 |
| 11 | **c-recipe 不存在次數**（golden 缺檔之 c） | 全驗模型下「golden 缺檔」由比對之 **FR-5 MISSING** 直接攔（全集皆驗，§7.3）；此數反映 **golden manifest 與實際 golden storage 不一致**（缺檔）。**> 0 即須告警調查 golden 發版 / manifest 漏**。〔原『§3.1 擴存在性檢查』已棄，PRD §2.5〕 | low zone 計 |

> 監控之目的：在 **track-in alarm 之前**讓人介入。**領先信號**：指標 #10（miss 滯留逼近 f 之 T_backstop）、指標 #6（落後趨勢）、指標 #8（變慢）；**結果信號**：指標 #4（已 fail-open）、指標 #5（已 alarm）。指標 #10 為 NFR-10「逼近 fail-open」之直接量化——miss 滯留時間趨近 T_backstop 即「即將 fail-open」之預警，補足原指標僅能看「已 fail-open」(指標 #4)、「已 alarm」(指標 #5) 之滯後缺口。指標 #2 之 metrics federation 需與 constraint owner 對外協調（OD-25）。

**Workflow / 系統級告警指標（承上 #1–11 為 recipe / gate 級，本表補 case / 跨-case 級；NFR-10）**

| # | Metric | Detect 情景 | warn | error |
|---|---|---|---|---|
| 12 | **單一 case 卡某狀態過久**（last-state-duration） | **single hanging workflow**——case 停在某 state（含 step transition / WAIT/poll）逾時不前進（承 §3.6 紀律4 liveness，由敘述升為指標；與 #1/#6/#10 之 recipe 積壓不同層）| case 當前 state 停留 > **T_state_max**（旋鈕，依各 step 正常耗時定，**TBD 不編造**）| 停留 > 數倍 T_state_max，或 abort 補償後仍卡 → 通知 tech support |
| 13 | **並行 case 同時異常數 / 率**（跨-case 聚合） | **parallel workflows exceptions**——大面積系統性問題（共用元件失效：High A / 跨區路 / Low A 過載 → 多台 case 同時 hang/fail/fail-open），對齊 NFR-8 blast radius；**與 #3 互補**（#3 看 infra 自報、#13 看 case 症狀聚合，infra 未自報亦能由症狀察覺）| 同時處於異常（hang / failed / fail-open 中）之 case 數 > 單台級閾值 | 異常 case 占比突增 / 超 **X%**（旋鈕）同時出事 → 疑共用元件故障，**立即 escalate**（非逐台處理）|

> **與既有指標之分工**：fail-open **數量**已由 **#4** 涵蓋（分 d/e/f）；#13 與 #4 互補——#4 計總量、#13 看「是否多 case 同時」（系統性 vs 零星）。recipe 級 hang（單 recipe 比對逾時）見 **#8 + T_compare**（§3.7.4），與 #12 之 case 級卡頓不同層。

**營運聚合指標（dashboard / 趨勢，承 NFR-6 / §8 Diagnosis View；多無硬 warn/error 線）**

| Metric | 用途 |
|---|---|
| workflow 計數：total started / in-process / completed / failed | 整體吞吐與健康度趨勢；failed 比率上升為調查信號（非即時告警）|
| in-process case 之 **state 分布**（卡在哪一 step 的聚合）| 配合 #12 / #13 定位「系統性卡在某步」（如多數卡 step3 pre = 註冊 / 暖機普遍出問題）|

> 此二者為**營運可視 / 趨勢**，非逼近-事故告警（後者見上 #-表）；warn/error 多為「趨勢異常人工研判」而非硬閾值——**並非每個指標都有 error 線**。聚合計數之底層資料源 = MariaDB（workflow 事實權威，§7.2）。



## 6. 可用性與維運

### 6.1 Audit & Recover（歷程可見 + 可續跑）

定義（範圍收窄，非跨區重型審計）：
- **Audit = 歷程可見**：知道 job/recipe 走到哪、哪個 recipe hang 太久。
- **Recover = 可續跑**：kill 後重啟，已驗的不重跑。

全部靠 **High A 之 MariaDB**，不跨區、不依賴 Oracle/低區 log。

**recipe 級狀態機（MariaDB，Step 2 與 Step 4 共用）**

| State | Meaning |
|---|---|
| pending | 已入清單，未開始 |
| running | thread 處理中（記 start_ts）|
| done-PASS | 比對通過（記 end_ts + golden version）|
| done-MISMATCH | 比對不一致（記 end_ts + diff 摘要）|
| failed | 技術失敗（重試耗盡）|

**Hang 偵測與處置**：Low A **無「立刻中斷進行中比對」之能力**（外部砍不掉 thread），故 thread 之釋放靠 **Low A 單次比對自我 timeout（T_compare）**，非外部中斷。兩個 threshold 分工：

- **T_hang（純標記，§6.1）**：recipe running 超過此值 → 標 hang，供 diagnosis view 顯示（呼應 §3.6 紀律 4 之 liveness，下沉至 recipe 級）。**T_hang 不砍 thread**（無此能力），僅作預警，讓人早一步看到「此 recipe 卡很久」。
- **T_compare（真正釋放，Low A 內部）**：單-recipe 比對超過此值 → **Low A 自己放棄、回 failed、釋放 thread**。這才是控制 thread 釋放的旋鈕。設定 **T_hang < T_compare**（先標記預警、再超時釋放）。

**hang recipe 之 retry（釋放後，非原地重試）**：thread 釋放後立即服務佇列下一個；該 recipe 由 High A 迴圈處理重試，**退回佇列尾、非原地重比**（避免「中斷→原地重試→又 hang」之原地打轉），idem-key 保證重比安全。設 **retry 上限 R**：

```
recipe running
  ├ 超過 T_hang  → 標 hang（diagnosis 顯示，預警；thread 仍在跑）
  └ 超過 T_compare → Low A 自我 timeout → 回 failed → thread 釋放
        → High A 迴圈：該 recipe retry +1
            ├ 未達 R：退回佇列尾（退避後）→ 下輪正常排程重取
            └ 達 R  ：標永久 failed → 接 §5-b（gate hold）→ 補不上則 §5-f fail-open
```

> **個別 hang vs 系統級 hang（勿混）**：上述 T_compare + retry 處理**零星個別 recipe hang**。若**大量 recipe 同時 hang**（edge / golden 系統級不可用），不靠 T_compare 一個個慢慢 timeout——應由 §6.2 降級接手（預驗整體停、§5-f fail-open 兜底）。T_compare 不扛系統級故障。

**續跑規則（kill 後重啟）**：
- 讀 MariaDB：**僅 done-PASS（且 golden version 未變）跳過**；pending / running / failed / done-MISMATCH 一律重跑。
- 中止時 running 中之 recipe：結果未必落庫 → 當未完成，重跑（冪等鍵保證重比安全）。
- 保守原則：只信明確的 done-PASS，其餘重做。

**Step 2 vs Step 4 之差異**

| | Step 2 | Step 4 |
|---|---|---|
| 清單 | 固定（priority list）| 滾動（依 lookahead 持續變）|
| 「續跑」語意 | kill 後續比剩餘 recipe，全 PASS 才准 up | 穩態無「跑完」；重啟後**不丟已寫 Oracle 之結果、不從頭預驗**，依當下 lookahead 接續 |
| 結果落庫 | MariaDB（job 進度/audit）| Oracle（gate 用，Low A 寫）＋ MariaDB（audit 摘要，High A 寫）|
| hang 偵測 | recipe running 超時 | 同上；另可偵測「預驗追不上派工」|

Step 4 之 audit 摘要：Low A 比完寫 Oracle（gate 用）後，High A 背景 job 自回傳另記一筆狀態至 MariaDB（audit 用）。與 Step 2 同模式（Low A 比、High A 記 MariaDB），非新增跨區寫。

### 6.2 Availability & Recovery

**範圍**：recovery 對象 = 本系統建之元件（High A：workflow + domain API、MariaDB、Low A 之預驗／編排部署）。既有系統（constraint / dispatcher / edge / Oracle / golden storage）有各自 owner 與 HA，**其不可用歸「降級行為」，非本系統 recovery 對象**。

**雙層**：先確保「down 不出事」（AC 層），再談「救回功能」（recovery 層）。

#### (1) Down 時降級行為（AC 層，最高優先）

> AC Invariant：本系統 down **不得卡 lot**。故 down 時第一要務非搶救系統，而是確認 lot 仍能動。

| Component down | Lot impact | Basis |
|---|---|---|
| High A / Workflow / MariaDB（**up 前**） | 進行中 case 凍結於安全態（機台多為 down，未派工）；無 lot 在等 gate → 無卡 lot 之虞 | NFR-1、D2、§3.4 |
| High A / Workflow / MariaDB（**up 後**，迴圈死關鍵） | 機台已 up、dispatcher 正派工，但 Step 4 背景預驗迴圈隨 High A 死而停 → Oracle 不再推進。**未預驗 lot 之 gate 走 §5-b 回 hold**——若無 backstop 將**永久 hold（AC 違反）**，因 D9 lease 由 *Low A* 續約、Low A 仍活、lease 不過期，偵測不到 High A 已死。**故由 §5-f backstop 封住**：Low A 本地計 miss 滯留超 T_backstop → 對該 lot fail-open → 退回既有 track-in 地板。**結論：up 後 High A 死之安全性依賴 f，非依賴 D9** | NFR-1、§5-f、D9 不足 |
| High A domain API | 比對之跨區呼叫失敗 → 預驗停（同 High A up 後情境，由 f 兜底）；state 切換（I6）與 constraint 不受此影響 | D3、§5-f |
| Low A 預驗／編排部署 | 預驗停；track-in 之 full-auto 部署為既有、獨立，不受影響（lot 仍可 track-in）。**注意**：此處死的是 Low A 自身 → 由 **D9 lease 過期** 解除 constraint（與 f 互補：D9 管 Low A 死、f 管 High A 死） | D8、OD-16、D9 |
| 本系統整體消失 | 已註冊 constraint 經 lease 過期自動失效 → 回未註冊（不擋）；機台退回「未啟用本系統」原始路徑 | AC、D7、D9 |

要點：上述降級**不需要快速 recovery 也成立**——這是 AC 的保證。Recovery 是恢復「效益」，非恢復「lot 能動」。

#### (2) HA 實作（基於既有平台基建）

HA 主要由既有平台基建提供，本系統無須額外自建。**部署拓樸前提**：High Zone 橫跨**兩個 internal DC**；「1 High A serve 多 Low」為既有 DC infra 之設計（非本系統選擇，本系統適配之）。

| Component | HA mechanism | Effect |
|---|---|---|
| **MariaDB** | **platform 提供之 HA cluster template**，多副本分布於**兩個 internal DC** | 單副本 / 單 node / **單 DC** 故障皆可切換。**複製模型與 RPO 依 platform template**（跨 DC 多為非同步 → RPO 為一個複製延遲窗，非絕對 0；細節待向 platform 確認）。**惟 MariaDB 非安全關鍵**（gate 讀 Oracle 不讀 MariaDB，C2）——其遺失最壞為「續跑時多重跑 + audit 缺一塊」，idem-key 保證重比安全（§6.1），不影響 gate 安全；故 RPO 要求不嚴，可接受非同步換寫入速度 |
| **High A（Conductor + domain API）** | **Spring Boot on K8s，多 replica 跨兩 internal DC**（anti-affinity 至 DC 級，非僅多 node） | pod / node / **單 DC** 故障 → K8s 自動重調度，他處 replica 持續服務 → 接近零 downtime。**多 replica 不等於高可用——須 anti-affinity 散佈跨 node 與跨 DC**，否則同 node/DC 一掛仍全死 |
| **Conductor workflow 狀態** | 狀態落 MariaDB（backing store）| 任一 replica 接手後從 MariaDB 還原 workflow 狀態；半截 case 依 §6.1 續跑 |
| **Oracle（low zone，安全關鍵）** | 既有，**非常高可用且穩定**（非本系統設計，亦非本系統 recovery 對象）| 視為穩定前提。Oracle 才是 gate 之安全資料源；其高可用由既有保證，本系統繼承 |
| **Low A 預驗/編排部署** | 既有 Low A 之 HA 機制（非本系統設計）| 依既有 |

要點：
- MariaDB（platform HA cluster）+ K8s 多 replica 跨兩 DC，使「單點 / 單 node / 單 DC 故障」幾乎不造成服務中斷；真正需要 recovery 的是「兩 DC 俱失 / cluster 整體不可用」之極端情況。
- 半截 case 之接續仍靠 §6.1（MariaDB recipe 級狀態續跑：done-PASS 跳過、其餘重跑、idem-key 保證重比安全）。
- **blast radius（既有 infra 之 1-serve-多 拓樸所致）**：High A 整體不可用 → **該 High A 服務之 N 台 Low 同時失去預驗效益**。惟 AC 保證此時全部 fail-open 至既有 track-in（不卡貨）——故 blast radius 大但**非 unsafe**，僅 N 台同時失去「加速」效益、退回既有把關。跨兩 DC 部署即為壓低此 blast radius 之觸發機率。

#### (3) 目標

| Metric | Value | Detail |
|---|---|---|
| RTO（恢復時間）| **30 分鐘** | 極端故障（兩 DC 俱失 / cluster 整體不可用）後恢復可發起／續跑 case 之上限。單點 / 單 node / 單 DC 故障由 K8s + platform HA cluster 吸收，不計此 |
| RPO（資料遺失）| **依 platform template**（非絕對 0） | MariaDB 跨兩 DC，複製模型依 platform（多為非同步 → 遺失窗 = 一個複製延遲）。**惟 MariaDB 非安全關鍵**：遺失最壞為續跑多重跑 + audit 缺塊，idem-key 保證重比安全，不影響 gate。故 RPO 要求不嚴 |
| MariaDB HA | **platform HA cluster template（跨兩 DC 多副本）** | 既有平台提供；複製模型細節待向 platform 確認 |

因 AC 保證 down 期間 lot 不卡（機台未停擺），30 分鐘 RTO 為寬鬆但充分之目標——HA 基建（主從 + K8s 多 replica）實際遠優於此，30 分鐘是極端情況之保險上限。

## 7. Data Design

### 7.1 資料權威分工（Step 2 vs Step 4）

關鍵：Step 2 與 Step 4 雖皆「預驗」，用途與下游消費者不同，寫入不同儲存。

| | Step 2（切 up 前預驗） | Step 4（穩態背景預驗） |
|---|---|---|
| 目的 | 確認 priority list 全 PASS，准予切 up | 讓 constraint gate 能放行 lot |
| 消費者 | 僅 workflow（判能否進 Step 3）+ diagnosis view | constraint service（dispatcher 派工前查） |
| 寫入 | **MariaDB**（job 進度 + 結果，High A 自用） | **Oracle**（PASS + golden version，供 constraint 查） |
| 寫入者 | High A job（收 Low A 回傳，寫自己 MariaDB） | **Low A 比完就地寫 Oracle**（同在 low zone） |
| 性質 | 一次性閘門（准不准 up） | 持續閘門（准不准派每個 lot） |

> Step 2 **不寫 Oracle**——其結果無機器把關之下游讀者，切 up 後階段性結束。Oracle 之唯一用途：承載 Step 4 預驗結果，供 constraint gate 讀。

### 7.2 MariaDB（High A，workflow + 進度權威）

| Field | Detail |
|---|---|
| case / config / workflow state | workflow 事實權威 |
| priority list | config 時存入；Step 2 job 自此 retrieve（不跨區問 Low A） |
| job 紀錄 | 每 job 一筆；Step 2 每完成一 recipe 寫一條（結果摘要 + 耗時） |
| 進度 | = 該 job 已完成 recipe 數 / 總數，直接由 MariaDB 算（**非跨區輪詢**） |

### 7.3 Oracle（Low zone，Step 4 驗證事實權威）

| Field | Detail |
|---|---|
| **(機台, recipe) × golden_version** → 狀態（未驗 / PASS / MISMATCH） | Oracle 承載該機台之 **recipe 全集（manifest，含本輪用不到者）+ 各 recipe 驗證狀態**。**全集清單先存在**（非驗了才建 row）；Step 4 背景預驗逐一填狀態（未驗 → PASS / MISMATCH）。**鍵帶機台**：比對「該機台之 local recipe vs golden」，結果 **per-機台**——M1 之結果不適用 M2（local 各機台獨立）。**跨機台不共享、不去重** |
| 寫入者 | Low A（比完就地寫，low zone 內，無跨區寫） |
| 讀取者 | constraint service（dispatcher 派工前查既有 PASS） |

> **全集語意（FR-22 完整性之基石）**：Oracle 之 (機台, *) 全部 row = 該機台之 golden 全集（驗收範圍）。**復歸終態 = 全集所有 recipe 皆 PASS**（D11 / FR-22）；**§3.7 背景預驗之工作集 = 全集中狀態 ≠ PASS 者**；gate（§3.3）查某 lot 相依 recipe 是否全 PASS。全集清單 = Oracle 本即承載（非另需 manifest 來源）。

> ⚠ **golden 粒度待工程師確認**：golden 為 by 機台 **model**（同型機台映射同一份 golden）或 by **機台**（每台一份）未定。**二者皆不改「結果 per-機台」之結論**（local 鐵定 per-機台、跨機比對獨立）——僅影響 golden 之存取鍵（model 時機台→model 映射）。
>
> **鍵不帶 lot**（先假設）：同一機台內一份 local recipe 為磁碟單一份、多 lot 共用同一 `(機台, recipe)` 紀錄，故鍵為 (機台, recipe) 非 (機台, lot, recipe)；**不另設去重優化**（§3.7），每 (機台, recipe) 獨立處理。待工程師確認 local 確為 per-機台（非 per-lot）。
>
> Low A 始終為**無狀態單-recipe 比對器**：不持有 priority list、不算整批進度、不判 step 完成。協調全在 High A job。

## 8. Diagnosis View（Step 2 / Step 4 節點）

| Display lot | Source |
|---|---|
| total recipes to compare | **golden 全集大小**（該機台全部 recipe，FR-22）；low zone 上報 aggregate |
| current recipe being compared | 上報事件（節流下為近似即時） |
| 每個已完成 recipe 處理時間 | 權威在 Oracle；view 顯示批次同步後的清單 |
| 已完成數 / 進度 | aggregate |
| stale 指示 | heartbeat 超時判定 |

原則：view 是 low zone 事實的**延遲鏡像**。需要逐筆精確時，查 Oracle（tech support 深度 view，OD-4）。

---

## 9. Failure Modes & Escape Hatch

失敗矩陣（Class A correctness / Class B system）詳見 PRD §6。本節補架構層行為，並對應 PRD §6 Class B 之 user 症狀：

| Component failure | Behavior | Maps to PRD §6 symptom |
|---|---|---|
| Conductor / high zone 不可用 | Low zone 把關環自持（D2）；無法發起新 case；進度鏡像停更 | 無法發起新 case / 介面不可用 |
| 跨區 domain API 呼叫中斷 | step2/4 之 compare 無法發起；low zone 既有把關（track-in gate）自持照常 | 預驗停、gate 仍擋；view stale |
| Low zone 元件（dispatcher / constraint / A / Oracle）異常 | 視為無 constraint → fail-open（不擋；D4/D7，⚠ 待確認）；底線為既有 track-in | 下貨不停；本系統不可用期間 G2 降級 |
| Step precheck / postcheck 失敗 | 依 D5 halt，case 停於 failed state | Case 卡在某 step 不前進 |


- **High zone 全掛**：low zone 把關環自持（D2）。在跑機台零影響；無法發起新 case。
- **跨區 domain API 斷**：High→Low compare 呼叫停；無 low→high 出站本就不依賴；low zone track-in gate 自持；view stale。
- **Low zone 元件異常**：constraint 不可用 → fail-open（D4/D7，⚠ 待確認），不擋下貨；底線為既有 track-in 比對；本系統不可用期間 G2 降級。tech support 介入修復。
- **逃生門**（範圍待 OD-3/OD-4 拍板）：
  - Abort case →機台強制留 down。
  - Pause / resume auto transition。
  - Manual override（state 切換、手動標 verified）：限 tech support 最高權限、強制 audit log、UI 明示「正在繞過安全 gate」。即使誤用，track-in 比對地板（D6）兜底——lot 進 track-in 仍由 Low A 即時重比，覆寫後果為 alarm 而非 false PASS。
- **Tool alarm 發生**：定義為本系統 false PASS 事故 → 強制 post-mortem，回溯 constraint 當時為何回 ok（audit trail 必須支撐此回溯）。

---

## 10. 端到端 Trace（逐拍走查）

**[M]** = MariaDB（workflow 權威）、**[O]** = Oracle（驗證權威）。

| Beat | Action | Writes | Interface | State change |
|---|---|---|---|---|
| T1 | 建 case + config | [M] created | — | Case: created |
| T2 | 存在性 check：經 Low A API 查 golden storage（唯讀，僅展示） | — | I2 | — |
| T3 | Trigger | [M] triggered | — | Case: triggered |
| T4 | step1 切 down：workflow 既有積木（I6 自有路徑→機台），非 domain API | [M] step1 | I6 | 機台: down |
| T5 | Low A 落地：snapshot + **golden_version 鎖定（case 級 V0，D10/A5）**；idem-key 去重 | [O] case_local | — | — |
| T6 | Precheck：可切 down | — | — | — |
| T8 | Conductor 輪詢 status=succeeded → transition | [M] step1=done | I2 | Case: step2 |
| T9 | Step 2 起 job（記於 MariaDB）+ retrieve priority list——**High A 內部**，不呼叫 Low A | [M] job | 本地 | — |
| T10 | Precheck：down 確認、golden 可取 | — | — | — |
| T11 | 逐 recipe：fetch golden + **fetch local（自機台取回）** → Low A 比對；結果回 Conductor，每 recipe 單筆 **MariaDB** 寫入 | [M] recipe rows | golden storage + I5 | Recipe: →PASS/… |
| T12 | High backend 輪詢 progress → 鏡像 → diagnosis view | [M] 鏡像（非權威） | I2 | — |
| T13 | 全 PASS → postcheck → status=succeeded；輪詢取得 → transition | [M] | I2 | Case: step3 |
| T14 | step3.precheck-a 暖機：啟動背景預驗 job + prefetch lookahead（取後續 N 個 lot） | — | I4 | — |
| T15 | Precheck：[M] step2 全 PASS；**註冊 constraint（High A orchestrate）→ 讀回確認生效** | [M] | I3a | Constraint: 生效 |
| T16 | 切 up → 讀回確認；status=succeeded | [M] | I6 | 機台: up；Case: step4 |
| T17 | step4.activate：啟用背景預驗 job（workflow task 結束；case 仍 RUNNING，尚未 done，D11） | — | I1 | Case: step4（RUNNING）|
| T18 | 穩態：查 dispatcher 後續 lot → 排優先序 | — | I4 | — |
| T19 | 背景比對 → Oracle（綁 version） | [O] | low 內部（golden storage） | Recipe SM |
| T20 | 派送前 gate：constraint → Low A 查 [O] 即時推導（lot 解禁沒）→ 依 §5 分層回應：a 解禁 / b·c hold+記 miss log / d·e·f fail-open（⚠ D4 待確認；f 為 High A 死之 backstop） | — | I3b | Lot: ok / hold / fail-open |
| T21 | ok → 派送 → track-in：edge server 呼叫 Low A → **即時重比 local vs cloud**（唯一 serialization point）→ PASS 放行 / 不一致 → tool alarm | — | I5 + edge | Lot: tracked-in / alarm |
| T22 | **終態偵測**：golden 全集全數 PASS（FR-22）→ 觸發退場（D11） | — | 本地 | Case: step4 → TERMINATING |
| T23 | **退場收尾**：de-register constraint（撤復歸期 gate，D12 層1）+ 停背景預驗 job | [M] | I3a | Constraint: ACTIVE → DEREGISTERED |
| T24 | case done（交棒回既有 full-auto track-in，此後與 High A 無關，D11） | [M] done | I1 | Case: TERMINATING → DONE |
| TA1 | Abort：[M] aborted → execute abort | [M] | I1 | Case: aborted |
| TA2 | 補償：**確保 down**（經既有積木 I6，讀回確認）；驗證事實不回滾 | [M] | I6 | 機台: down |

> ⚠ **T5 待拍**：`case_local` / case 級 golden_version 鎖（V0）之儲存歸屬未定——Low A 落地（low zone）只寫得到 Oracle，但 §7.3 現定 Oracle 僅承載 Step 4 recipe 結果。出路 (a) 擴 §7.3 收 case 級驗證基準（傾向）／ (b) V0 鎖歸 MariaDB 並改由 High A 寫。**除此暫留項外，Oracle 寫入僅 Step 4（T19）。**

### 10.1 失敗落點（對應 Trace 步驟）
失敗分支落點

| Failure | Surfaced at | Behavior |
|---|---|---|
| Config recipe 不存在 | T2 | 擋在 config 階段（經 Low A 查詢），無 runtime 副作用 |
| Step 2 mismatch | T11 | [O] step2=failed → 輪詢取得 → Conductor halt；機台留 down |
| Step 4 mismatch | T19 | recipe=MISMATCH → T20 推導 hold；其他 lot 照派 |
| Command 呼叫失敗 | T4/T9/T14/T17 | Conductor task 重試；idem-key 保證重送安全 |
| 輪詢失敗 / API 不可用 | T8/T12/T13 | Case 卡（liveness）、view stale；low zone 照常 |
| High zone 全掛 | T17 後 | T18–T21 之 gate 全在 low zone 續行；未驗 lot 經 §5-f fail-open 退回 track-in 地板（不卡貨，惟損預驗效益）。**惟終態 T22–T24（偵測全集全 PASS → de-register → case done）為 high-zone beats**——High A 掛則正常退場停擺，constraint 改由 D12 兜底清除（lease/watchdog → EXPIRED，見 §4.3）。**T17 前掛 = 無人輪詢，case 凍結於安全態** |
| Edge server 不可用 | T11/T19/T21 | 取 local recipe/track-in 無法完成 → 預驗 step2/4 fail；track-in 無法執行（state 切換走 I6 不受影響） |
| Low 元件 timeout / 不可用 | T20 | fail-open（不擋，⚠ D4 待確認）；底線既有 track-in |
| Runtime 改 config | — | 無落點：runtime 只讀 T5 快照 |

### 10.2 判讀檢核點

| # | Claim | Verified at |
|---|---|---|
| C1 | 每事實單一權威，無同一事實雙寫 | 全表「寫入」欄 |
| C2 | Safety path（gate）讀 Oracle（Step 4 結果），永不讀 MariaDB；MariaDB 僅 workflow + Step 2 進度 | T20、§6.1 |
| C3 | Config 快照隔離 | T5、§3.1 末列 |
| C4 | 無跨庫交易：單庫 tx + 冪等 command | T4/T5、T11 |
| C5 | Safety transition 一律讀回實際狀態 | §3.5 各 postcheck（讀回 state）、T15、T16、TA2 |
| C6 | High 不可用最多傷 liveness（case 凍結），不傷 safety——**但 up 後 High 死之「不卡 lot」依賴 §5-f backstop**（否則 b 分支永久 hold = AC 違反，D9 偵測不到）。**C6 成立之前提：f 已實作** | §6.2 (1)、§5-f |
| C7 | Gate 即時推導，無快取核准態 | T20 |
| C8 | Track-in 時 Low A 即時重比為唯一 serialization point（即時重讀，不信任預驗快取）；收掉 T20→T21 之版本窗口，代價為 alarm 而非 false PASS | T21 |
| C9 | **Low zone 對 high zone 零出站呼叫**——C9 保證**方向**（無 low→high），**非「單一 high→low 通道」**。high→low 路徑：I1/I2 比對 + constraint 註冊/de-register（I3a，OD-21 (a)）+ lookahead（I4，OD-23 (b)）+ state I6；gate 答詢（I3b：constraint→Low A→Oracle）為 low zone 內、不出站 | §1.3 跨區路徑、D3 |

---

## 11. Open Items

承 PRD §8 OD-1 ~ OD-10，其中架構層 / 功能層最關鍵數項：

1. **OD-7 golden/manifest 進 low zone 的路徑**——決定 D2（low zone 自持）是否真守得住：比對當下不可依賴跨區鏈在線。
2. ~~OD-8 實機比對判準取得~~ **已關閉**：無外部比對，track-in 與預驗同為 Low A 同一邏輯。
3. **OD-9 單檔比對機制**（搬運 vs hash/manifest）——決定 Step 2/4 每 recipe 的成本曲線，直接影響「驗證超前派工」能否成立。
4. **FR-5 三類 diff 未落地**（功能層最關鍵缺口，PRIORITY P1）——現比對模型僅 **PASS / MISMATCH 兩態**，缺 **MISSING**（golden 有、local 無）與 **EXTRA**（local 有、golden 無）之偵測與處置。落地牽動 §6.1 recipe 狀態機、§7.3 Oracle 結果格式、§3.2 / §3.5、§10.1；**且須先問 track-in 邏輯 owner**（現有比對回幾種結果 / 是否 set 比對 / 預驗清單與 track-in 清單同源）後，再拍 set 層 vs recipe 層偵測（另開一輪）。


---

## Appendix A：對外確認清單（by owner）

本附錄為 §1.5 假設（A1–A8，各帶【驗證者】）、§11 / PRD §7 待對外 OD、§1.3 介面總表 ⚠ 之 **by-owner 聚合索引**——供「找誰確認什麼」之用。**細節（破壞半徑、退路）以 §1.5 / PRD §7 為唯一真相，本表只索引、不複製。** 內部待拍項（OD-1/3/4/5/12/14/20/24/26）為我方自決，不列入。

| Owner | 要確認（摘要） | 指回 |
|---|---|---|
| **Dispatcher owner** | lookahead 是否夠深（涵蓋整窗）/ 順序是否穩定 / down 期是否可得 / High A 直連 down 期跨區路是否通 / lookahead 介面同步性 | A1、A2、OD-17、OD-19、OD-23(b) feasibility、I4 |
| **Constraint System owner** | (i) 未註冊是否預設放行、(ii) 故障是否可 fail-open / 是否提供自動失效（lease/TTL）/ 接哪個 Low A 部署 / 能否 metrics federation / High A 是否具直達能力 / 註冊與 gate 查詢之介面同步性 | A4、A8、OD-11、OD-15、OD-16、OD-25、OD-21(a) feasibility、I3a、I3b |
| **製造流程 owner** | PM 起至復歸完成（含 up 後背景預驗窗口）local / golden 是否凍結 | A3、OD-13 |
| **Golden storage / 發版流程 owner** | case 期間 cloud golden 是否不發新版 | A5 |
| **Track-in / 機台邏輯 owner** | 預驗 recipe 清單與 track-in 比對集合是否同源一致 / 現有比對回幾種結果、是否 set 比對（FR-5 三類化前置） | A7、FR-5（§11）|
| **工程師先確認（再轉 owner）** | lot→recipe 相依清單可得性與取得來源（a 自有映射 / b DB·Oracle / c dispatcher）；來源定則 A7 同源對象隨之定 | A6 |

> **AC 硬前提（最優先）**：A4 / OD-11（constraint 故障可 fail-open）與 A8 / OD-15（constraint 自動失效）——二者不成立則 AC 於 constraint 故障情境不保，須最先對外確認。
