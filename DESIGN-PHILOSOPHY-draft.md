# Harness Engineering — Design Philosophy（Draft）

| 欄位 | 值 |
|---|---|
| 編號 | `DESIGN-PHILOSOPHY-001`（draft） |
| 版本 | v0.2（加入「自建 vs 接現成」邊界，待下個 session 展開） |
| 定位 | 本文件是「AI 協作開發大 feature / 從零搭 codebase」這套方法論的**進入點草稿**——把核心命題、四支柱、與既有 PRD 模板的同構先框住，供下個 session 分叉成完整設計。 |
| 來源 | 承接 PRD 模板 / STYLE-001 工作（同一內核的放大版，見 §3 同構表） |

> **何時用這套:** 大 feature / 從零搭系統（需跨文件分叉、多未決、多外部依賴）。**小 feature 不用**——brainstorming 即可，不啟動全套。（與 PRD 模板同一啟動判準。）

---

## §0 Core Claim（核心主張）

> **把「資深 architect 的判斷」固化成 harness / scaffold / planner / evaluator，讓「AI agent + junior」也能產出 architect 級的結構與品質。**

「成功」重新定義為:不是「AI 寫出能跑的 code」，而是「**在 senior 不必逐行盯的前提下，junior + AI 在 harness 約束內產出可信任、不漂移、結構正確的大 feature 框架**」。

---

## §1 Context — 團隊配置（這決定了 harness 的設計目標）

| 角色 | 數量 | 在 harness 裡的位置 |
|---|---|---|
| Senior（Architect） | 1 | **寫 harness 的人**——把自己的判斷固化進 scaffold/planner/evaluator，而非逐個 review |
| Junior | 1–2 | **在 harness 裡工作的人**——靠 harness 補足經驗缺口 |
| AI Agent | — | 受 harness 約束的執行者（見 §2 減法） |

**關鍵推論:** harness 不是給 senior 用的（他不需要）。harness 要承載的，正是「**senior 會 catch、junior 會漏**」的那些東西——結構、邊界、品質、未決的歸宿。這與 PRD 模板的防呆承載「architect 會想、PM 會漏 scope/品質」**完全同構**。

---

## §2 Harness = Agent − Model（核心減法）

> **harness = agent 減去 model**——即模型能力之外的**所有約束結構**:scaffold、planner、evaluator、規則、判準、追蹤。

- **Model** 提供:能力（生成、推理）。
- **Harness** 提供:不漂移、可信任、architect 級判斷的**結構保證**。
- **不靠換模型，靠加 harness。** 能力夠了，缺的是約束——讓強模型在正確的軌道上、產出可被信任的結果。

> 印證:PRD 模板那十幾輪工作，沒換過模型，全在做 harness（STYLE 規則、歸宿標籤、自動審計、判準 R12/R13/R14）。本方法論是把這個體會從「一份文檔」放大到「一整個 codebase」。

---

## §2.5 自建 vs 接現成（harness 的邊界）

> **不是所有 harness 都要自己造。** 社群已有成熟的 agentic workflow 框架（Superpowers、mattpocock/skills 等），其 feature-level 的執行紀律（TDD、code review、subagent 隔離）比自造更成熟、更新更勤。**本方法論的價值不在重造這些，在它們沒有的上游那層。**

劃界原則:**現成框架覆蓋 feature-level 的「怎麼做」，自建 harness 守 project-level 的「做什麼/為何」。**

| 層 | 誰負責 | 為什麼 |
|---|---|---|
| **Project-level**（PRD 進入點、歸宿機制、出口條件、ARCH 跨 feature 結構） | **自建** | 現成框架**沒有這層**——它們多從單一 feature 的 brainstorm 起步，不管「整套 codebase 的 what/why 怎麼框、未決怎麼傳遞」。這是本 harness 比現成框架強的地方 |
| **Feature-level**（brainstorm→spec→plan→TDD→review→PR） | **接現成**（Superpowers 主鏈） | Superpowers 的七階段（spec→plan→TDD→subagent dev→review）就是成熟的「Feature SDD→實作→Evaluator」實作:plan 含可跑 code、每 task 掛確切路徑、強制 RED-GREEN-REFACTOR。自造只會更差 |
| **單點補強**（grill / handoff / glossary 維護） | **已在做 = 接現成**（mattpocock/skills） | `grill-with-docs`、`handoff`、CONTEXT.md glossary——**正是本專案這幾輪手動在做的事**（grill PRD、HANDOFF-004、Glossary 釘術語）。這些不需自建,直接接 skill |

