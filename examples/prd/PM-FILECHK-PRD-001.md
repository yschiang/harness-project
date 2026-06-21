# PM-FILECHK-PRD-001
# 機台復歸文件一致性驗證系統 PRD

| Field | Detail |
|---|---|
| Spec ID | PM-FILECHK-PRD-001 |
| Status | Draft v1.2 |
| Date | 2026-06-14 |
| 下游文件 | PM-FILECHK-ARCH-001（System Design，引用本文件） |

---

## Glossary

> **詞彙單一真相已移至 `PM-FILECHK-CONTEXT.md`**(domain-modeling `CONTEXT-FORMAT`;與 ARCH / code 共用)。本 PRD **只用詞、不定義** —— 遇生詞請查 `CONTEXT.md`。

---

## 0. Context & Premise

> 本系統賴以成立之外部前提（§0.1）與不可協商現實（§0.2）；§0.2 以 AC 為首，凌駕所有 G / FR / NFR。工程級拆解（破壞半徑、fallback、驗證者）見 ARCH §1.5（A1–A8）。

### 0.1 Assumptions

> 每條前提必答、標明「若不成立會怎樣」；工程拆解見 ARCH §1.5 A 編號。**掃首欄即知本系統押了哪四個前提**；⚠ = 崩了須重評估整個方向（非僅退 fallback）。

| 前提 | 完整假設 | 若不成立 | ARCH |
|---|---|---|---|
| **P1 · Golden 凍結** | case 期間 cloud golden 不發新版、local 不被第三方變動 | TOCTOU 成真 → G2-a「alarm=0」強保證失效 → 退「逐 recipe 鎖版本」 | A3 / A5 |
| **P2 · Constraint 可 fail-open** ⚠ | constraint / dispatcher 不可用或 timeout 時，行為可配為 fail-open（非預設 hold） | 故障期反擋貨 → **AC 於故障期不成立** → 須改 fail-safe 或自建 gate | A4 |
| **P3 · 清單同源** ⚠ | 本系統自 lot 推導之 recipe 清單 = track-in 實際比對之集合（無漏無多） | 漏項 → gate 放行未驗 recipe → track-in alarm → **打穿整個 G2（含 G2-a）**，至 track-in 才暴露 | A7 |
| **P4 · Lookahead 夠深** | dispatcher 於機台 down 時即給得出足夠深、順序穩定之後續清單 | 暖機無料 / 終態過早退場 → G1 加速效益打折 | A1 / A2 |

> **⚠ P2、P3 最該優先對外確認**：P2 崩 → 整個降級架構地基動搖；P3 崩 → G2 全局有洞且 silent（看似正常、至 track-in 才爆）。P1、P4 崩則只退已知 fallback，不動搖方向。

### 0.2 Domain Reality

> 框死解法空間之**不可協商**世界事實——非選擇，是現實，設計必須繞著走。每條給穩定 ID。**最高者為 AC（Absolute Constraint，下方），凌駕所有 G / FR / NFR；其餘 R-n 框死局部解法空間。**
>
> **判別測試：可協商嗎?** Domain Reality = 你無法決定、只能繞開之世界事實（屬上游、框死解法）。對照 §2.2 Constraint = 你**自己設定**之成功門檻（可調，屬執行護欄）。世界事實之*回應決策*歸決策紀錄（本 PRD 折入對應表，如 §3.2 / §9.1）。

#### AC — Absolute Constraint

**本系統（High A workflow、Low A 比對服務及其編排——即本專案新建之一切）的任何異常或完全不可用，都不得導致機台無法 run lot。**

> **系統總綱（一句話）**：本系統提供「**預驗加速 up**」之效益（metrics = 縮短復歸前等待），底線是「**fail-open 不影響下貨**」（系統異常時退回既有 track-in，不擋 lot）。效益與安全分工：**本系統給加速，既有 track-in 給安全地板**。但因 fail-open 會提升 alarm 機會，故異常須**分層處理、優先救援、不得輕易掉到 fail-open**（NFR-9），且**所有異常與逼近 fail-open 之狀況須有嚴格監控**（NFR-10）。

- 此為最高優先要求，凌駕所有 goal、functional、non-functional requirement。與任何其他條文衝突時，以本條為準。
- 容許之退化：可以收不到效益（G1 不達成）、可以沒有 metrics / diagnosis（可視性已降為 FR，見 §2 支撐性需求）、可以無法發起新 case。**底線是機台仍能 run lot。**
- 達成方向：本系統異常時，機台須能退回「未啟用本系統」之原始 run lot 路徑（與 FR-16 未啟用機台、NFR-1(a) 同一狀態），形同本系統不存在。**此退路具體有二**：(1) 系統自動 fail-open 退回既有 track-in 地板；(2) **user 可改用既有 legacy compare UI 手動完成比對**（legacy workaround，非本系統功能、不在本系統範圍——其存在本身即「本系統挂了仍有路、不卡機」之終極保證）。
- **範圍限定**：本條僅豁免「本系統新建之元件」（預驗、workflow 編排）。下列為**既有業務前提，不在豁免範圍**，其不可用導致 lot 無法進機台不算違反 AC：
  - **Track-in 比對**（edge server 呼叫 Low A 即時比對）——lot 進機台本就存在之門；Low A 此能力不可用時，lot 依既有規則無法進機台，與本系統無關。
  - **既有 constraint system 機制本身**。
- **責任界定**：constraint 之詢問鏈為既有，但「本系統註冊 constraint」為新行為；故本系統註冊之 constraint 於 constraint 不可用時之 fail 語意，由本系統負責對外協調，並主張 fail-open（OD-11 / OD-15）。
- 故本條與 G2 一致：本系統元件不可用時一律 **fail-open**（視為無此功能、不擋下貨；ARCH D4，⚠ 待團隊確認），底線為既有 track-in 比對。不採「fail-safe 擋」——用本系統故障擋貨將違反 AC。代價：本系統不可用期間 G2 降級，僅餘 track-in 地板。

#### Other Domain Realities

- **R-1 Track-in 為不可繞之最終把關** — lot 進機台前，edge server 必呼叫 Low A 即時重比 local vs golden，不一致即 tool alarm。此門為 lot 進機台**本就存在**之地板，不論本系統是否預驗恆執行、不可繞過、不信任預驗快取。（影響：本系統只能當「提早攔截層」，無法取代此地板；fail-open 之所以安全，正因此地板恆在）
- **R-2 Low A 比對服務為單-recipe、並發有上限** — 一次呼叫只比一個 recipe，並發上限為 Low A 之屬性（現為 2–4），非本系統可對外調整之數值。（影響：「比 N 個」之迴圈須在 high zone fan-out；本系統並發須自我約束在此上限內，否則壓垮 Low A 並連帶劣化其既有 track-in，見 NFR-11）
- **R-3 Queue 模式發車那刻無固定分母** — 待派 lot 之相依 recipe 集合為動態（lookahead 浮動），非發車即定之固定清單。（影響：無法以「做了÷該做」量完整性；排程須以 dispatcher lookahead *順序*為可觀測代理，而非以固定 deadline 為目標，見 FR-8）

> **與 §2.2 之對照範例：** 「track-in 不可繞」是 R-1（世界事實，你拆不掉這道門）；「本系統元件故障一律 fail-open」是**決策**（你選的回應，歸決策紀錄，不寫此處）。「Low A 並發上限 2–4」是 R-2（Low A 的屬性）；「本系統 thread pool 設 4」是**設計**（你在上限內選的點，歸 Architecture）。

### 0.3 Problem

機台因 **annual PM、firmware upgrade、硬體維修（如 HDD 更換）、recipe 修改等情境**而需復歸時（**由 user 判斷觸發時機**，非系統自動偵測），復歸前須確認 local 端數百至 1500+ 個文件與 cloud golden 一致；任一不一致即不得運行。現行做法為**逐一取回比對**——每文件一次網路往返加全量傳輸，位於復歸 critical path。痛點：

| 痛點 | 誰受害 | 怎麼受害 |
|---|---|---|
| **比對在 critical path、逐一全量傳輸** | 產線 / ops | downtime 隨文件數線性拉長（1500+ 文件），復歸時間長 |
| **復歸時間不可預測** | 排程 / 產線規劃 | 無法估「多久能 up」，難安排生產與下游銜接 |
| **全比才放行 = 全有或全無** | ops | 即使多數文件早已一致，仍須等最後一個比完才能 up，無法提早局部放行 |

