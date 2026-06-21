# Scaffold — 產品 Repo 樣本結構

| 欄位 | 值 |
|---|---|
| 用途 | `init` 一個新產品 repo 的**樣本骨架**。複製 `software-product/` 出去即起手 repo。 |
| 讀者 | ① 人(看結構、繼續改)② AI agent(讀懂這 repo 是什麼、邊界在哪) |
| 上游 | 結構理據見 kit 的 `DESIGN-PHILOSOPHY` / `WORKFLOW`。本檔是 scaffold 的定向器,非教學。 |

> **給 Cursor 的話**:這是一個**樣本 scaffold**,不是已完成的產品 repo。`software-product/` 下的空目錄帶 `.gitkeep` 說明各自用途;改它時,把空殼換成真內容,別在空目錄塞無關東西。本 scaffold 會在 Cursor 裡持續演進。

---

## 核心原則(動結構前先讀)

1. **空目錄是謊言——除非它自我說明**。本 scaffold 的空目錄都帶 `.gitkeep` 講清「等什麼內容」。新增目錄時也照辦,別放沒說明的空殼讓人/AI 誤判「這功能已存在」。
2. **結構反映現在有什麼,不是希望變成什麼**。`grpc/` `k8s/` `contract tests`、**`src/` 內部分層**等**不預先建**,靠觸發條件才長(見下表)。選不選某種分層(hexagonal / DDD / 扁平…)是 how,屬階段 2 ARCH——階段 0 的 scaffold 不替它拍(見 ADR-0001)。
3. **自建 vs 接現成**:project-level(docs、rules)自建;feature-level(skills)接 Superpowers。這條決定了 `.claude/` 怎麼填。
4. **docs 給人、.claude/rules 給 AI**:同一規則兩處有別——docs 完整脈絡,rules 精簡可執行。別把整份 doc 塞進 rules。

---

## 結構總覽

```
software-product/
├── CLAUDE.md              ★ AI 進入點(索引:現況/規則/命令/邊界)
├── README.md              人的進入點
├── CONTEXT.md             ★ glossary 單一真相(領域語言;PRD/ARCH/code 共用,domain-modeling 格式,lazily 填)
├── .env.example           secret 範本(真值走 .env,不進 git)
├── .gitignore
├── Taskfile.yml           命令集中地(AI 與人共用,別自己拼指令)
│
├── docs/                  ── 自建層(現成框架沒有)──
│   ├── product/
│   │   └── prd.md         進入點 what/why ← kit PRD 模板填(roadmap 折在其 §7,獨立檔觸發才長)
│   ├── architecture/
│   │   ├── overview.md    project-level how + invariants ← kit ARCH 模板(待抽)
│   │   └── adr/           決策記錄(0001 確立機制,之後每個難逆轉決策)
│   └── progress.md        ★ 現況單一來源(session 暖開機 / 收工更新)
│
├── src/                   內部分層**不預設**——由 ARCH 決定(見 ADR-0001),別預鋪空層
│
├── tests/
│   ├── unit/              domain/application 單元測試
│   └── integration/       跨元件/接 DB(contract/ e2e/ 對外/可部署再加)
│
├── config/               環境設定(secret 走 .env)
├── db/migrations/        schema as code(append-only)
├── scripts/              dev/test/build/migrate
│
├── .github/
│   ├── workflows/        CI(第一天就要最小 CI)
│   └── CODEOWNERS        review gate + AI guardrail(保護 domain/ migrations/)
│
└── .claude/
    ├── rules/            ── 自建 ── project-level 約束(architecture/conventions/style)
    └── skills/           ── 接現成 ── Superpowers + 4 個 mattpocock pinned 單點 skill(grill / handoff / domain-modeling),不自寫(見其 README)
```

★ = AI/協作的關鍵錨點。

---

## 文件清單 — 8 份核心 doc（manifest）

樹狀圖標「放哪」,本表標「是什麼 / 誰寫 / 該有什麼」。Key contents 暫集中於此統一維護;待各模板抽出後,contents 下放到對應模板、本欄收斂為指向(現在**先不下放**)。各 doc「在哪個階段產出」見 `WORKFLOW.md` 階段表,不在此重列(DRY)。