> **關鍵自省**:本專案手動做的 grill、handoff、術語釘定,mattpocock/skills 已自動化。**別把這些重新發明成 kit 的一部分**——kit 該專注在現成框架沒有的 project-level 那層,其餘接現成。

> **同構仍成立,但分工改變**:四支柱(§3)的概念框架不變,但落地時——**Initializer / PRD 進入點 / ARCH 自建;Planner 部分自建(project→feature 切分)、部分接 Superpowers(feature 內 task 拆解);Harness 的 feature-level 約束接現成;Evaluator 的 project-level 審計(§-引用、章節連續)自建、feature-level(TDD、測試)接現成。**

---

## §3 四支柱（Four Pillars）

每支柱:**它治什麼問題 → 機制 → 與 PRD 模板的同構**。

### §3.1 Harness Engineering（底層，貫穿三者）

- **治:** AI agent 開發大 feature 時的**漂移**——失焦、結構亂長、品質不一致、跨步驟丟脈絡。
- **機制:** 用 scaffold + planner + evaluator 三者組成的約束層，把 agent 框在 architect 設定的軌道內。
- **同構:** = PRD 模板那整套判準（R8 分層、歸宿、出口條件）對「寫 PRD 的人」的約束，放大成對「寫 code 的 agent」的約束。

### §3.2 Scaffolding / Initializer（給骨架）

- **治:** 從零搭 codebase 時，每個 project 重複決定「repo 怎麼長、文件放哪、範例長怎樣」——junior + AI 容易搭出不一致、非標準的結構。
- **機制:** **Initializer** 給每個 project 一個可預展的 repo 結構 + 文件範例（PRD/ARCH/SDD 範本、目錄骨架、約定）。拿到即有正確起點。
- **同構:** = PRD 模板本身就是一份 scaffold;「project 進入點」就是 repo 的 `init`——一次把骨架框死，後面照著長。

### §3.3 Planner（拆解 + 可追蹤）

- **治:** 大 feature 不拆就無法並行、無法追蹤「做到哪、誰負責、什麼卡住」;AI 一次吞太大會失控。
- **機制:** **Planner** 強制 feature → task breakdown，每個 task 有穩定 ID、有狀態、有歸宿（誰做 / 卡什麼 / 下傳何處），全程 trackable。
- **同構:** = 歸宿標籤 + FR-n 可引用編號 + 出口條件。每條拆出來的東西都「有去向、可追蹤」;「ready」不是「全做完」，是「**全部有歸宿**」。

### §3.4 Evaluator（品質門）

- **治:** junior + AI 產出的 code 品質不齊;「能跑」不等於「對」「完整」「可維護」——最常漏的是非功能面（失敗處理、邊界、可觀測）。
- **機制:** **Evaluator** 在每個關卡逼問品質、自動檢查（結構、引用一致性、測試、NFR 覆蓋），不通過不放行。
- **同構:** = §6 NFR 逼漏「逼你想」+ 自動審計（§-引用解析、SDD 引用數不變、章節連續）。evaluator 承載「senior 會 catch、junior 會漏」的品質判斷。

---

## §4 End-to-End Workflow（Project → Feature）

一個 project（= 一個大 feature 做成一套 codebase）從啟動到交付的序列。**兩個 level:project level 做一次、feature level 每 feature 一次。**