> 一句話：**復歸前的文件一致性驗證卡在 critical path 上、逐一全量比對，使 downtime 長且不可預測。** 本系統即為消除此瓶頸而生（解法見 §4）。

---

## 1. Users & Core Flow

### 1.1 Users

| 角色 | 在意什麼 |
|---|---|
| **User**（Process / IT engineer） | 復歸快不快、能不能自助完成（建 case → 設 config → trigger → 監看）；出事看得到、能介入 |
| **Tech support** | 系統異常時能介入修復、能回溯「當時驗了什麼、gate 為何放行」（介面範圍依 OD-4） |
| **產線 / 排程** | 復歸何時能 up、是否可預測，以便銜接生產與下游 |

> 本系統**不自動偵測**復歸時機——由 user 判斷（PM / firmware / 維修等情境）後主動 trigger。

### 1.2 Core Flow — 一次復歸 run（健康路徑）

健康常態下，一次復歸從 trigger 到穩態的時序（偏離見 §1.3）：

```
User trigger case
  → Step 1 切 down（dispatcher 停派該機台）
  → Step 2 比 priority list（k 個文件，全 PASS 才放行）
  → Step 3 切 up（dispatcher 恢復派工）
  → Step 4 穩態：背景預驗後續文件
        ├ 每個 lot 派工前：gate 查其相依 recipe 已預驗 PASS → 放行
        └ lot 進機台前：track-in（edge → Low A 即時比 local vs golden）→ 一致即通過
  → 第一批背景預驗比完 → 復歸完成
```

> **track-in 是每個 lot 進機台的最後一關**（edge server 呼叫 Low A 即時重比，不一致即 tool alarm；地板性質見 §0.2 R-1）。本系統與 track-in **同一執行者（Low A）、同一比對邏輯**，目的即在 track-in 前讓相依 recipe 已預驗 PASS、令 track-in 必過不觸 alarm（兩層防禦之完整因果見 §2.2）。流程細節（pre/postcheck、狀態機）見 §4 Solution 與 ARCH。

### 1.3 Anomaly Path — 偏離健康路徑時

一次 run 不只「成功」一種結局。所有非健康結果之偵測 → 分流 → 呈現 → 處置，**完整失敗矩陣見 Appendix B**（Class A correctness stop / Class B system failure）；逃生門（人介入出口）見 §5 Features。此處僅標關鍵防呆：

- **「部分完成」（Step 4 mismatch：機台已 up、僅停相依 lot）是合法結果，非硬失敗**——須偵測、送到人面前，但維持機台 up、處置與 halt 不同（見 Appendix B Class A、FR-11）。
- **系統自身故障一律 fail-open**（退回既有 track-in 地板、不卡貨；AC），非 fail-safe 擋貨——降級所失為「提早」非「攔截」（見 §0.2 AC、Appendix B Class B）。

> 一句話：**任何缺口（mismatch / 系統故障 / 逾時 / 靜默未觸發）都不得靜默發生**——皆導向偵測 → 分流告警 → 可下鑽 → 可介入（Appendix B）。

---

## 2. Goals / KPI

成效目標僅二：**G1（時間）** 與 **G2（正確性）**——皆可量測。先述 G1（為何要動）、再述 G2（動了不能破壞什麼）。

**目標（一句）**：在確保壞 recipe 不進機台之前提下，縮短機台復歸前之文件比對等待。

### 2.1 G1 — Time Efficiency

**Baseline**：機台復歸前須將 local 端數百至 1500+ 個 recipe 全數與 golden 比對一致方得放行（§1）。全量比對位於 critical path，downtime 長且不可預測。

**本系統措施**：以「部分前置 + 其餘背景」取代「全比才放行」——
- 前置比對 **priority list（k 個）**：up 前比完即放行。
- 其餘 **(N−k) 個**移至 **up 後背景比對**，由運轉時間吸收。

**時間效益** = (N−k) 個 recipe 自 critical path 移出之比對量（量化見 §2.4 / Appendix A）。

**引入之新風險**：放行時存在「未驗即放行」之 recipe；若其 local 與 golden 不一致，即成機台運行 risk。此 risk 為 baseline（全比）所無，係換取時間之代價——**G2 即為控制此 risk 而設**。

### 2.2 G2 — Correctness

**承 §2.1 之風險**：本系統放行了「未驗即放行」之 recipe，須確保其不致使壞 recipe 靜默進入機台。

**既有最終關卡：track-in 下貨比對（§1）**。為 lot 進機台本就存在之門，不一致即觸發 **tool alarm**；不論本系統是否預驗，此門恆執行，且不可繞過。

**預驗之作用**：於 lot 被派至 track-in **之前**完成其相依 recipe 之比對。預驗與 track-in 為**同一執行者（Low A）、同一比對邏輯**（§1），故「預驗 PASS 之 recipe 於 track-in 必 PASS」。預驗之價值在**使 alarm 不發生**——壞 recipe 於派工前即被攔下、提早處理。

**分層防禦（defense in depth）**：本系統對「local 偏離 golden」採**兩層攔截**——**第一層預驗**（lot 派工前，提早抓）、**第二層 track-in 下貨比對**（lot 進機台前，最後抓）。兩層用同一執行者同一邏輯、比對同一份 local 與 golden。**關鍵性質：兩層各抓一次，預驗漏掉的時間窗由 track-in 補抓**。

**G2 因果鏈**：

1. **成立基礎**：預驗與 track-in 同執行者同邏輯 → 預驗 PASS ⇒ track-in PASS。
2. **兩種變動，性質相反（勿混）**：「預驗 PASS 但 track-in alarm」可能源於預驗後 local 變動或 golden 變動，但二者性質相反——
   - **local 變動 = 偵測目標，非破口**：local 被第三方誤動，正是本系統要抓的。即使預驗那層因「預驗後才被改」而錯過，**track-in 第二層仍會抓到**（兩層各一次）。故 local 變動**必被攔**，差別僅早抓 / 晚抓。**本系統不假設 local 凍結——偵測 local 偏離 golden 即系統目的**。
   - **golden 變動 = 唯一能穿透兩層之破口**：兩層均比對「驗證當下鎖定之 golden 版本」，golden 若於 case 期間發新版，**兩層都仍拿舊版比、均看不到 golden 已變**——此為唯一穿透分層防禦者。故 golden 凍結（case 期間不發版）**為真前提**（見 §0.1 P1 / OD-13）；golden 若可能變，需結果隨版本變動而失效（FR-12）並由 track-in 即時讀當前版本兜底。（鎖定層級之*實作*——case 級 vs 逐 recipe——歸 ARCH §3.3 / D10）
   （此即 TOCTOU 窗口，Time-of-Check to Time-of-Use；於本系統，真正需管理者僅 golden 那一側。）
3. **隱藏前提（A7，清單同源）**：上述「同邏輯」僅指**比對方法**同一，不含「比對清單」。預驗清單由本系統自 lot 推導、track-in 清單來自機台既有邏輯——**執行者同一 ≠ 清單同源**。預驗清單若漏 recipe，「預驗全 PASS」不蘊含 track-in 通過。故 G2 另依賴 **A7（兩清單同源）**，待 track-in 邏輯 owner 確認。（A1~A8 為 ARCH §1.5 假設編號，本節僅指涉。）
4. **第一層失效之兜底（分層的價值）**：本系統降級（fail-open，元件不可用時不擋貨）時，**第一層預驗失效**，未驗 lot 直入 track-in；但**第二層 track-in 仍在**，壞 recipe 仍被攔下並 alarm——攔截僅由「提早」退化為「track-in 時」（早抓 → 晚抓）。**第二層保證壞 recipe 絕不漏進機台；降級所失為「提早」，非「攔截」**。

**兩批 recipe，保證強度不同**（舊稱 G2-a / G2-b 路徑）：priority list（k 個，**= G2-a**）於 config-time 經存在性檢查（§3.1 驗 golden 存在）、且於 up 前比完，故其早抓最穩；lookahead 尾段 recipe（**= G2-b**）未經此前置檢查、於 up 後背景比，正常時亦早抓，但降級（fail-open）時退化為晚抓——此即**結構性晚抓**之來源（對應 ARCH §4-c）。兩批之壞 recipe 皆由 track-in 第二層兜底，差別僅在「早抓多穩」。

