# PM-FILECHK

機台復歸文件一致性驗證系統 —— 機台年度 PM 後、復歸前,預先驗證其 local Recipe 與 cloud golden 一致以加速復歸;系統異常時 fail-open,退回既有 Track-in 安全地板。

> glossary 單一真相(domain-modeling `CONTEXT-FORMAT`),PRD / ARCH / code 共用。只放**領域詞彙**(這套系統特有、會被混淆的詞);設計決策、實作細節、FR 編號**不放這**(那些在 PRD / ARCH)。定義是「它**是**什麼」,非「它**做**什麼」。

## Actors

**Admin**:
逐機台啟用 / 停用本功能的管理者。

**User**:
使用本系統的 Process / IT engineer —— 建 case、設 config、trigger、監看、處理失敗。
_Avoid_: operator(太泛)

**Tech support**:
系統異常時介入修復的 1st-line / 2nd-line Tech Support。

## Our System

**High A**:
High zone 側的本系統(1 high serve 多 low)。內分兩層:**Workflow**(編排 / case 管理)與 **High A domain API**(跨區 client);Workflow 不直接跨區,一律經 domain API。

**Low A**:
Low zone 的驗證與機台 domain service。具**雙重身分** —— 既有 Track-in 即時比對(安全地板,本就存在),與本系統新建的預驗 + 編排;系統「異常不擋貨」的豁免僅及後者。
_Avoid_: validator、comparator(都漏掉雙重身分)

## External

**Constraint system**:
既有的下貨控制點;dispatcher 派工前向其詢問。本系統為其新使用者(逐機台註冊 / de-register)。
_Avoid_: 與系統內的 per-Lot **gate** 混用(gate = 我方推導的放行判斷;constraint = 外部既有積木)

**Dispatcher**:
既有派工系統,決定哪個 Lot 下一個(排程 / release);不直接與機台溝通。本系統業務優先序的來源。

**Edge server**:
Low A 與機台之間的唯一中介 —— 取 local Recipe、切機台 state、Track-in 比對皆經它。

**機台**:
受年度 PM、需復歸的生產設備;Lot 經 Track-in 通過後方進入運轉。

## Recipe & Storage

**Recipe**:
機台運行所需文件;local(機台上)須與 golden 一致。

**Golden**:
Recipe 的正本(比對基準),Low A 持於 low zone 的 cloud storage。
_Avoid_: cloud storage、master copy(同指一物,統一叫 golden)

**Golden version**:
golden 的版本;比對結果綁定此版本,版本變動則原結果失效。

**Priority list config object**:
user 於 config-time 建的可重用設定物(依機台建立),含優先比對的 Recipe 清單。

## Work & Lifecycle

**Lot**:
dispatcher 派送的工作單位;每個 Lot 對應一組相依 Recipe。

**Case**:
一次復歸驗證的**執行實例**,trigger 時依 4-step workflow + priority list config 建立。config 可重用、case 為單次執行。

**Track-in**:
Lot 進入機台的既有關卡 —— edge server 呼叫 Low A 即時比對 local vs golden,不一致即 tool alarm。既有業務前提,不在「異常不擋貨」豁免內。

**Tool alarm**:
Track-in 發現 local 與 golden 不一致時觸發的機台告警;本系統目標為零。

**逃生門 (Escape Hatch)**:
遇異常後的處置出口統稱(abort / stuck-at-up fallback / resume / pause-override);任一皆不得繞過 Track-in 比對。

## RMS Family

**RMS**:
機台復歸所屬的既有系統族;production 並存三套(Old / Scanner / New)。

**New**:
本系統(FILECHK)所服務的 RMS —— 三套中唯一疊上預驗加速層者。本專案的「機台」「復歸」均指 New 上的機台。

**Old**:
既有 RMS 之一,沿用既有 Track-in、不接本系統;規劃逐步 retire。

**Scanner**:
既有 RMS 之一,沿用既有 Track-in、不接本系統;規劃合一至 New(合一後其機台即成 New)。
