# Architecture Doc — Template (ARCH)

> 本檔為 ARCH 文件族之模板。兩份架構文件,按**專案重量分檔**:
> - **`work-scope.md`** — **必備地板**:每個專案都有,寫當次工程範圍、驅動 breakdown。**小專案這是唯一的架構文件。**
> - **`overview.md`** — **過 EA review 才加蓋的二樓**:系統全局 baseline,EA review 的對象。**不過 EA review 的專案不需要。**
>
> 產品層 `prd.md`(why / 目標 / roadmap)與條件下的 `operations.md` 為既有 / 另議文件,此處只引用。**§0 先讀**(共用);§1 overview、§2 work-scope。本輪只立紀律,尚未長肉。
>
> **兩條軸別攪在一起**:① **要不要 overview** = 看**過不過 EA review**(專案重量 / 壽命),不是新舊;② **改既有 vs 新專案**(你多數是前者)= 只決定 **work-scope 的內容**(前者寫「相對既有的增量」、後者寫「這期要建什麼」),**不**決定要不要 overview。

---

## §0 Filling Discipline（填寫前必讀）

本模板的保證**不是「每節寫滿」,而是「每節都有明確歸宿」**。架構的洞從不來自薄,來自**靜默地薄**——某節沒人想過,就這麼不見了。故唯一被禁止的狀態是**留白**。

(此為 PRD 归宿標籤紀律在 ARCH 層的對應物:PRD 確保「沒有無歸宿的 item」,ARCH 確保「沒有無歸宿的節」。)

### 四種合法歸宿（每節擇一,缺一即漏）

| 歸宿 | 標記 | 意思 |
|---|---|---|
| 現在答了 | `✓` | 本節已給出設計 |
| 不適用 | `N/A — 因為X` | 評估過、不適用,**必附理由**(只寫 N/A 不算) |
| 延後 | `→ grow-on-trigger: owner=X, trigger=Y` | 現在填不實,帶 owner 與長出條件 |
| 待驗假設 | `A-n` / `DA-n` | 押在未證實前提上,登記為假設:overview 全局未碰的黑箱 → `A-n`;work-scope 本次依賴 → `DA-n`(見下 Document Family + Baseline Maturity) |

> ⚠ 沒有第五種。一節若既非 `✓`、也無 N/A 理由、也無 owner/trigger、也非 `A-n`,它就是**漏**,不是「之後再說」。Review ARCH 的第一件事,就是掃有沒有未 disposition 的節。

### Document Family（三份分工,互不重疊;每句重複即 drift,R12）

| 文件 | 層 | 何時有 | 讀者 | 答什麼 |
|---|---|---|---|---|
| `prd.md` | 產品 | 依 kit 既有流程 | 對齊 / 啟動 | why / 目標 / roadmap(**kit 既有,此處只引用**) |
| `overview.md` | 架構·全局 | **過 EA review 才起** | EA review | 系統是什麼 + 哪裡還沒摸清 |
| `work-scope.md` | 架構·當次 | **每專案必備** | 開發 / breakdown | 這次碰/建什麼 + 押什麼假設 |

界線:PRD 答「為什麼做、做到哪」(產品方向),work-scope 答「這次架構上碰什麼、押什麼」(工程範圍)。目標 / roadmap 一律 `→ 指向 prd.md`,不複製。

**Lean tier(無 overview)**:小專案只有 work-scope,無 overview 可指,故它**自含最小系統脈絡**(夠這次開發即可)。`DA-n` 仍照記(你仍依賴既有行為),但「升級欄」**休眠**——無 overview 可升。

**Overview tier(進料口 / 儲料槽,過 EA review 後生效)**:work-scope 是 overview 的**寫入口**,overview 是**沉澱地**。這次摸清的既有 → work-scope `DA-n` →(確認)→ 升成 overview 一節 `✓`。每跑一期,把當次摸清的沉澱進 overview,黑箱少一塊。**沒有 work-scope,overview 成熟度永遠凍結**(故有了 overview 仍需 work-scope,非冗餘)。跨過 EA review 閘門那刻 = 把當時 work-scope 的系統理解沉澱成 overview 初版,棘輪自此開始轉。

**詳略落在文件之間,不落在文件之內**:力氣集中在 work-scope(當次、會歸檔),overview 只承接沉澱上來的 solid——其「側重」是歷次累積的結果,**非每期手動調重心**(手動調 = work-scope 改名,生命週期會打架)。

### Baseline Maturity（既有的三態棘輪 — overview tier）

> 本節僅適用過 EA review、有 overview 的專案;lean 單檔專案不背棘輪(見 Document Family)。