> **尾段（G2-b）升為「最穩早抓」之條件**：完整條件 = **A1 ∧ A2 ∧ A6 ∧ A7**（lookahead 夠深 ∧ 順序穩 ∧ 清單可得 ∧ 清單同源）；全成立 → 尾段達 priority list 級，任一不成立 → 結構性晚抓無法完全消除。驗收不得以「尾段 alarm = 0」為標準，直至四假設確認。（註：原「將存在性檢查擴及 lookahead recipe」之構想已移除——「golden 缺檔」由內容比對之 MISSING（FR-6）+ FR-11 既已攔下，獨立存在性檢查不增 coverage；**ARCH §3.1 對應設計待一併重看**。）

### 2.4 KPI

下列 KPI 用到「早抓 / 晚抓 / 漏網 / 結構性晚抓」四詞，定義先列：

| 術語 | 定義（錨回既有詞） |
|---|---|
| **早抓** | recipe 於該 lot 被派工**之前**（預驗階段）即比對完成。理想態——lot 尚未到 track-in 即確認一致。 |
| **晚抓** | recipe 延至 **track-in**（§1 既有最終關卡）才比到，**即既有 tool alarm 觸發之時刻**。壞 recipe 仍被攔下，惟失去提早預警。 |
| **漏網** | 壞 recipe 進入機台、未被任何關卡攔下。此為 **track-in 下貨比對（§1）之兜底對象**——既有地板必抓，故漏網非本系統 KPI；本系統僅為其提早攔截層，非最終防線。 |
| **結構性晚抓** | 因 lookahead 尾段來不及前置（非系統故障，係換取時間之正常代價）而落至 track-in 才比之 recipe。容許 >0，須極小化。 |

| Goal | KPI（量測指標） |
|---|---|
| **G1（時間）** | down-to-first-productive-lot time；**省時 = (N−k)·t**（N=recipe 總數、k=priority list 大小、t=單 recipe 比對時間；並發為系統內部責任，不計入。詳 Appendix A） |
| **G2（正確性）** | **該抓未抓數 = 0**（紅線）；**結構性晚抓數**極小化（漏網不計——非本系統 KPI，見下） |

> **KPI 概念澄清（alarm 非失敗）**：「tool alarm = 0」之舊述不夠精準——**alarm 非失敗，係「晚抓」之信號**（local 被誤動本應被抓，alarm 為預期結果）。據此釐清三者：
> - **漏網**（壞 recipe 進機台）由 track-in 既有地板兜底，**非本系統 KPI**——本系統僅為提早攔截層。
> - **該抓未抓**（應驗未驗）：本系統本可於預驗階段攔下、卻因系統異常（fail-open / 掛掉 / 漏派）未攔之壞 recipe——**本系統失職，紅線、必須 0**。
> - **結構性晚抓**：lookahead 尾段來不及前置之正常代價——容許 >0、極小化。
>
> 該抓未抓與結構性晚抓**皆「延至 track-in 才被攔」，性質卻相反**：前者係故障失職、後者係換時間之正常代價。baseline（全比）三者皆 0；本系統以「容許結構性晚抓」換取 (N−k)·t（見 Appendix A），惟死守該抓未抓 = 0。

### 2.5 System Risks

本系統為**新增於既有系統之上的組件**，其真正 risk 不在比對機制本身（兩層防禦健康運作、local 被誤動必被抓、golden 變動有假設與 C8 兜底），而在**「此新組件故障時，是否反而害了原本運作正常的系統」**。歸結為兩條，皆冠以「因系統問題」：

| Risk | 違反 | 定義 |
|---|---|---|
| **因系統問題卡貨** | **AC** | 本系統故障 →機台無法 run lot（本應 fail-open 退回原路，卻卡住派貨） |
| **因系統問題該抓未抓** | **G2** | 本系統故障 → 第一層預驗本可攔下之壞 recipe 未攔到（失職） |

> **不是本系統 risk 者（勿混入）**：(a) **漏網**——track-in 第二層兜底，非本系統責任；(b) **local 被誤動 / golden 變動**——前者是偵測目標、後者有假設與 C8 兜底，皆屬機制層；(c) **效益未達**（省時、down-to-up）——屬 G1 成效，非 risk。本系統之 risk 邊界，嚴格限於「因自身故障而違反 AC 或 G2」。

### 2.6 Precedence

**G2 > G1**：兩者衝突時以 G2 為準。但此規則之上仍是 AC（系統異常不得卡 lot）——當「守 G2」會導致卡貨時，AC 凌駕，寧可 fail-open 接受晚抓（alarm），不卡機台。故優先序：**AC > G2 > G1**。

### 2.7 Supporting Requirements

下列為「能力需求」而非「可量測成效」，故不列 KPI，改以 FR 強制：

- **驗證過程可視、可介入**：diagnosis view（FR-14/15）、逃生門與 tech support 介入（FR-18/19）。
- **驗證結果可稽核**：verification report（FR-17）+ 專責 audit trail（FR-17.1）。

（此二者於舊版曾列為 G3 / G4，因屬能力需求而非成效指標，降為 FR 承載。）

## 3. Scope

### 3.1 In Scope

本系統負責機台復歸之**文件一致性驗證與其加速**，具體包含：

- **預驗加速**：將 priority list 文件於機台切 up 前比對完成、其餘文件移至 up 後背景比對，縮短 down-to-up（§4 Solution）。
- **Per-lot gate**：每個 lot 派送前，確認其相依 recipe 已驗證一致，否則 hold（透過既有 constraint 機制）。
- **異常偵測與分流**：mismatch / 系統故障 / 逾時等之偵測、告警、降級處置（§5 Features）。
- **驗證結果之可視、可稽核**：diagnosis view、verification report、audit trail。

> 安全地板（track-in 即時比對）為**既有**、非本系統新建；本系統為其**提早攔截加速層**（見 §1.2 Core Flow / §0.2 R-1）。

### 3.2 Out of Scope

> Scope creep 解藥 = 明寫「不做什麼」。每項裁決限「不做 / 留後續(vN) / 不適用」，附理由，不可留空。任何新功能提案先對照此表。

| 項目 | 裁決 | 理由 |
|---|---|---|
| **Old RMS 之復歸驗證** | **不做** | Old 規劃逐步 retire，不值得整合（roadmap 決策，可協商；retire 後此項消失）。Old 機台仍受既有 track-in 兜底，僅無加速 |
| **Scanner RMS 之復歸驗證** | **留後續（合一後）** | Scanner 規劃架構合一至 New（roadmap 決策，可協商）；合一後其機台*即成為* New、自動納入本系統範圍——非「之後為 Scanner 單獨做」，而是 Scanner 併入 New |
| PM 作業 SOP | 不適用 | 作業流程，非本系統能力範圍 |
| Cloud storage 平台選型 | 不適用 | 基礎設施選型，另有 owner |
| Dispatcher / constraint system 本身之改造 | 不適用 | 既有系統，本系統僅*使用*其既有註冊 / 詢問機制，不改造其本體 |
| Golden copy 本身之正確性與變更管理 | 不適用 | golden 之 owner 另屬；本系統僅保證 local 與 golden *一致*，不保證 golden 本身正確 |

> **裁決性質註：** 前兩列（Old / Scanner）為 roadmap **決策**（可協商，哪天不 retire / 不合一則此裁決變）；後四列為「不適用」（別人 owner 或非本系統能力），非本系統可裁量。此區別正是裁決欄能攤、純清單會藏掉的。

### 3.3 Applicability

本系統之適用範圍有二維——**哪套 RMS** 與 **哪種機台**：

**RMS 維度**：production 中並存三套 RMS（**Old / Scanner / New**，見 `PM-FILECHK-CONTEXT.md`），**本系統僅服務 New**。此非領域現實，而是 roadmap 決策（可協商，裁決見 §3.2）：Old 規劃 retire、Scanner 規劃合一至 New（合一後其機台即成 New、自動納入）。Old / Scanner 上之機台仍受既有 track-in 兜底，僅未享本系統加速。下文「機台」「復歸」均指 New 上之機台。