```mermaid
flowchart TD
    Init["🔧 Initializer<br/>scaffold repo + 空模板(PRD/Arch/SDD)"]:::pillar

    subgraph PROJ["PROJECT LEVEL（整套 codebase，做一次）"]
        PRD["📄 PRD — 進入點<br/>what / why · scope · 品質 · 假設 · 待決<br/>每個未決掛歸宿<br/>〔Senior / Architect〕"]:::doc
        G1{"出口條件<br/>未決全有歸宿?<br/>(無空標籤)"}:::gate
        ARCH["📄 Architecture（= project-level SDD）<br/>跨 feature 結構 · 分層 · 共享元件 · 不變式 · 技術棧<br/>〔Senior / Architect〕"]:::doc
    end

    Plan["🗂️ Planner<br/>feature breakdown · 每 task 掛 ID + 歸宿 + 狀態 · trackable"]:::pillar

    subgraph FEAT["FEATURE LEVEL（每個 feature 一輪 · ⚡接 Superpowers）"]
        FSDD["📄 Feature SDD / Spec<br/>該 feature 的元件 / 接口 / 數據 / 失敗落點<br/>⚡Superpowers: brainstorm→spec"]:::ext
        IMPL["⌨️ Plan→TDD→實作<br/>⚡Superpowers: plan(含可跑code)→RED-GREEN-REFACTOR<br/>〔Junior + 🤖 Agent，subagent 隔離〕"]:::ext
        G2{"✅ Review gate<br/>⚡Superpowers: 兩階段 review<br/>+ 自建 project-level 審計"}:::gate
        FDONE["✓ feature done → PR"]:::done
    end

    Harness["⛓️ Harness = Agent − Model（貫穿全程）<br/>規則 / 判準 / 約束，框住 agent 不漂移"]:::harness

    Init --> PRD
    PRD --> G1
    G1 -->|ready| ARCH
    G1 -->|有空標籤 → 補歸宿| PRD
    ARCH --> Plan
    Plan -->|逐 feature| FSDD
    FSDD --> IMPL
    IMPL --> G2
    G2 -->|pass| FDONE
    G2 -->|fail → 退回| IMPL
    FDONE -.->|下一個 feature| Plan
    Harness -.約束.-> IMPL
    Harness -.約束.-> FSDD

    classDef pillar fill:#E8821E,stroke:#9C5410,color:#fff
    classDef doc fill:#1565D8,stroke:#0B3C8C,color:#fff
    classDef gate fill:#FFF4D6,stroke:#B8860B,color:#16222C
    classDef impl fill:#1E8E55,stroke:#0F5C36,color:#fff
    classDef harness fill:#6B4FBB,stroke:#3F2E73,color:#fff
    classDef done fill:#DFF5E1,stroke:#2E8B57,color:#16222C
    classDef ext fill:#FCE8D5,stroke:#C1622E,color:#16222C,stroke-dasharray:5 3
```

**逐階段:誰做 / 自建或接現成 / 產出什麼交接物 / 過什麼 gate**

| 階段 | Level | 誰 | 自建 / 接現成 | 交接物 | Gate（出口條件） |
|---|---|---|---|---|---|
| 0. Init | project | Senior | **自建** Initializer | repo 骨架 + 空模板 | 結構就位 |
| 1. PRD | project | Senior/Architect | **自建** 進入點 | 填好的 PRD（what/why/scope/品質/假設/歸宿） | **未決全有歸宿、無空標籤** |
| 2. Architecture | project | Senior/Architect | **自建** project-level 設計 | Architecture 文件（codebase 框架） | 框架自洽、PRD 的 `→Architecture` 歸宿都接住 |
| 3. Breakdown | project→feature | Senior + Junior | **自建** project→feature 切分 + ⚡Superpowers feature 內拆 task | feature/task 清單，每條 ID+歸宿+狀態 | 每 task 有 owner、可追蹤 |
| 4. Spec | feature | Senior + Agent | ⚡**Superpowers** brainstorm→spec | 該 feature 的 spec（含 out-of-scope） | spec 經人 review |
| 5. Plan→實作 | feature | Junior + Agent | ⚡**Superpowers** plan→TDD（subagent 隔離） | code（plan 含可跑 code、RED-GREEN-REFACTOR） | 測試先紅後綠 |
| 6. 把關 | feature | — | ⚡**Superpowers** 兩階段 review + **自建** project-level 審計 | 檢查報告 + PR | review 過 / 審計過 → 不過退回 5 |

