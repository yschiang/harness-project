# <Project> Architecture

| 欄位 | 值 |
|---|---|
| 編號 | `<PROJECT>-ARCH-001` |
| 版本 | v0.1 (Draft) |
| 狀態 | <Draft / 待 review / Approved> |
| 範疇 | <一句話界定這份 ARCH 管哪套 codebase / 子系統> |
| 上游 PRD | `<PROJECT>-PRD-001`（what / why、scope、未決歸宿之源） |
| 詞彙 | 見 root `CONTEXT.md`（glossary 單一真相;本文件只用詞、不定義） |

> **定位:** 本文件定 project-level 的 **how** —— 跨整個 codebase 的結構、邊界、契約、不變式、關鍵決策(**shape**)。它接住 PRD 所有標 `→Architecture` 的歸宿。**單一 feature 的 step-by-step how(procedure)不寫這**,交 feature spec(Superpowers brainstorm→spec)。判別:寫到「第 1 步…第 2 步…」的逐步流程 / 逐拍 trace = procedure → 下沉 feature spec(跨 container 的關鍵路徑可留為 conditional helper)。

> **約定:** 章節名英文、內容中文;沿用 `STYLE-001`(衝突時以 STYLE-001 為準)。詞彙不在此定義,見 `CONTEXT.md`。

> **節標記:** 未標者 = **必填**(project-level shape 骨幹);標 **｜條件性** 者得視專案省略(條件性另注觸發時機)。**別放空殼** —— 條件性節不適用就整節刪,不留 `<...>` 佔位(結構反映現在有什麼,見 ADR-0001)。

> **出口條件(何時 ARCH ready、可往下 Breakdown):** 掃 **Appendix A** —— PRD 每條 `→Architecture` 是否都接住(✓接住 / ⊙降為外部前提 / ↑回退 PRD),**無一懸空** = ready。同 PRD G1:不要求問題都解決,要求問題都有去向。

---

## System & Components

> project 的骨架:有哪些元件、各自職責、怎麼連。**形式 = C4 Context(L0)+ Container(L1)**:Context 框「我方 vs 外部」(= integration points);Container 拆內部元件 + 職責 + 跨元件 / 跨區介面。
> ⚠ **圖是本節的承重產出,非裝飾** —— 不可只給職責表不給圖(沒有圖這節讀不動)。notation 可換(C4 / flowchart / ASCII 擇一),但**要有一張結構圖**。更深的 C4 層(component 內部 / code)不放這 —— 屬 procedure,交 feature spec(見定位)。

**Context (L0):** <本系統(我方元件)與外部角色 / 系統的關係;標明跨區 / 跨信任邊界的方向>

```mermaid
flowchart LR
  %% 我方元件 vs 外部;標明邊界與方向(誰呼叫誰、單向?)
```

**Container (L1):** <zone / 部署內部元件 + 跨元件介面;標明哪些是我方新建、哪些是既有>

```mermaid
flowchart TB
  %% 內部元件 + 跨界介面(I#);資料 store 用 [( )]
```

**元件職責**（圖的伴讀,逐元件一句職責）

| Component | Storage / Tech | Responsibility |
|---|---|---|
| <元件> | <存儲 / 技術,無則 —> | <一句:它負責什麼> |

---

## Interfaces & Boundaries