| RMS | 既有 track-in 地板 | FILECHK 預驗加速層（本專案） | 裁決 |
|---|:---:|:---:|---|
| **Old** | ✓ | ✗ | 不做（規劃 retire） |
| **Scanner** | ✓ | ✗ | 留後續（合一後自動納入） |
| **New** | ✓ | ✓ | **本系統服務對象** |

**機台維度**：本機制之效益與機台待驗 recipe 數量成正比。對 recipe 量少或比對快之機台，並行批次趨近於零、省時有限，卻仍需承擔配置與 gate 擋派工成本，不宜開啟；適用對象為 recipe 量大或比對耗時長之機台（見 §5 Admin / FR-16）。惟 recipe 量大者，up 後背景取檔與生產之資源競爭亦較顯著（OD-12），啟用判準須一併評估。

---

## 4. Solution Overview

提供 4-step workflow template（high zone Conductor）。User 基於 template create case、設定 config、trigger；trigger 後 Step 1–4 auto transition。

| Step | Action | Success criteria |
|---|---|---|
| 1 | 切換機台 state → down，dispatcher 停止派送 lot | state 切換完成 |
| 2 | 依 user config 之 priority recipe list（by 機台 id）執行機台 vs cloud 比對 | list 全數比對完成且零不一致 |
| 3 | 切換機台 state → up，dispatcher 恢復派送 | state 切換完成 |
| 4 | 詢問 dispatcher 後續派送 lot，對應 recipe 優先背景比對 | 穩態持續運作 |

Invariant 定義：每個 lot 執行前，其相依 recipe 須已驗證一致。機台 up 不代表全部文件驗畢；correctness 由既有 constraint system 於派送前逐 lot 把關。

Priority list 大小（k）為 tradeoff 旋鈕：k 大則 down-to-up 長、但 up 後 gate 幾乎不擋；k 小則 up 快、但背景未追上時 gate 擋派工風險高。Priority list 的內容與大小即在此曲線上選點，為 FR-1.1 之深層意義。

Step 2 與 Step 4 之預驗用途不同：Step 2 為「切 up 前」一次性閘門（確認 priority list 全 PASS 才 up，結果供 workflow 自用）；Step 4 為「派每個 lot 前」持續閘門（結果供 constraint gate 查）。詳見 ARCH §7。

---


## 5. Features & Requirements

> **寫法約定：** 以 **feature** 分組（一個 feature = 一個能力，純名字當標題、不編號）；每條需求講清「**誰 / 做什麼 / 為什麼**」（看得懂優先，不強制 user story 句型）；每 feature 附「**為何存在**」與 AC（驗收條件）。需求 ID 用全域流水 **FR-n** 跨 feature 連續；**有意義之父子關係**（如 auto transition 之 pre/postcheck、逃生門之四手段）保留 `FR-n.m` 子項，其餘平鋪。

### 5.1 Priority & Risk Overview

> **本專案之 FR / NFR 優先序評級獨立成檔**：見 PM-FILECHK-PRIORITY-001（採 Criticality C0–C3 × Priority P1–P3 雙軸 + risk-first 排序）。feature 之 P0–P2 粗略時程併入 §5.2 各 feature 標題下方標註。

### 5.2 Feature Details

---

#### Workflow Orchestration

`P0` · all

**為何存在：** user 需要一條「按下 trigger 就自動跑完復歸驗證」之編排，把切 down → 預驗 → 切 up → 穩態背景預驗串成可自動推進、失敗即停的流程，免得逐步手動操作、漏判 step。受益者：user（操作復歸）。

| ID | 需求（誰 / 做什麼 / 為什麼） |
|---|---|
| FR-1 | **Workflow template**：系統提供固定 4-step workflow template；user 基於 template create case 並 trigger |
| FR-1.1 | **Priority list config**（FR-1 之配套設定物）：系統提供 priority list config object（by 機台 id，可重用，含優先比對 recipe 清單）；case 於 trigger 時基於 template + 選定之 config object 建立。config 大小 k 為 down-to-up 與 gate 擋派工風險之 tradeoff 旋鈕（見 §4） |
| FR-2 | **Auto transition**：trigger 後 Step 1→4 auto transition——唯有當前 step 既「執行無誤」又「達成其 success criterion」方自動前進；否則停止並依 FR-3 之異常分類處置（設計見 ARCH §3.2 / D5） |
| FR-2.1 | **Step pre/postcheck**（FR-2 之細化）：每個 step 須定義 precheck / procedures / postcheck。Precheck 驗證前一節點已傳遞正確結果、通過方可啟動本節點；postcheck 通過方可 transition |
| FR-3 | **異常分類與分流處置**（跨 feature 失敗處理總綱）：step 之「未前進」須**區分兩類、分別處置**（勿混為單一「失敗」）：<br>**(E) 執行異常（execution error）**——step 因系統因素無法產出有效結果（infra / 例外 / timeout / 依賴不可達）。屬**系統失敗**：停止 transition、上報系統錯誤、依降級策略救援或 escalate（機台於 Step 2 仍 down；Step 3/4 期間依 NFR-1 fail-open）。對應 Appendix B Class B。<br>**(C) 比對不一致（correctness stop）**——step 執行成功、但 success criterion 未達（**Step 2 比出 MISMATCH / MISSING / EXTRA 即屬此類，其 mismatch 處置以本條為準**）。屬**結果不一致**（非系統失敗）：halt、機台維持 down、產出 diff 清單供人工修復，修復後 resume 或重 trigger（見 FR-8 硬安全閘 / FR-19 resume）。對應 Appendix B Class A。（Step 4 之 mismatch 因機台已 up、處置不同，另見 FR-10）<br>二者**處置路徑不同**（E 救系統、C 修 recipe），ARCH 須據此分流。**本條為 Appendix B Failure Matrix、FR-10、逃生門諸條共同依附之失敗分類基準，故獨立成條、不附屬於 FR-2** |
| FR-4 | **Trigger precondition & concurrency**：(a) 同一機台同時僅允許**一個 active case**——已有進行中之 case 時不得再 trigger（防重入 / 防雙 case 衝突）；(b) trigger 前機台須處於可接受之起始狀態（系統須檢核並拒絕不合法之 trigger）；(c) 切 down（Step 1）僅停**後續**派送，**已 in-flight 之 lot 由 user 於 trigger 前自行確認妥當**（系統不自動 drain）。確切起始狀態判準待定（見 OD-3 相關 / 新增 OD） |

**AC：**
- Trigger 後無人工介入即依序推進 Step 1→4，任一 step 失敗則停於該 step、不前進。
- 已有 active case 之機台再次 trigger 被拒。
- 每個 step transition 前其 postcheck 通過、後其 precheck 通過。

---

#### Config-time Validation

`P1` · all

**為何存在：** priority list config 可重用，但「清單裡的 recipe 是否還存在於 cloud」會隨時間變。若不在 config / trigger 階段先擋掉缺檔，會拖到 runtime 才發現、甚至漏到 track-in 才爆。提早擋 = 把「golden 缺檔」這類問題擋在最前面。受益者：user（早知道 config 壞了）、G2（少一類晚抓來源）。

| ID | 需求（誰 / 做什麼 / 為什麼） |
|---|---|
| FR-5 | **Config-time existence check**：建立 priority list config object 時，系統逐項 check recipe 存在於 cloud storage（存在性與可讀性），不存在則擋下（config 不可用於 trigger）。Check 範圍僅及 cloud 側、不保證 runtime 比對 PASS，須對 user 明示 |
| FR-5.1 | **Re-check at trigger**（FR-5 於啟動時點之重施）：config object 可重用，但 golden 會隨時間變動。故 trigger 啟動時，系統須對該 config 之 recipe 清單**重新執行存在性檢查**（如 FR-5，但於啟動當下），不得沿用建立時之舊結果；缺檔或不可讀則該 trigger 失敗。（與 FR-9「結果綁定當下狀態」同精神，但作用於 config 層 / 啟動時點） |

**AC：**
- 建立 config 時任一 recipe 不存在於 cloud → config 被擋、標錯誤列、不可供 trigger。
- Trigger 啟動時重跑存在性檢查；缺檔則 trigger 失敗，不沿用建立時舊結果。

---

#### Comparison

`P0` · all