改既有的現實:既有系統八成沒有現成 baseline,而 EA review 要全局——但補一份 solid 的全局是無底洞、八成項目耗不起。解法:**overview 全局每塊都列出(覆蓋,不漏一塊),但深度按成熟度不均**(同 §覆蓋 vs 健全,套到 baseline 完整度上)。每塊處於三態之一,**不留白**:

```
overview: A-n（已知黑箱,這期沒碰）
   │ 某期專案碰到它
   ▼
work-scope: DA-n（這次依賴其行為;帶 驗證者 / 崩什麼 / fallback / 升級觸發）
   │ 確認
   ▼
overview: ✓ solid（沉澱進全局;work-scope 此處改 → 指向 §X）
```

| 態 | 標記 | 在哪 | 意思 |
|---|---|---|---|
| 黑箱 | `A-n` | overview System Map | 知道這塊在、未細梳、這期沒碰 |
| 本次依賴 | `DA-n` | work-scope | 這期押在其行為上,待證實 |
| 已沉澱 | `✓` | overview 對應節 | 細梳完成、solid baseline |

**只升不退**(同構於 LOADER-MON 的 Class-P→Class-O、PM-FILECHK 的假設「待證實→落地」)。「補 solid baseline」因此不是項目開頭的 all-or-nothing,是沿假設逐塊、按價值、隨期沉澱的增量——**overview 在長,但從不阻塞當期交付**。考古起手 = 把全局切塊、各塊標 `✓ / A-n`(即 §1 System Map),不是逆向補完整 baseline。

### MUST vs SHOULD — 判準是「N/A 的先驗機率」,不是「重不重要」

| 級別 | 判準 |
|---|---|
| **MUST** | 誠實答案幾乎不可能是 N/A(任何真實系統都有)→ 靜默 = bug,**連說 N/A 都要論證** |
| **SHOULD** | N/A 常是合法答案(如 greenfield 無 migration)→ 仍須**明寫那句 N/A**,不可消失 |

「重要」與「該不該 MUST」是兩件事:operation-readiness 極重要,但其內容(HA/RTO)上線前才填得實,故走 SHOULD + grow-on-trigger,不靠塞進 MUST 來保證。

### 深度浮動：骨架固定、字數不固定

同一副骨架,可填成 86 行的薄稿,也可填成二十頁。**通用性在骨架,不在篇幅。** 一句「HA: N/A — 單批次 job,失敗即整批重跑,無可用性要求」是**被保證過的架構決定**;一個消失的 HA 節才是風險——兩者字數幾乎一樣,差別只在「有沒有被 disposition」。

### 覆蓋 vs 健全 — 本模板只買「覆蓋」

- **覆蓋(沒漏)** = 骨架 + 強制歸宿。**本模板負責這個。**
- **健全(答得對)** = grill(mattpocock `grill-with-docs` / pressure-test,feature 層那台機器)。**不靠本模板的厚度買。**

