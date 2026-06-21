# Project Workflow — Operating Playbook

| 欄位 | 值 |
|---|---|
| 編號 | `WORKFLOW-001`（draft） |
| 版本 | v0.1 |
| 定位 | 從零搭一套 codebase（一個大 feature）的**操作手冊**——每階段做什麼、用哪個工具、過什麼 gate。 |
| 上游 | 設計理據見 `DESIGN-PHILOSOPHY-001`（本檔是其 §4 的可執行展開）。判準/規則見 `STYLE-001`。 |
| 何時用 | 大 feature / 從零搭系統（需跨文件分叉、多未決、多外部依賴）。**小 feature 不用**——直接進 Superpowers 的 brainstorm 即可。 |

> **一句話**:上游（階段 0–3）自建判斷，下游（階段 4–6）接 Superpowers 紀律,接縫在階段 3→4。本手冊重點不在重述理念,在**告訴你每一步實際下什麼、卡在哪、怎麼過關**。

---

## 全景

```
階段 0      階段 1        階段 2         階段 3            階段 4–6
Init   →   PRD     →    ARCH      →   Breakdown    →   Feature 迴圈
骨架       進入點       project-how    切 feature       ⚡Superpowers
自建       自建         自建           自建+接縫         brainstorm→spec→
           ↑G1出口      ↑PRD歸宿       ↑每task有歸宿     plan→TDD→review→PR
           無空標籤      都接住                          ↑G2 review+審計
─────────────────────────────────  │  ──────────────────────────────
        自建層（現成框架沒有）       接縫        接現成（Superpowers）
```

**兩個尺度、同一節奏**:project 尺度（PRD→ARCH）跑一次；feature 尺度（spec→PR）每 feature 一次。兩者都是「框定 → gate → 放行」。

---

## 階段 0 — Init（給骨架）

**做什麼**:跑 initializer，生出空 repo 骨架 + 空模板。

**自建 / 接現成**:自建。

**產出**:
- 目錄骨架（`docs/` `src/` `tests/` `.claude/` 等，按你的 scaffold）
- 空模板就位:`PRD_template.md`、`ARCH_template.md`(待抽)、`STYLE-001.md`
- `.claude/rules/`、`.claude/skills/`(裝 Superpowers + 選用 mattpocock/skills)

**Gate**:結構就位即可往下。

**實際操作**:
```bash
# 裝現成框架(feature-level 紀律,階段 4–6 會用)
/plugin install superpowers@claude-plugins-official
# 選用:單點 skills(grill / handoff)
#   mattpocock/skills — 但注意這些你可能已在手動做
```

> ⚠ **別在這裡造 Superpowers 已有的東西**。Init 只負責 project-level 骨架 + 把現成框架裝好。

---

## 階段 1 — PRD（進入點）

**做什麼**:用 `PRD_template.md` 填出這個 project 的 what / why / scope / 品質 / 假設 / 待決,**每個未決掛歸宿**。

**自建 / 接現成**:自建(這是 harness 比現成框架強的核心層,Superpowers 沒有)。

**誰**:Senior / Architect。

**產出**:填好的 PRD。

**Gate（G1,最重要的一道閥門）**:
```
掃過所有未決(§8 OD / §0.2 假設 / §6 NFR-TBD)
  → 每條都掛歸宿之一?  ✓D-n / →Architecture / ⊙PM / ⊙owner:X
      是 → PRD ready,放行去階段 2
      否 → 退回補歸宿(補「誰去解」,不是補「解出來」)
```

> **G1 的精妙**:不要求「問題都解決」,只要求「問題都有去向」。假設可以還沒驗(卡 owner),但不能沒寫誰去驗。**這讓 ready 可機檢,不靠主觀。**

**可自動化**:G1 的「每條有歸宿」可寫腳本掃(掃 OD/假設/NFR 表,抓沒有歸宿欄的列)。這是最接近能 enforce 的 gate。

---

## 階段 2 — ARCH（project-level 設計）

**做什麼**:接住 PRD 的所有 `→Architecture` 歸宿,定跨 feature 的結構、分層、共享元件、不變式、技術棧。

**自建 / 接現成**:自建。

**誰**:Senior / Architect。

**產出**:Architecture 文件(= project-level SDD,整套 codebase 一份)。

**Gate**:框架自洽 + **PRD 的每個 `→Architecture` 歸宿都被接住**(沒有一條 PRD 丟過來的 how 問題懸空)。

> **層級關鍵**:ARCH = project-level SDD;Feature SDD/Spec = feature-level。二者都是「設計(how)」,差在 scope。ARCH 管整套 codebase 的 how,各 feature spec 管單 feature 的 how。

---

## 階段 3 — Breakdown（切 feature + 接縫）

**做什麼**:把 ARCH 拆成可並行、可追蹤的 feature/task,每個掛 ID + 歸宿 + 狀態。**這一步是自建層與 Superpowers 的接縫所在。**

**自建 / 接現成**:**混合**——project→feature 的切分自建;feature 內部 task 拆解交給 Superpowers。

**誰**:Senior + Junior。

**產出**:feature 清單,每個 feature 一個進入 Superpowers 的入口。