**為何存在：** 整個系統的正確性地基——「一致」到底怎麼定義。若只比內容不比集合（檔多了 / 少了），會放過「該有的檔不見了」這種致命情況。把「集合 + 內容雙重一致」釘死，才有 G2 可言。受益者：G2（正確性）。

| ID | 需求（誰 / 做什麼 / 為什麼） |
|---|---|
| FR-6 | **Compare success criterion**：比對成功之條件 = **集合一致**（local 與 golden 之 recipe 數量與檔名皆相同）**且逐檔內容一致**；任一不符即失敗。失敗輸出三類 diff：**MISMATCH**（檔存在但內容不符）/ **MISSING**（golden 有、local 缺）/ **EXTRA**（local 有、golden 無）。三類皆為「未達集合+內容一致」之違反，均視為比對失敗（對應 FR-3(C)） |

**AC：**
- local 與 golden 之檔名集合不同（多檔 / 缺檔）即判失敗，非僅比內容。
- 失敗時輸出之 diff 明確標示 MISMATCH / MISSING / EXTRA 三類。

---

#### Safety Gate & Pre-verify

`P0` · all

**為何存在：** 本系統最核心的安全與效益所在。它要同時保證兩件看似衝突的事：**壞 recipe 絕不在未驗一致時進機台**（安全，守 AC/G2）、又**讓機台早點切 up 不等全比完**（效益，G1）。手段是「硬閘擋住提前切 up + per-lot gate 逐項把關 + 背景預驗排程逼近派工順序」。這組 feature 出問題 = 卡貨（破 AC）或漏驗（破 G2），故風險最高。受益者：AC（不卡貨）、G2（不漏驗）、G1（加速）。

| ID | 需求（誰 / 做什麼 / 為什麼） |
|---|---|
| FR-7 | **Hard safety gate**（不得提前切 up）：機台不得由 down 切 up（Step 2 → Step 3），除非 priority list 之比對結果為 **100% PASS**（依 FR-6 之集合+內容一致）。任一 recipe 未 PASS（MISMATCH / MISSING / EXTRA）或未完成比對即不得切 up，機台維持 down（屬 FR-3(C) correctness stop）。**此為本系統最核心之安全不變量，不得以任何 config 或旗標繞過** |
| FR-8 | **Per-lot gate**：任一 lot 派送至機台前，其相依 recipe 須已驗證與 cloud 一致，否則不得派送。此把關透過既有 constraint system 達成（by 機台 id 註冊，dispatcher 派送前詢問） |
| FR-9 | **Pre-verify before track-in**：系統須確保每個 lot 於其 track-in 前，相依 recipe 已完成預驗且為 PASS。**排程目標以 dispatcher lookahead 順序逼近 track-in 時機**（本系統不可觀測 dispatcher 實際 track-in 時點，故以「即將派送之順序」為可觀測代理，非以 deadline 為目標）；此為避免 tool alarm（G2）之核心功能要求。**與 FR-8 之分工**：FR-8 = 派送前 gate 之強制把關（未驗一致即不放行，硬約束）；FR-9 = 預驗排程（使 gate 到時多半已 PASS、不致頻繁 hold，G1 效益）。一為強制、一為排程，不重疊 |
| FR-10 | **Dispatcher-order priority**：與 dispatcher 整合，以其即將派送之 lot 順序作為業務優先序來源，據以動態調整背景比對優先序。（前提：機台 down 時 dispatcher 即給得出該機台 lookahead——依 OD-19；若 down 時 lookahead 為空，退回 up 後才暖機之 OD-19-A） |
| FR-11 | **Step 4 mismatch handling**：Step 4 背景比對發現某 recipe mismatch 時，系統須：(a) 標記該 recipe 為 FAIL；(b) **暫停派送相依該 recipe 之 lot**（不影響不相依之 lot，機台維持 up）；(c) 發出 alert。對應 Appendix B Class A 之 Step 4 列。（**為何單列：Step 4 之機台已 up，須維持 up、僅停相依 lot，違反「halt + 維持 down」通則，故需專條。Step 2 之 mismatch 由 FR-3(C) 通則處置涵蓋。**） |
| FR-12 | **Result-version binding**：系統須將每筆驗證結果**綁定**至「驗證當下之 golden 版本 + local 狀態」，並在其後任一方變動時**使該結果失效**（不得再作為放行依據、須重驗）。即系統主動維護結果之時效性，而非沿用過期結果 |
| FR-13 | **Constraint registration lifecycle**：系統須管理本系統於 constraint system 之**註冊生命週期**：切 up 前（Step 3 pre）註冊（by 機台 id），case 正常結束 / 停用 / abort 時 de-register；註冊與解除均須留 audit（FR-17.1）。註冊路徑與失效設計見 OD-21 / OD-15 |

**AC：**
- priority list 未 100% PASS 時機台不切 up，且無 config / 旗標可繞過此閘（FR-7）。
- 未驗證一致之 lot 不被派送（gate hold）。
- golden 版本或 local 變動後，原 PASS 結果失效、須重驗，不被當放行依據。
- case 結束 / abort 後 constraint 已 de-register（不殘留孤兒 constraint）。

---

#### Diagnosis View

`P2` · all

**為何存在：** 復歸跑很久，user 需要看得到「進度走到哪、哪個 recipe 卡住、是真停了還是只是上報中斷」，否則無從判斷該不該介入。受益者：user（監看 + 判斷介入時機）。

| ID | 需求（誰 / 做什麼 / 為什麼） |
|---|---|
| FR-14 | **Progress view content**：user 點選 step 節點可見：total recipes to compare、current recipe being compared、各已完成 recipe 處理時間、已完成數 |
| FR-15 | **Stopped vs stale**：view 須可區分「比對已停止」與「進度上報中斷（stale）」 |

**AC：**
- step 節點顯示總數 / 當前 / 各 recipe 耗時 / 已完成數。
- 「已停止」與「stale（上報中斷但仍在跑）」在 view 上可區分，不誤判機台卡死。

---

#### Escape Hatch

`P1` · all

**為何存在：** 系統 auto retry / 分層降級用盡後，總得有「交給人」的時刻——此時 user 與 tech support 需要一組替代手段把卡住的局面解開，**保證機器不會卡著還不回去**（守 AC）。受益者：user / tech support（脫困）、AC（不卡機）。

> **逃生門之定位（避免與防禦層混淆）：** 逃生門 = auto retry 用盡後**人為**之脫困出口，**不是**抓壞 recipe 的防禦層。任一逃生門手段**皆不得繞過既有 track-in 比對**（OD-5 / ARCH D6）——人就算 manual override 亂標 verified，track-in 地板仍即時重比，覆寫後果為 alarm（看得見、可擋）而非 false PASS（壞 recipe 靜默進機台）。故逃生門站在防禦層**之外、被其兜底**。
>
> **逃生門之外的最終退路（非本系統功能）：** 若連逃生門都解不開、或 user 想完全繞開本系統，user 可改用**既有 legacy compare UI** 手動完成比對——此為 legacy workaround、**非本系統提供之功能、不編 FR**，但其存在即「本系統挂了仍有路、不卡機」之終極保證（呼應 AC）。本系統對此不做任何整合，僅「不阻擋」。

| ID | 需求（誰 / 做什麼 / 為什麼） |
|---|---|
| FR-18 | **Abort**：user 於任意情境皆可發起，放棄整個 case、機台留於 down，後續切 up 交由原流程 / 人工 |
| FR-18.1 | **Stuck-at-up fallback**：當切 up 之前置作業（Step 3 pre：註冊 constraint / 暖機取 lookahead）因外部依賴失敗而卡住、機台仍在 down 時，系統須提供 user 一個 fallback，使機台能脫離本系統之卡滯狀態（case 未失敗、僅卡在上不去，故不必整個 abort）。**fallback 不得繞過既有 track-in 比對**（對齊 D6 / AC）。所有 fallback 動作留 audit。**fallback 確切語意待定（見 OD-20）** |
| FR-18.2 | **Resume / re-trigger**（retry in new system）：對 correctness stop（如 Step 2 比出 MISMATCH），於人工修復 recipe 後，系統須支援 **resume 或重 trigger**：resume 自中止點續跑（已 PASS 且 golden version 未變者跳過，依 NFR-7），重 trigger 則重跑整批。二者皆須重驗曾 FAIL 之 recipe，不得沿用修復前結果（依 FR-12） |
| FR-18.3 | **Pause / manual override**：系統提供 **pause / resume**（暫停 auto transition、再續跑）與 **manual override**（手動切 state / 手動標 verified）。**manual override 限 tech support 最高權限，須強制 audit log 並於 UI 明示「正在繞過安全 gate」**；即便誤用，track-in 地板（D6）仍兜底（覆寫後果為 alarm 而非 false PASS，對齊 OD-5）。pause / resume 與 override 之確切能力範圍依 OD-3 |
| FR-19 | **Tech support intervention**：系統故障時 tech support 可介入修復；介面位置與權限依 OD-4。所有介入動作須留 audit log |