> **分工一句話**:**階段 0–3 自建（現成框架沒有的 project-level）**;**階段 4–6 接 Superpowers（成熟的 feature 執行紀律）**;單點的 grill / handoff 接 mattpocock/skills（且本專案已在手動做）。

> **層級關鍵(你定的)**:**Architecture = project-level SDD**(整套 codebase 一份);**Feature SDD/Spec = feature-level**(每 feature 一份)。二者都是「設計(how)」,差在 scope 大小,非抽象 vs 具體。**PRD 是 project 進入點(what/why),往下歸宿 `→Architecture`**;Architecture 可再往下切成各 feature spec,那是 how 內部的事。

> **四支柱在流裡的位置(分工後)**:Initializer 開場給骨架(自建)、Planner 在 project→feature 接縫拆解(切分自建、feature 內接 Superpowers)、Harness 貫穿實作(feature-level 約束接 Superpowers)、Evaluator 守質量門(project-level 審計自建、feature-level 測試接 Superpowers)。**進入點 → 分叉+歸宿 → 質量門** 的骨架不變,只是 feature-level 換成現成框架承載。

---

## §5 Open Questions（待下個 session，各掛歸宿）

> 吃自己的狗糧:未決條目掛歸宿，下個 session 從這分叉。**本輪「自建 vs 接現成」(§2.5)已收斂部分 OD,歸宿更新如下。**

| ID | 待決 | 歸宿 |
|---|---|---|
| OD-1 | ~~Harness 的具體形態~~ **部分已定（§2.5）**:feature-level 約束**接 Superpowers**(不自造);**剩自建部分** = project-level 的進入點規則(PRD 模板 + 歸宿機制 + 出口判準),形態為 `.claude/rules` + 模板檔 | ✓部分定;剩 project-level rules 落地 →下個 session |
| OD-2 | Initializer 預展的 repo 結構 / 文件範例**具體清單** | →下個 session;**已承接** PRD 模板 v0.3 + STYLE v1.2;剩 ARCH/SDD 範本待抽 |
| OD-3 | ~~Planner 的 task breakdown 載體~~ **部分已定（§2.5）**:**feature 內 task 拆解接 Superpowers**(plan 含可跑 code);**剩自建** = project→feature 切分 + 與既有 OD/FR 編號銜接 | ✓部分定;剩 project→feature 接縫 →下個 session |
| OD-4 | ~~Evaluator enforce 方式~~ **部分已定（§2.5）**:**feature-level(TDD/測試/review)接 Superpowers**;**剩自建** = project-level 審計(§-引用解析、章節連續、SDD 引用數不變)已有腳本範式 | ✓部分定;剩 project 審計接 CI →下個 session |
| OD-5 | 四支柱與「2-3 人團隊實際工作流」如何咬合（senior 何時介入、junior 與 agent 的分工） | ⊙待團隊實際試 |
| OD-6 | **新增**:自建層與 Superpowers 的**接縫**——PRD/ARCH(自建)產出如何餵給 Superpowers 的 brainstorm/spec?是手動轉、還是寫個 adapter skill 讓 Superpowers 讀 PRD 的 FR/歸宿? | →下個 session（接縫設計） |

> **本輪最大收穫**:§5 從「五個都待從零設計」收斂為「**上游自建、下游接現成**」——OD-1/3/4 各砍掉一半(feature-level 接現成),只剩 project-level 自建 + 一個新接縫問題(OD-6)。harness 要造的東西大幅縮小。

---

## §6 一句話帶走

> **這套 = 把 architect 的判斷做成 harness，讓 junior + AI 在裡面產出 architect 級的大 feature 框架。** 它跟我們剛做的 PRD 模板是同一個內核（固化判斷、補經驗缺口、未決有歸宿、品質逼漏），只是從「一份文檔」放大到「一整個 codebase 的搭建」。

> **但 harness 不必全自造**:feature-level 的執行紀律（TDD、review、subagent）接 Superpowers,單點的 grill/handoff 接 mattpocock/skills（本專案已在手動做）。**自建的價值集中在現成框架沒有的上游**——project 進入點、歸宿機制、project/feature 兩級設計分層。一句話:**上游自建判斷,下游接現成紀律,接縫是關鍵。**
