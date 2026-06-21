# Architect Starter Kit

未來開新 software project 時,project architect 複用的起手資產。產出乾淨的產品 repo,並隨實戰持續自我改進。

## 三層 + 回饋迴路(本 kit 的核心)

```
examples/   →   findings/   →   templates/   →   scaffold/
(真實填好)      (暴露缺口)      (抽象骨架)      (目錄骨架)

 用 kit 做真    發現模板缺      回填修正模板    一鍵生成新 repo
 PRD/ARCH …  →  這幾點      →  讓骨架更好  →  帶著改進產出
      └──────────────── 持續迴圈 ────────────────┘
```

每次用 kit 做真東西,就餵養 kit 自己:**範例暴露缺口 → 缺口修正模板 → 模板產出更好的下一份**。

## 目錄

| 目錄 | 是什麼 | 進入準則 |
|---|---|---|
| `examples/` | **填好的真實範例**,原封不動 | 真實做過、可當黃金參考的文件。AI 學一份填好的勝過讀十行空模板 |
| `findings/` | 範例暴露的**模板改進通則** | 脫離特定專案、對未來每份都適用的洞見(backlog) |
| `templates/` | **空白範本**(帶 placeholder) | 從 examples 抽骨架 + 消化 findings 後產生 |
| `scaffold/` | **產品 repo 目錄骨架** | 空殼 + `.gitkeep`,`init-project.sh` 複製出去即起手 repo |
| `scripts/` | 生成 / 驗證工具 | `init-project.sh` 把 templates 填進 scaffold |

## 不進 kit 的東西

**session 過程產物**(HANDOFF、FR 對照表、某次改動的施工記錄)不進 kit。判準:**綁特定專案的 → 過程產物;能套用到未來的 → 資產**。kit 只收資產。

## 現況

- ✅ `examples/prd/` — **兩份**黃金 PRD 範例(PM-FILECHK + LOADER-MON)
- ✅ `examples/arch/` — 一份 ARCH 範例(LOADER-MON)
- ✅ `findings/` — **已排空**:PRD loop 發現(L1–L18)已全數回填進 `templates/docs/prd.template.md` v0.3(Core Claim 選填、§2 goal→metric 兩層、§6 NFR 一條一列 + NA/TBD、§5.1 觸發判準、§7 優先序≠時程)。原始發現檔移入 `findings/_archive/`(L18 附錄字母化的後續仍由 HANDOFF-007 §3 追蹤)。
- ✅ `templates/docs/prd.template.md` — 已抽(v0.3,消化完 L1–L18)
- ⬜ `templates/docs/arch.template.md` — 待抽(骨架對象:LOADER-MON-ARCH;見 HANDOFF-007 §2)
- ⬜ `scaffold/` — 進行中(見 HANDOFF-007)
- ⬜ `scripts/init-project.sh` — 待寫

下一步:抽 `templates/docs/arch.template.md`(骨架對象:LOADER-MON-ARCH);ARCH 甲/乙待拍見 HANDOFF-007 §2。