**AC：**
- abort / fallback / resume / pause-override 四者皆可用，且互斥不重疊、合計涵蓋所有脫困出口。
- 任一逃生門手段執行後，lot 進 track-in 仍受既有比對把關（不繞過 track-in）。
- 所有逃生門動作（含 manual override）留 audit log；override 於 UI 明示繞過安全 gate。

---

#### Admin

`P2` · by 機台 id

**為何存在：** 本機制只對 recipe 量大 / 比對耗時長之機台有效益（見 §3.3 適用範圍），故需 admin 能 by 機台 id 開關，避免在不划算的機台上徒增成本。受益者：admin（控制啟用範圍）。

| ID | 需求（誰 / 做什麼 / 為什麼） |
|---|---|
| FR-16 | **Admin enable/disable**：admin 可管理本功能於各機台之啟用狀態（enable / disable，by 機台 id）。未啟用之機台不受本系統影響，沿用原有復歸流程。啟用判準見 §3.3 適用範圍 |

**AC：**
- admin 可 by 機台 id 開 / 關本功能。
- 未啟用之機台行為與「未裝本系統」完全一致。

---

#### Audit & Reporting

`P1` · all

**為何存在：** 承「驗證結果可稽核」——事故（尤其 track-in alarm）發生時須能回溯「當時驗了什麼、gate 為何放行」，且每 case 須有結果交付物可事後查。report = 結果快照、audit = 過程足跡，互補。受益者：tech support / 事故調查（回溯）、稽核。

| ID | 需求（誰 / 做什麼 / 為什麼） |
|---|---|
| FR-17 | **Verification report**：**每 case 終態時產出 verification report**（機台-readable + human summary 雙形式），內容至少含：(a) 整體結論 PASS / FAIL；(b) **逐 recipe 結果**（recipe 識別、PASS / FAIL〔MISMATCH / MISSING / EXTRA〕、所綁 golden version、比對完成 timestamp）；(c) 各失敗 recipe 之 diff 清單（三類）；(d) case 起訖時間與涵蓋 recipe 總數。report 須**上傳留存且事後可 by 機台 id 取得** |
| FR-17.1 | **Audit trail**（FR-17 之過程足跡互補）：系統須留完整 audit trail，記錄每一驗證動作之足跡，使事故（尤其 track-in alarm，見 Appendix B Class A）可回溯。至少涵蓋：每 recipe 之預驗時點與當時 golden version、gate 放行 / hold 決策、constraint 註冊 / de-register、fail-open 觸發、tech support 介入（FR-19）與逃生門動作（FR-18～18.3，含 abort / fallback / resume / pause / **manual override**）。底層儲存見 NFR-6；**audit 為安全與事故調查所需，非僅 nice-to-have** |

**AC：**
- 每 case 終態產出含逐 recipe 結果 + diff + 起訖時間之 report，可事後 by 機台 id 取得。
- audit trail 涵蓋預驗 / gate / constraint / fail-open / 逃生門諸動作，足以回溯 track-in alarm 事故。

---

## 6. Non-Functional Requirements

> NFR 以**一條一列**之清單為主（每條一個可引用 ID + 所屬品質 Aspect）；逼漏靠表下之**覆蓋檢查**——反向列出「模板 Aspect 中未被任何 NFR 覆蓋者」，標 **TBD**（該答未答、待補）或 **NA**（已評估、不適用）。本系統為 **Workflow / Orchestration 型**，覆蓋檢查涵蓋 Common Base 與 Workflow 兩組 Aspect；API / 批次型之 Aspect 不適用。

> **編號說明**：NFR-2（原「不得修改 local」）已刪——純驗證、不改 local，退化為「不做它本就不做的事」。NFR 編號維持原序以免交叉引用全毀。

| ID | NFR | Aspect | Requirement |
|---|---|---|---|
| **NFR-1** | Fail-open on unavailability | Failure Handling | 元件或外部依賴不可用（timeout / 斷線 / 失敗）時 **fail-open**（視為無此功能、不擋貨，由既有 track-in 兜底），**不採 fail-safe 擋貨**（違反 AC）；代價為該期間 G2 降級、僅餘 track-in 地板。（⚠ 重要決策待團隊確認，ARCH D4 / OD-24） |
| **NFR-3** | Same-source compare code | Retry / Consistency | 預驗、constraint 詢問、track-in 比對採**同一份比對 code**（同源 code 之多部署，版本須一致），否則判準分岔致預驗 PASS 但 track-in alarm。（「清單同源」之外部前提屬假設，見 ARCH A7） |
| **NFR-4** | Safe re-run | Idempotency | 流程中斷後可安全重跑，無 partial state 殘留；配合冪等鍵（idem-key = case+step+recipe+attempt）、同 recipe 重比安全。 |
| **NFR-5** | Concurrent capacity | Scalability | 同時進行 PM 驗證之機台數與吞吐需求 **TBD（待 PM 提供業務數字）**；新增機台不需改架構。 |
| **NFR-6** | History visibility | Observability / Traceability | MariaDB 記錄每 job/recipe 狀態（pending / running / done-PASS / done-FAIL / failed）與時戳，使可知（a）歷程走到哪、（b）哪個 recipe hang 太久；能跨 step 還原某 case 軌跡。適用 Step 2 / 4。 |
| **NFR-7** | Resumable（kill 後不重跑全部） | Partial Failure Handling | 中止後重啟讀 MariaDB、僅重跑未完成者，done-PASS（golden version 未變）跳過。Step 2 為固定清單續跑；Step 4 穩態續跑指「不丟已驗結果、不從頭預驗」。 |
| **NFR-8** | Availability / Recovery | Failure Handling | recovery 限本系統建之元件；HA 由既有平台基建提供。**MariaDB 非安全關鍵**（gate 讀 Oracle 不讀 MariaDB）→ RPO 寬；**Oracle 安全關鍵**、既有高可用。RTO 30 分為極端故障保險上限。**Blast radius**：High A 不可用 → N 台 Low 同時失預驗效益，惟全 fail-open 至 track-in、不卡貨 → 大但非 unsafe。（HA 實作見 ARCH §6.2） |
| **NFR-9** | Layered degradation（不得輕易 fail-open） | Failure Handling | 元件異常須**分層處理**、fail-open 為**最後手段**：「未驗完 / Oracle 查無」先拉高優先序 + retry，唯機制真不可用才 fail-open。壓低 fail-open 發生率 → 壓低 alarm 機會。（分層決策見 ARCH §4） |
| **NFR-10** | Strict monitoring | Observability / Honesty | 嚴格監控「逼近 / 已 fail-open / 機制健康度」，使人能在 alarm **之前**介入（未驗完次數、constraint 打不到 Low A〔需 metrics federation OD-25〕、fail-open 次數、alarm 次數、預驗落後幅度）；降級與盲區須明確標註，不讓使用者誤信。 |
| **NFR-11** | No downstream overload | Performance / Concurrency | 預驗對 Low A 之並發須自我約束在其容量上限內（現 2–4），不過載而劣化既有 track-in；本系統自我控制並發、非對外 enforce 數值。 |

**覆蓋檢查（逼漏：模板 Aspect 中未被上列 NFR 覆蓋者）**