厚文件想用體積一次買下兩者,結果兩個都沒買到(變 TBD 海,或只剩 happy path,正是 doc #4 警告的)。輕骨架 + 強制歸宿 + grill,反而兩個都有。

### Operation-readiness 強制句（防「之後再說」）

ARCH 階段**必須就地 disposition**,不可把「要不要獨立 operations.md」這個決定本身延後:

```
operation-readiness: [ overview 內一節 | 長成 docs/architecture/operations.md ],因為X
```

那個 trigger 本身就是保證,不是把保證延後。(切點:overview = 動工前填得出的 design 契約;operations.md = 上線前才填得實的 readiness。)

---

## §1 overview.md — Skeleton（過 EA review 才起;全局 baseline,本輪未抽肉）

> **僅當專案過 EA review 才需要本檔**(見 §0 Document Family);不過 review 的專案只有 work-scope。overview = 系統「是什麼」的常駐真相,寫一次、長期維護、跨期沉澱(改既有時即既有系統那部分穩定架構)。各節內容規格尚未下放——遵「先不長各模板的肉」。下列僅立**節序與級別**,每節套 §0 四種歸宿。

### MUST（N/A 先驗 ≈ 0）

1. **System Context & Boundary** — 我方擁有 vs 外部、跨界介面(AI「能不能改」第一道牆)
2. **System Map** — 全局切塊清單,每塊標 `✓ solid / A-n 黑箱`;**EA review 的 checklist**(覆蓋全局、成熟度不均,見 §0 Baseline Maturity)
3. **Component Breakdown** — (我方建/碰的塊)元件 + 職責 + storage/tech
4. **Architectural Decisions** — decision + rationale + satisfies(限架構級;ID = `D-n`)
5. **External Assumptions** — `A-n`:全局未碰的黑箱前提(驗證者 / 崩什麼 / fallback);本次依賴的 `DA-n` 在 §2
6. **Core Runtime Flow** — 一次 request / job 怎麼跑
7. **Data & Interface Contracts** — 權威歸屬 / 誰寫誰讀 / schema(doc #4 標「最高」)
8. **Failure Handling & Degradation** — timeout / retry / idempotency / partial / fail-open(doc #4 標「最高」;design 契約)
9. **Invariants** — 恆真 claim + 在哪驗證(ID = `C-n`)

### SHOULD（N/A 常合法；不適用明寫 N/A）

- **State Model** — 含合法「部分完成」態。⚠ 無狀態系統可 N/A;**有狀態則 de facto MUST**
- **HA / Recovery & RTO/RPO** — grow-on-trigger 候選(→ operations.md)
- **Observability(落地)** — alert 門檻 / metric / trace 的實作,grow-on-trigger 候選
- **Escape Hatch** — 人為脫困路徑與其 audit
- **End-to-End Trace** — 逐拍走查(複雜跨區系統才值得)
- **Deep Modules** — 複雜邏輯藏在小而穩介面後(如 wrapper SDD)
- **Security / Access** — 內部沿用既有權限者多為 N/A,仍須明寫

---

## §2 work-scope.md — Skeleton（每專案必備地板;改完歸檔;MUST）

> **每個專案都有本檔**(小專案是唯一的架構文件)。寫這一期架構上「碰什麼 / 建什麼 + 押什麼假設」——當次、驅動 breakdown。目標 / roadmap `→ 指向 prd.md`,不複製(R12)。**有 overview 時**,系統本身 `→ 指向 overview`、`DA-n` 走棘輪沉澱;**lean 無 overview 時**,自含最小系統脈絡、`DA-n` 升級欄休眠。**改既有**填「相對既有的增量」;**新專案**填「這期要建什麼」(範圍 / 技術選擇 / 階段 / 風險假設,不退化成空)。

| 節 | 裝什麼 | 收斂出處 |
|---|---|---|
| Scope of Work | in / out——這次碰什麼 / 建什麼,明確**不**碰什麼 | PM §6.2 既有/新建切分 |
| New vs Existing Boundary | 我方新建 vs 依賴既有,線劃哪 | PM §1.3 雙部署邊界 |
| Impacted / New Components | 受影響的既有組件 + 本期新建,預期改動、files/dirs | PM §1.3 + §6.2 |
| Contract Impact | interface / data 契約變動、相容風險 | PM §1.3 + §7 |
| **Dependency Assumptions** | 押在既有行為的 `DA-n`(見下,自帶升級觸發) | PM §1.5 A-假設表 |
| Failure Delta | 本期改動在既有依賴失效時怎麼降級 | PM §4 fail-open / check-in 地板 |

> (目標 / 為什麼 / roadmap **不在此** → `prd.md`。窄分工:work-scope 只裝工程層當次內容。)

### Dependency Assumptions（節範本 — 本輪唯一抽肉示範）

承 §0 三態棘輪:此表是 `DA-n`(本次依賴)的家。較 PM-FILECHK 原 A-表**多一欄「升級觸發」**——把棘輪寫死進結構,讓每條假設自帶「何時 → 升成 overview `✓`」。

| ID | Assumption（押既有什麼行為） | 驗證者 | 不成立崩什麼 | Fallback | 升級觸發（何時 → overview `✓`） | Status |
|---|---|---|---|---|---|---|
| `DA-1` | 既有 constraint:未註冊即放行 + 故障 fail-open | constraint owner | gate 模型垮 / 故障期反擋貨 | 改用別的 gate 機制 / 自建 gate | owner 確認 → overview「既有 constraint 行為」節 `✓`,本行改 `→ 指向 §X` | 待證實 |
| `DA-2` | 既有 constraint 支持 lease/TTL 自動失效 | constraint owner | 異常路徑 constraint 清不掉、永久掛 | 自建 watchdog 主動 de-register | 確認 → overview 記其失效語意 `✓`,本行改指向 | 待確認 |

> 讀法:Status 走完(待證實 → 確認)即觸發升級——`DA-n` 退場、內容升進 overview `✓`,work-scope 此處只剩一條指向。**work-scope 的假設表隨期變短,overview 變長。**

---

> **止步線:** 本模板到 design baseline 為止。Implementation Brief 與 task breakdown **不在此** —— 交 Superpowers(spec → plan → TDD)。硬塞進 ARCH = 重造 feature 層已有的輪子。
