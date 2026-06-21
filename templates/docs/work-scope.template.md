# Work Scope — <SYSTEM> / <這期名稱>

<!-- 本檔每專案必備(小專案是唯一的架構文件)。當次、改完歸檔。
     一句話:把這期要做的 feature,投影到 code 的 module 上,切成可獨立 spec 的單元。
     「為什麼這樣設計」見 arch-doc-design-notes.md,本檔不重述。 -->

| 欄位 | 值 |
|---|---|
| 編號 | <WORKSCOPE-NNN> |
| 版本 | v0.1 (Draft) |
| 狀態 | <起草 / 待 review / 已對齊> |
| 對應 PRD | <prd.md;這期承接哪些 feature> |
| 對應 overview | <overview.md §X;lean 專案填「N/A — 未過 EA review」> |

## Filling Rules（30 秒）

- **每格有歸宿,不留白**:`✓` / `N/A — 因為X` / `→ grow-on-trigger: owner,trigger` / 假設 `DA-n`。
- **不複製**:系統本身 `→ overview §X`(lean 無 overview 則就地寫最小脈絡);目標 / why / roadmap `→ prd.md`。
- **單元 = (feature ∩ module)**:垂直刀來自 PRD 的 feature,水平刀來自 code 的接縫;一列 = 一個進 Superpowers 的入口。

**Scope out（一行擋 creep）:** <這期明確不碰什麼。例:dead-letter UI 留下期>

---

## Work Units　← breakdown 的入口表

<!-- 每列 = 一個可獨立 spec、可並行的單元。breakdown 由上到下讀,每列丟一個 feature 進 Superpowers。
     「來自」兩種都收:FR-n = PRD 驅動;C-n / 相容 / DA-n = 現實驅動(設計賺飯錢,非 creep)。
     「守什麼」= 這單元不可破的 invariant / 已決前提(有 overview 則指 §X,lean 則就地寫)。
     「狀態」:ready / verify-first(押了待證 DA-n)/ blocked(⊙owner 未決)。 -->

| W# | 單元（碰/建什麼） | 既有/新建 | 碰什麼（元件·檔·介面） | 守什麼（不可破） | 押什麼（DA-n） | 來自 | 狀態 |
|---|---|---|---|---|---|---|---|
| W-1 | <如:重試核心> | <新建> | <RetryScheduler / job_status> | <同項目不雙重處理> | <DA-1> | <FR-12> | <verify-first> |
| W-2 | <如:重試計數接線> | <改> | <BatchProcessor> | <—> | <—> | <FR-12> | <ready> |
| W-3 | <如:schema 變更> | <改> | <job_status +retry_count> | <相容:新欄 default> | <—> | <相容> | <ready> |

> **出口閘:** PRD 每條 `→Architecture` 都在某列「來自」出現過 = 無懸空 = breakdown ready。
> (反向不要求:現實驅動的列可以沒有 FR。)

---

## Dependency Assumptions（DA-n）

<!-- 只列「押在既有行為、且需要被驗」的那幾條(有生命週期才配 ID)。其餘假設不立表。
     升級觸發欄:overview tier 才填(確認後 → overview ✓);lean 專案此欄休眠。 -->

| ID | Assumption（押既有什麼行為） | 驗證者 | 不成立崩什麼 | Fallback | 升級觸發 | Status |
|---|---|---|---|---|---|---|
| `DA-1` |  |  |  |  | <lean 休眠 / overview ✓> | 待證實 |

---

## Failure Delta

<!-- 這期改動在既有依賴失效時怎麼降級。沒改既有降級行為 → 一行 N/A — 因為X,不留空節。 -->

<N/A — 因為這期不改既有降級行為 / 或:逐條寫 timeout·retry·partial·fail-open 的本期變化>

---

<!-- 止步線:本檔到工程範圍為止。task breakdown 交 Superpowers(spec → plan → TDD),不在此。 -->