| 未覆蓋之 Aspect | 判定 | 說明 |
|---|---|---|
| **Deployability / Rollback** | **TBD** | 上線策略（canary / 分批）、零停機、回滾時間、組態管理**尚未定義**——須補。 |
| **Long-Running / Timeout** | **TBD** | 單次比對自我 timeout（T_compare）之**逾時 / 卡住門檻 TBD**（暫定值見 ARCH）。 |
| **Migration / Coexistence** | 部分（靠 NFR-1） | 本系統為既有 track-in 之**疊加層**、非取代，可隨時 fail-open 退回「未裝本系統」（NFR-1 即天然「切回舊路」）；**雙跑驗證細節 TBD**。 |
| Operability / Dependencies | NA | 複用既有平台基建、**不新增有狀態系統**、現有團隊維運——無新依賴。 |
| Invasiveness / Adoptability | NA | 對既有 loader：Tier 0/1 零修改、僅 Tier 2 需配合（§4）；新機台套封裝即納管。 |
| Security / Access | NA | 內部監測、沿用既有叢集權限——無新增存取面。 |
| State Consistency | NA | Workflow 狀態落 MariaDB、機台 state 讀回確認——既有積木保證。 |
| Concurrency / Ordering | 部分（靠 NFR-11） | 並發上限由 NFR-11 管、同一機台僅一 active case（FR-4）；**背景預驗派工順序保證 TBD**（依 dispatcher lookahead）。 |

> **須補之 TBD**：Deployability/Rollback、Long-Running/Timeout 門檻、雙跑驗證、派工順序保證、各延遲/吞吐數字。**NA 項已評估不適用，非遺漏。**

---

## 7. Roadmap

> ⚠ **完整分階段交付計畫（時序 / 批次 / 里程碑）尚未規劃，TBD。** 下表僅由 §5 features 之 P0/P1/P2 優先序推得「概略交付順序」，**是優先序、不是承諾的時程**。正式排程須待 Deployability 策略（§6 TBD）與資源 / 業務時程確認。

| 概略階段 | Features（依優先序） | 狀態 |
|---|---|---|
| **P0 最小可用** | Workflow Orchestration、Comparison、Safety Gate & Pre-verify | 優先序已定，排程 TBD |
| **P1 健壯化** | Config-time Validation、Escape Hatch、Audit & Reporting | TBD |
| **P2 運維便利** | Diagnosis View、Admin | TBD |
| **vN 後續** | correctness 取樣驗證等（見 §3.2 留後續門） | TBD |

> P0 = 能切 down → 比對 → gate 把關之最小可用閉環；P1 = 預防缺檔、人為脫困出口、可稽核；P2 = 可視化與開關。**真實 roadmap（含時程、依賴、里程碑）待補。**

---

## 8. Open Decisions

### 8.0 OD 狀態總表

| OD | 狀態 | Summary |
|---|---|---|
| OD-2 | 已關閉 | case 生命週期已定（ARCH D11）：終態 = 第一批 lookahead 比完 → 退場交棒既有 track-in |
| OD-6 | 已關閉 | 跨區改 domain API + pull，無 queue |
| OD-7 | 已關閉 | golden 即 Low A 之 low zone storage |
| OD-8 | 已關閉 | 無外部比對，track-in 與預驗同邏輯 |
| OD-9 | 已關閉 | 逐檔搬運，增益來自排程重疊 |
| OD-10 | 已關閉 | 本系統純驗證、不做修改；mismatch halt + 報 diff，修復系統外人工（無 local 寫權限） |
| OD-22 | 已關閉 | HA 由既有基建提供：MariaDB 跨兩 DC 多副本 + K8s 多 replica，RTO 30min 為極端故障上限 |
| OD-11 | 待對外協調 | constraint 不可用須 fail-open（**AC 硬前提**）— dispatcher / constraint owner |
| OD-13 | 待對外協調 | PM 期間 local/golden 是否凍結（G2 前提）— 製造流程 owner |
| OD-15 | 待對外協調 | constraint 失效設計（lease/TTL，**AC 前提**）— constraint owner |
| OD-16 | 待對外協調 | constraint 接哪個 Low A 部署 — constraint owner |
| OD-17 | 待對外協調 | lookahead 深度 N（已確認有 lookahead）— dispatcher owner |
| OD-19 | 待對外協調 | down 時 lookahead 是否可得（暖機 B 之前提）— dispatcher owner |
| OD-25 | 待對外協調 | 與 constraint system 做 metrics federation（NFR-10 #2）— constraint owner |
| OD-1 | 待內部拍板 | step 失敗行為（含 step2 fail-fast A / collect-all B） |
| OD-3 | 待內部拍板 | 逃生門能力範圍（abort / pause-resume / manual override） |
| OD-4 | 待內部拍板 | tech support 介面位置 |
| OD-5 | 待內部拍板 | 逃生門不繞過 track-in（原則確認） |
| OD-12 | 待內部拍板 | 背景取檔資源競爭 / throttle |
| OD-14 | 待內部拍板 | 背景預驗 job 歸屬（長駐 workflow vs 獨立排程） |
| OD-18 | 待內部拍板 | 追不上之降級（hold vs 插隊） |
| OD-20 | 待內部拍板 | FR-18.1 之 fallback 語意（待 PM confirm） |
| OD-21 | 待內部拍板 | constraint 註冊／查詢路徑（High A 直連 vs 經 Low A）；須完整 audit/log |
| OD-23 | 待內部拍板 | lookahead 取得路徑（High A 直連 dispatcher vs 經 Low A）；同 OD-21 類 |
| OD-24 | 待內部拍板 | 元件不可用之 gate 策略 fail-open vs fail-safe（採 fail-open，待團隊確認） |
| OD-26 | 待內部拍板 | constraint 救援之 retry-after 語意（與 ARCH §4 之 T_backstop 一致） |

> **統計**：已關閉 7、待對外協調 7、待內部拍板 12。對外協調 7 項中 **OD-11 / OD-15** 為 AC（系統 down 不得卡 lot）之硬前提，優先處理。詳細 recommendation 見 §9.1。

### 8.1 Details