> 元件間介面的**單一定義出處**(正文 / 圖 / trace 的 I# 都引用此表)。標明**方向、同步性、誰擁有**(我方自主 vs 既有 / 消費)。`⚠待外部` 的同步性就地標,別假裝已定。

**Interface Catalog**

| I# | 介面 | 端點 / 方向 | sync/async | 狀態 |
|---|---|---|---|---|
| I1 | <介面> | <A → B>（方向） | <sync / async / pull> | <自主 / 既有 / ⚠待 X owner> |

> **互斥邊界(若有):** 哪些路徑**絕不可混**(常是某條 invariant 的落地,如「控制走 X、資料走 Y,永不交叉」)。無則刪本段。

> **跨界失敗行為:** <某條跨界鏈斷了會怎樣?降級語意?哪些把關不受影響?>

---

## Invariants

> 「絕不可破」的標準屬性 —— **AI agent 不得重構掉、會 block PR 的那些**。**few-and-load-bearing**:若列到 15 條,多半是錯放的 decision 或 domain-reality。
> **欄義:** **不變式** = 標準屬性;**守在哪** = 靠什麼守住(topology 寫死 / test / review-gate / CODEOWNERS;早期可填「TBD / 靠 review」,但**不可空** —— 這欄會抓出「never break *if X*」的隱性依賴)。
> **membership 測試(不設欄,authoring 時套用):** 每條問「破了炸多廣?」—— 答不出嚴重破壞半徑 → **不是 invariant,降為 Design Decision**。**承重者(系統絕對約束 / 安全事故級)statement 用粗體。**

| 不變式 | 守在哪 |
|---|---|
| **<最嚴重那條,粗體>** | <topology / test / gate;若依賴某外部前提,明寫「依賴 A-n」> |
| <不變式> | <守在哪> |

---

## Tech Stack & Rationale ｜條件性

> **已選定技術棧才填。** early ARCH 未定棧 → 整節刪(別填 TBD 佔位;選棧屬 ADR-worthy 決策,同 ADR-0001「不替未決拍板」之邏輯)。每條給**理由 + lock-in 程度**(為何這個、換掉要多痛)。

| 層 / 用途 | 選型 | Rationale（為何 + lock-in） |
|---|---|---|
| <如 write store> | <如 Postgres> | <為何;換掉成本> |

---

## Design Decisions ｜條件性

> inline ledger:塑形當前架構的標準決策,**一行 rationale**。過 **ADR 三條件**(難逆轉 + 無脈絡會困惑 + 真有取捨)者另開 ADR(`docs/architecture/adr/NNNN`),本表只留 **`→ADR` 指針、不複製深度脈絡**。一條 Decision 可能 crystallize 成一條 Invariant(見上)。

| Decision | Rationale | →ADR |
|---|---|---|
| **<決策>** | <為何;擋掉什麼 trade-off> | <→ADR-NNNN / —> |

---

## Core Mechanisms / State Machine ｜條件性

> **只放跨 ≥2 feature 共用的機制**(如全系統共用的生命週期狀態機、共用核心演算法的*思路*)。**單 feature 內部的機制 = procedure → feature spec**(見定位)。沒有跨 feature 共用機制 → 刪本節。
> 注意深度:只到「狀態與合法轉移」的 shape(狀態表 / 狀態圖),**不展開每一步怎麼做**。

| 狀態 | 含義 | 進入條件 |
|---|---|---|
| <STATE> | <…> | <…> |

---

## Data Flow ｜條件性

> **預設折入 Container 圖的箭頭,別重畫。** **僅當** async / 排序 / 事件時序在 Container 圖看不清時,才獨立畫一張 data-flow 圖。同步、單向、一眼可懂 → 刪本節。

---

## Data Model ｜條件性

> **擁有權威狀態才填**(無狀態 / 純代理 → 刪)。重點 = **資料權威分工**(哪個 store 是哪個事實的**唯一**權威,避免雙寫)+ schema-as-contract;**非** ER 欄位細節(那屬實作)。

| 事實 | 權威 store | 備註（為何在這、誰可寫） |
|---|---|---|
| <某事實> | <store> | <…> |

---

## Failure Modes ｜條件性

> 系統層失敗行為(元件掛了怎樣、blast radius、降級)。**矩陣是 shape(留這)**;逐步失敗 trace 是 procedure(下沉 feature spec)。對映 PRD §6 NFR 的 Failure Handling。

| Component failure | Behavior（降級 / blast radius / 誰不受影響） |
|---|---|
| <元件掛> | <…> |

---

## Open Questions / 未決 ｜條件性

> 一切未決同一紀律:**掛歸宿**。出口 = 無空歸宿(同 PRD G1)。歸宿兩類 —— **⊙owner:X** = 外部前提(賭它,owner 證 / 退路);**→** = 我方未定之設計選擇(誰 / 何時決)。
> **觸發才長(預設不長):** 某外部前提**承重-未驗**(賭它且未驗、若假則某 invariant 破)→ 補 `破壞半徑 / 退路` 欄;owner 多到要索引 → 聚一張 by-owner 表。**那是觸發後的重,非模板預設。**

| ID | 待決 | 歸宿 |
|---|---|---|
| A1 | <外部前提> | ⊙owner:<X> |
| OD-1 | <我方未定之設計選擇> | <→下一輪 / →feature spec / ✓會在 ADR-NNNN 拍> |

---

## Appendix A — PRD →Architecture 覆蓋

> **ARCH 入口閘(必填):** PRD 每條標 `→Architecture` 的 OD / 假設 / NFR-TBD,都須在此列出並指向本文件何處接住。**出口條件:無一懸空。**
> 本表**只索引、不複製** —— 細節以正文 / PRD 為唯一真相。接法三態:**✓接住** / **⊙降為外部前提**(掛 owner,落 Open Questions)/ **↑回退 PRD**(發現屬 what 不屬 how)。
> 可雙向讀:OD-first(覆蓋稽核)或按「落在」欄反查(某節被哪些 OD 釘住)。**降級列(⊙)是本表真價值** —— OD→前提 的重分類只在此一處集中可見。

| PRD 來源 | 內容（摘要） | 接法 | 落在 |
|---|---|---|---|
| OD-n | <PRD 丟來的 how 問題> | ✓接住 / ⊙降為 A-n / ↑回退 | <節名> |
