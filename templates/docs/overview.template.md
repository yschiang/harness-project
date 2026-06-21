# Architecture Overview — <SYSTEM>

<!-- 過 EA review 才需要本檔(EA review 的對象)。常駐、跨期維護、隨期沉澱。
     不過 review 的專案只有 work-scope,不必有本檔。
     「為什麼這樣設計」見 arch-doc-design-notes.md,本檔不重述。 -->

| 欄位 | 值 |
|---|---|
| 編號 | <OVERVIEW-NNN 或系統名> |
| 版本 | v0.1 (Draft) |
| 狀態 | <起草 / 待 EA review / 已通過> |
| 對應 PRD | <prd.md> |
| 當期 work-scope | <work-scope.md> |

## Filling Rules（填寫守則,30 秒)

- **每節必有歸宿**,四選一:`✓ 已填` / `N/A — 因為X` / `→ grow-on-trigger: owner=X, trigger=Y` / 假設 `A-n`。**不留白**——漏一節比薄一節危險。
- **成熟度三態**:既有每塊在 System Map 標 `✓ solid` 或 `A-n 黑箱`;某期碰它 → 該期 work-scope 記 `DA-n` → 確認後升回本檔 `✓`。**只升不退。**
- **operation-readiness 必須就地決定**:HA / Observability 等填 `[ 本檔一節 | 長成 operations.md ],因為X`,不可延後「要不要獨立」這個決定本身。
- **MUST 9 節**(下)N/A 都要論證;**SHOULD** 不適用明寫 `N/A — 因為X`。導航靠 `D-n` / `C-n` / `A-n` ID,不靠節序。

---

## 1. System Context & Boundary
<!-- 我方擁有 vs 外部、跨界介面。AI「能不能改」第一道牆。圖或表皆可 -->



## 2. System Map　← EA review checklist
<!-- 全局切塊;每塊標成熟度。EA reviewer 對著這張看「整體有沒有漏、哪裡還沒摸清」 -->

| Block | 我方 / 外部 | 成熟度 | 一句話 / 指向節 |
|---|---|---|---|
|  |  | <✓ solid / A-n 黑箱> |  |

## 3. Architectural Decisions
<!-- 限架構級(難逆 + 有取捨)。ID 永久不變,被 work-scope / invariant 引用 -->

| ID | Decision | Rationale | Satisfies |
|---|---|---|---|
| `D-1` |  |  |  |

## 4. Component Breakdown
<!-- 我方建 / 碰的塊,展開成元件 -->

| Component | 職責 | storage / tech |
|---|---|---|
|  |  |  |

## 5. Core Runtime Flow
<!-- 一次 request / job 怎麼跑。圖或步序 -->



## 6. Data & Interface Contracts
<!-- 每事實單一權威;誰寫誰讀;schema / 位置。doc #4 標「最高」,值得寫實 -->

| Contract | 權威歸屬 | 誰寫 / 誰讀 | schema / 位置 |
|---|---|---|---|
|  |  |  |  |

## 7. Failure Handling & Degradation
<!-- 每個外部依賴失效時怎麼辦。doc #4 標「最高」 -->

| 場景 | 行為 |
|---|---|
| timeout |  |
| 重複請求 (idempotency) |  |
| 部分完成 (partial) |  |
| 依賴不可用 (fail-open / fail-safe) |  |

## 8. External Assumptions
<!-- 全局未碰的黑箱前提(A-n)。與 work-scope 的 DA-n 不同:這裡是系統長期前提,非本次依賴 -->

| ID | Assumption | 驗證者 | 不成立崩什麼 | Fallback | Status |
|---|---|---|---|---|---|
| `A-1` |  |  |  |  | 待證實 |

## 9. Invariants
<!-- 恆真 claim + 在哪驗證。ID 被失敗分析 / review 引用 -->

| ID | Invariant | 在哪驗證 |
|---|---|---|
| `C-1` |  |  |

---
<!-- ===== 以下 SHOULD:不適用一律明寫「N/A — 因為X」,不可消失 ===== -->

## State Model
<!-- 含合法「部分完成」態。無狀態系統 → N/A;有狀態則 de facto MUST -->



## HA / Recovery & RTO/RPO
<!-- operation-readiness:決定 [ 本節 | → operations.md ]。RTO/RPO 上線前才填得實 -->



## Observability（落地)
<!-- alert 門檻 / metric / trace 實作。operation-readiness:決定 [ 本節 | → operations.md ] -->



## Escape Hatch
<!-- 人為脫困路徑與其 audit。無 → N/A -->



## End-to-End Trace
<!-- 逐拍走查。複雜跨區系統才值得;否則 N/A -->



## Deep Modules
<!-- 複雜邏輯藏在小而穩介面後(如 wrapper SDD)。無 → N/A -->



## Security / Access
<!-- 內部沿用既有權限多為 N/A,仍須明寫 -->



---
<!-- 止步線:本檔到 design baseline 為止。Implementation Brief / task breakdown 交 Superpowers(spec → plan → TDD),不在此。 -->