| ID | Decision point | Recommendation |
|---|---|---|
| OD-1 | Step 失敗行為（兩子項）：(i) step **之間**：halt 等人 vs auto-remediate。(ii) step 2 **內部**遇 MISMATCH：**A fail-fast（暫定）** vs B collect-all（比完彙總完整 diff 再 halt） | (i) default halt，auto-remediate opt-in；(ii) 暫定 A，待確認。**注意**：A 之「fast」僅及停派未開始之 recipe——in-flight sibling thread 因 Low A 無即時中斷能力（ARCH §6.1）仍跑完，故 A 回報之 diff 清單邊界依 thread 時序、非確定且不可重現；B 往返較少（單輪較長）但 diff 恆完整。省時 vs diff 完整為 A/B 之實質取捨 |
| OD-2 | ~~Case 生命週期~~ **已定（ARCH D11）**：終態 = 第一批 lookahead 比完 → 本系統退場（de-register constraint + 停預驗 + case done），交棒回既有 track-in | **已定，見 ARCH D11** |
| OD-3 | 逃生門能力範圍：abort / pause-resume / manual state override | Abort 與 pause 必要；manual override 限 tech support 並留 audit |
| OD-4 | Tech support 介面位置：僅 high zone case 層 vs 可進 low zone；是否提供深度 support view | 進 low zone 須最高權限並留 audit；support view 建議提供 |
| OD-5 | 原則確認：逃生門可繞過軟性 gate（預驗 / constraint），不提供繞過 track-in 比對之能力（手動覆寫之後果為 alarm 而非 false PASS） | 採納為 design principle |
| OD-6 | ~~跨區 NATS：core vs JetStream~~ **已解**：跨區改為 High A 經 Low A domain service API（command + pull），不使用跨區 queue；可靠性由 API 重試 + 冪等鍵承擔 | 關閉 |
| OD-7 | ~~Low zone 取得 golden copy 之路徑~~ **已解**：golden 即 Low A 於 low zone 之 storage，config 與 runtime 讀同一來源 | 關閉 |
| OD-8 | ~~機台實機比對之範圍/演算法取得~~ **已解**：無外部比對；track-in 與預驗同為 Low A 同一邏輯，本不存在判準差異 | 關閉 |
| OD-9 | ~~比對機制~~ **已解**：Low A 自 golden storage 取 golden、自機台取 local，於 Low A 比對（逐檔搬運；機台端不執行計算） | 關閉。單檔成本與現行相同，增益全來自排程重疊 |
| OD-10 | ~~Mismatch 修復：自動拉 cloud 覆蓋 vs 人工確認~~ **已關閉**：本系統 scope 為純驗證、不做任何 local 修改。mismatch → halt + 報 diff 清單；修復由系統外人工處理（tech support / user，見 FR-19、Appendix B Failure Matrix），完成後 resume 或重 trigger。本系統對機台 local **無寫權限**（原 NFR-2 因此 naive 而刪） | 已定：不自動修，純驗 + 報 |
| OD-11 | Constraint system 不可用時 dispatcher 之既有行為（fail-open 照派 vs fail-closed 擋）。**我方主張：須 fail-open**（視為無 constraint）。 | **AC 硬前提**。須與 dispatcher/constraint owner 協調；若現況為 fail-closed，AC 在 constraint 故障情境不成立，須另議 |
| OD-12 | Step 4 背景自機台取檔與生產通訊之資源競爭（頻寬 / controller 負載）；throttle 策略 | 須量測；驗證不得拖慢生產 |
| OD-13 | PM 期間至復歸完成，機台 local recipe 與 cloud golden 是否凍結（不被第三方變動）；若否，TOCTOU 窗口為真實風險 | 須確認；G2（§2）之前提 |
| OD-14 | Step 4 背景預驗 job（high zone，case done 後仍須持續驅動分發）之歸屬：長駐 Conductor workflow vs high zone 獨立排程服務 | 待拍板；決定穩態誰驅動預驗 |
| OD-15 | 本系統註冊之 constraint，於本系統異常退出 / constraint 系統故障時之失效設計。**我方主張：視為「無 constraint」＝ 回到初始（未註冊）狀態，即不擋**，等同該機台從未整合本系統。實作待議：constraint 註冊帶 TTL/lease 並由 Low A 續約（Low A 死 → lease 過期 → 自動失效），或其他由 constraint owner 提供之機制 | **AC 之達成前提**；須對外協調 |
| OD-16 | Constraint system 詢問所接之 Low A 部署選擇。現況已有兩個既有獨立部署：full-auto 下貨用（edge/track-in 呼叫）、workflow 用（High A domain API 呼叫，供預驗）。**確定不接 full-auto 部署**。待決：接「workflow 部署」vs 為 constraint 另開獨立第三部署。比對 code 同源，三部署須版本一致（NFR-3 前提）。實體部署方式待 J 釐清 | 傾向獨立部署（constraint 為穩態高頻，避免 noisy neighbor）；待定 |
| OD-17 | Step 4 背景預驗依賴 dispatcher lookahead（查後續 N 個 lot）排序。**現況確認 dispatcher 具 lookahead 能力**；待定 N 之深度（影響超前量與 gate hold 頻率） | 已確認有 lookahead；N 待調優 |
| OD-18 | Step 4「追不上」之降級：某 lot 已要 track-in 但相依 recipe 未預驗完。預設 gate hold（lot 未驗完之正常等待，等背景補）vs 緊急插隊（將該 recipe 提至優先佇列最前） | 預設接受 hold；緊急插隊待評估 |
| OD-22 | ~~Availability：RPO / MariaDB HA 等級~~ **已解**：HA 由既有基建提供——MariaDB 主從（RPO 趨近 0）、High A K8s 多 replica；RTO 30 分鐘為極端故障保險上限 | 關閉 |
| OD-21 | Constraint 註冊／查詢之路徑：**(a) High A 直接對 constraint（C→CS）**——編排歸 High A，Low A 維持無知（不 orchestrate），但為 domain API 之外的另一條跨區路徑；**(b) 經 Low A（C→A→CS）**——跨區僅 domain API 一條，但 Low A 須理解註冊動作、違背「無大腦單-recipe 比對器」定位；**(c) 經 Low A 但其僅為啞傳遞（dumb passthrough，不 orchestrate）**。架構應然傾向 (a)（Low A 無知）；現況 High A 是否具直達 constraint 能力待確認。**無論何者，須有完整 audit/log（見 NFR-6）** | 架構傾向 (a)；現況待確認；跨區路徑數須同步修正「唯一通道」之敘述 |
| OD-20 | FR-18.1 之 fallback 確切語意：**(a)** 放棄本系統 case、機台留 down，切 up 交由原流程 / 人工；**(b)** 逃生門直接以 workflow 既有積木切 up（跳過 constraint 註冊，track-in 仍在）——等同 user 明知風險下「未註冊 constraint 即 up」；**(c)** 兩者都提供讓 user 選。**待 PM confirm** | 待 PM 拍板；(b)/(c) 涉及 user 主動承擔「未註冊 constraint 空窗」風險 |
| OD-19 | 背景預驗暖機時機：**A** Step 3 切 up 後才啟動 vs **B** 切 up 前（Step 2 末）即啟動。差別非「G1 較短」（recipe 該比的總耗時不變），而在**確定性**：A 可能切 up 後才發現拿不到 / 來不及拿 next-run list → gate 卡住；B 在切 up 前就先取得 list 並開始暖機，up 時 list 已在手，不會 up 後撲空。**B 較優**（消除此風險）。前提：機台 down 時 dispatcher 給得出該機台 lookahead；若 down 時 lookahead 為空，B 無料可暖，退回 A | 傾向 B（確定性，非速度）；**前提：down 時 lookahead 可得（待 dispatcher owner 確認）**，否則退回 A |

---



## 9. Decision Log

本 PRD 之決策理由依 STYLE R10 **折入各對應結構**，不另立獨立 Decision Log：範圍裁決理由見 §3.2 Out-of-Scope 裁決欄、已定事項見 §8 Open Decisions 之「已關閉」條目（附關閉理由）。此處不重複，僅標明載體選擇。

---

## Appendix A. Goal Metrics — KPI Summary

> 本附錄為 KPI 摘要；完整量化模型（毛/淨效益逐步推導、sacrifice-vs-gain 全表）見 Architecture。並發度為系統內部實作責任，不納入。

**符號：** N = recipe 總數（數百至 1500+）、k = priority list 大小、t = 單 recipe 平均比對時間。

**省時（vs baseline 全比才 up）：** critical-path 比對量由 **N·t** 砍至 **k·t**，毛效益上限 = **(N−k)·t**；其餘 (N−k) 個移至 up 後背景比對、由運轉時間吸收。

**一句 tradeoff：** baseline「全比強保證」= 漏網 / 結構性晚抓 / 應驗未驗三者皆 0；本系統以「**容許結構性晚抓 >0 並極小化**」換取 (N−k)·t，但**死守漏網 = 0、應驗未驗 = 0**（後二者繼承 baseline 零容忍，見 §2.4）。**k = 「down-to-up 短」與「gate 不擋派工」之取捨旋鈕**（k 越小毛效益越大、但背景追趕壓力越大、hold 風險越高）。

## Appendix B. Failure Matrix

### Class A: Correctness Failure

| Failure point | System behavior | User reaction |
|---|---|---|
| Step 2 priority list 有 MISMATCH / MISSING / EXTRA | Halt；機台維持 down；上報 diff 清單（⚠ 暫定 fail-fast：首個不一致即停，清單僅含已比部分；待 OD-1 確認是否改 collect-all 回報完整清單） | 檢視 diff → 修復 → resume 或重 trigger |
| Step 4 背景比對發現 mismatch | 該 recipe 標 FAIL；系統暫停派送相依 lot；發出 alert | 同上；機台維持 up，僅相依 lot 暫停 |
| Track-in tool alarm（預驗 PASS 卻 alarm） | 唯一成因為 TOCTOU 窗口（預驗後 local/golden 變動）；視為事故 | 進事故調查；依 audit trail 比對預驗時與 track-in 時之 golden 版本與 local 狀態；post-mortem 必做 |

### Class B: System Failure

| Symptom | Runtime impact | User reaction |
|---|---|---|
| 無法發起新 case / workflow 操作介面不可用 | 已在驗證中的機台不受影響（NFR-1） | 等待恢復；緊急需求通報 tech support |
| 進度畫面停止更新（顯示 stale） | 不代表比對已停止；驗證與把關照常 | 持續觀察；逾時未恢復通報 tech support |
| 機台派工暫停（lot 未被派送） | 系統退化為安全態（NFR-1(b)），不影響其他機台 | 通報 tech support（OD-3/OD-4） |
| Case 卡在某 step 不前進 | 機台停留於該 step 對應之安全狀態 | 檢視 step 節點錯誤資訊；依逃生門 abort/pause 或通報 tech support |

---