| 文件（落點） | 角色（一句） | Key contents | Owner（寫者） | 對應 kit 模板 |
|---|---|---|---|---|
| root `CONTEXT.md` | 詞彙——領域語言單一真相,PRD / ARCH / code 共用 | • 領域詞彙(what it IS,非 how) • `_Avoid_` 同義詞 • 自然叢集分組 | 全隊(`domain-modeling` 維護) | domain-modeling `CONTEXT-FORMAT`（外部 skill,不自寫） |
| `docs/product/prd.md` | 契約——定 what / why,鎖 scope 不漂 | • 問題陳述 • 目標用戶 • user flow • in / out-of-scope • feature + 優先序 • 成功指標 • non-goals | Product + Architect（Architect 驗可行性） | `prd.template.md` ✓ |
| `docs/architecture/overview.md` | 骨架——定 how,團隊放大時元件仍一致 | • component breakdown • layer boundaries • data flow • tech stack + rationale • invariants（絕不可破） • key trade-offs • integration points | Lead Architect | `arch.template.md` ✓ |
| `.claude/rules/`（conventions / execution） | 操作手冊——讓 AI 輔助開發有紀律、一致 | • 怎麼界定 task • 怎麼拆 feature • 決策處置協定（自決 vs 升級） • 執行規則（測試 / commit / PR 大小） • 檔名 / 命名約定 | Lead Architect | AI-Workflow-Rules 模板（待抽） |
| `docs/ui-context.md` ⚠待補位 | 視覺單一來源——防多人協作 UI 碎裂 | • design tokens（色 / 間距 / 字） • component 清單 + 狀態 • layout pattern • a11y baseline • do / don't | Architect + Designer | UI-Context 模板（待抽） |
| `docs/progress.md` | 活日誌——人與 AI 的「現在在哪」單一來源 | • 當前階段 • 進行中 • 已完成 • decision log（what + why） • 已知 blocker / 風險 | Architect（全隊更新） | Progress-Tracker 模板（待抽） |
| `docs/architecture/adr/NNNN.md` | 記憶——每個重大決策的完整脈絡 | • context / problem • 考慮過的選項 • 拍板 • consequences / trade-offs • 狀態（proposed / accepted / superseded） | Lead Architect | ADR 模板（待抽） |
| PRD §7（預設）/ `docs/product/roadmap.md`（觸發才獨立） | 排序器——把 PRD 排成分階段里程碑 | • milestones / phases • 粗略 timing • feature 間依賴 • 階段進入 / 退出準則 | Architect + Product | **預設折入 PRD §7**;獨立檔見「觸發才長」表 |

⚠ **三個對齊待釘(下放或抽模板前順手收掉)**:

- **命名已對到 scaffold 實際落點**:你給的 `architecture.md` / `ai-workflow.md` / `ui-context.md` → 實為 `overview.md` / `.claude/rules/` / `docs/ui-context.md`。其中 **`ui-context.md` 現結構樹還沒位子**(標 ⚠待補位)——暫定 `docs/ui-context.md`,要不要改 `docs/design/` 待定;定了同步更新上方結構樹。
- **Owner 欄是「誰寫」,強制由 `.github/CODEOWNERS` 落地**——別讓兩處各說各話。
- **roadmap 獨立檔 vs 折入 PRD §7**:PRD 模板 §7 已有 Roadmap / Priorities 節,兩者擇一,待拍。

---

## 第一天就放 vs 觸發才長

**第一天就放**(本 scaffold 已含):
- 根檔(CLAUDE.md / README / **CONTEXT.md**〔glossary 單一真相,self-doc stub、術語釘下才填〕 / Taskfile / .env.example / .gitignore / CODEOWNERS)
- `docs/`(prd / architecture+adr / progress)——**adr/ 第一天就放**,因第一天就在做決策
- `src/`(空殼,**內部分層不預設**——見下與 ADR-0001)、`tests/`(unit+integration)、`config/`、`db/migrations/`、`scripts/`
- `.github/workflows/`、`.claude/`(rules+skills)——**skills 第一天就放,內容接現成:Superpowers 主鏈 + 4 個 mattpocock pinned 單點 skill(grill / handoff / domain-modeling)**

**觸發才長**(現在別建,別放空殼):

| 加這個 | 觸發條件 |
|---|---|
| `docs/product/roadmap.md`(獨立 roadmap) | 排程複雜到 PRD §7 裝不下(跨多季 / 強依賴圖 / 明確日期里程碑);預設折在 PRD §7 |
| `src/` 內部分層（hexagonal / DDD / 扁平 `src/<pkg>`…） | ARCH 拍板架構後（`docs/architecture/overview.md` + 一條 ADR 記錄選了什麼） |
| `docs/architecture/adr/000N` | 做了新的難逆轉架構決策 |
| `tests/contract/` | 開始對外暴露 / 消費 API |
| `tests/e2e/` | 有可部署的完整流程 |
| `docs/operations/` | 第一次真的上 production |
| `deploy/k8s/` `helm/` | 真的跑在 cluster 上 |
| `src/interfaces/grpc/` `jobs/` | 真的寫了那個 interface |
| `.claude/skills/<自建>` | 某 project-level 需求 Superpowers/mattpocock 都沒覆蓋(如 PRD→Superpowers 接縫 adapter) |

> 原則重申:**先用現成的把流程跑起來,再往上游補自建**。別一開始就卡在造 initializer / 寫一堆空目錄。

---

## 與 kit 其他部分的關係

```
kit/templates/docs/prd.template.md  ──填──→  scaffold 的 docs/product/prd.md
kit/templates/docs/arch.template.md ──填──→  scaffold 的 docs/architecture/overview.md
kit/STYLE-001.md                    ──落地──→ scaffold 的 .claude/rules/style.md
kit/WORKFLOW.md                     ──指導──→ scaffold 怎麼一階段階段長出來
Superpowers(外部)                   ──裝進──→ scaffold 的 .claude/skills/
mattpocock/skills(外部,MIT,pin)    ──裝進──→ scaffold 的 .claude/skills/(grill / handoff / domain-modeling,自動化原本手動紀律)
```

scaffold 是「骨」,kit 的模板是「填骨的肉」,Superpowers 是「feature-level 的肌肉」。

---

## 在 Cursor 繼續改時的提醒

- 改 `software-product/` 下的結構時,**同步更新本 STRUCTURE.md 的結構總覽**,別讓說明與實際脫節。
- 新增目錄一律帶**自我說明的 .gitkeep**(講清等什麼內容)。
- 任何「觸發才長」的東西,**真的觸發了再加**,別預先鋪空殼。
- `.claude/skills/` 維持「接 Superpowers」原則——除非遇到現成框架沒有的 project-level 需求,才自寫。