**Gate**:每 task 有 owner、可追蹤。

**接縫怎麼接(OD-6,本手冊要解的關鍵)**:
```
自建層產出                    餵給 Superpowers
──────────                    ──────────────
PRD 的 FR-n + AC          →   feature 的 spec 種子
ARCH 的元件/接口          →   feature 的技術 context
PRD/ARCH 的歸宿標籤       →   標明哪些是已決(可直接做)、
                              哪些卡 owner(先擱)
```
- **手動轉**(v1 起步):architect 把某 feature 相關的 FR/AC/ARCH 段落,貼進 Superpowers 的 brainstorm 當輸入。
- **adapter skill**(v2 優化):寫一個 skill 讓 Superpowers 直接讀 PRD 的 FR 區塊 + 對應 ARCH 節,自動生 spec 種子。⊙待設計。

> **接縫的本質**:自建層輸出的是「結構化的 what/why + 已決/未決」,Superpowers 接手「怎麼把這個 feature 做出來」。轉換點就在這裡。

---

## 階段 4–6 — Feature 迴圈（⚡接 Superpowers）

每個 feature 跑一輪。**這三階段不自建,直接用 Superpowers 的成熟鏈。** 你只需把階段 3 的 feature 入口餵進去。

### 階段 4 — Spec（brainstorm→spec）

**⚡Superpowers**:brainstorming skill 用 Socratic 提問逼清需求,產出 spec(含 out-of-scope 清單)。

**誰**:Senior + Agent。

**Gate**:spec 經人 review(Superpowers 在 brainstorm→writing-plans 之間有人類 review 點)。

**實際操作**:描述「來討論這個 feature」即觸發 brainstorming;把階段 3 的 FR/AC/ARCH context 一起給。

### 階段 5 — Plan→實作（plan→TDD）

**⚡Superpowers**:
- writing-plans skill 把 feature 拆成 2–5 分鐘的 task,每個含**確切檔案路徑、終端命令、完整失敗測試、最小實作、commit message**。
- subagent-driven-development:每 task 派獨立 subagent(clean context,防漂移)。
- TDD skill:強制 RED-GREEN-REFACTOR(測試先紅、再寫最小實作轉綠、再重構)。

**誰**:Junior + Agent。

**Gate**:測試先紅後綠(Superpowers 字面刪除「測試前寫的 code」)。

### 階段 6 — 把關(review + 審計)

**⚡Superpowers + 自建**:
- **Superpowers**:兩階段 review(spec 符合度 + code 品質),每 task 後跑。
- **自建補強**:project-level 審計——`§-引用解析`、`章節連續`、`跨文件引用一致`(如 SDD↔PRD 的 FR 號、§號)。這是 Superpowers 不管的、你的審計腳本範式該接 CI 的部分。

**Gate**:review 過 + 審計過 → feature done → PR;不過退回階段 5。

**done 後**:回階段 3 取下一個 feature。

---

## 貫穿全程的兩層(不是步驟)

**Harness(框 agent 不漂移)**:
- 上游(階段 0–3):自建的 STYLE 規則、歸宿標籤、`.claude/rules`。
- 下游(階段 4–6):Superpowers 的 skills 本身就是 harness(subagent 隔離、TDD 強制)。

**Evaluator(每個 gate)**:
- G1(階段 1):每條未決有歸宿 → 自建腳本可檢。
- G2(階段 6):TDD + review(Superpowers)+ project 審計(自建)。

---

## 單點工具(隨時可插)

| 工具 | 來源 | 何時用 | 注意 |
|---|---|---|---|
| `grill-with-docs` | mattpocock/skills | 開工前拷問 spec/PRD、釘術語 | **你已在手動做**(grill PRD、Glossary);可改接 skill 自動化 |
| `handoff` | mattpocock/skills | session 太長要交接、換 agent | **你已在手動做**(HANDOFF-004);可改接 skill |
| TDD / review | Superpowers | 階段 5–6 | 主鏈內建,不需另外叫 |

> **自省(寫進手冊免得忘)**:grill 和 handoff 你已手動做得很熟。接 skill 是為了**自動化省力**,不是因為你不會——所以這兩個優先序低,先把上游自建層(階段 0–3)落地,feature 迴圈直接用 Superpowers 跑起來再說。

---

## 落地優先序(帶進 Cursor 的下一步)

1. **先打通階段 4–6**:裝 Superpowers,挑一個小 feature,跑 brainstorm→spec→plan→TDD→review→PR 一遍。**一次真跑勝過讀十遍**。
2. **再補階段 0–3 的自建層**:PRD 模板(v0.3 已有)→ 抽 ARCH 模板 → 寫 initializer(scaffold)。
3. **最後解接縫(OD-6)**:階段 3→4 先手動轉,順了再考慮寫 adapter skill。
4. **審計接 CI**:把既有的 §-引用 / 章節連續審計腳本,接成階段 6 的自動 gate。

> 順序的理由:**下游(4–6)現成、能立刻見效;上游(0–3)是你的真正價值、但要自己造**。先用現成的把流程跑起來,再往上游補自建,避免一開始就卡在造輪子。
