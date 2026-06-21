# Skills — 接現成,不自造

> 本專案的 feature-level 執行紀律(brainstorm / spec / plan / TDD / review)**接 Superpowers**,不自己寫 skill。詳見 repo 根 `WORKFLOW.md` 階段 4–6 與 `DESIGN-PHILOSOPHY` §2.5。

## 安裝(階段 0 Init 時做)

```bash
# 主鏈:feature-level 執行紀律(brainstorm / spec / plan / TDD / review)
/plugin install superpowers@claude-plugins-official
```

外加 4 個 **mattpocock/skills**(MIT)單點 skill,自動化本專案一直手動在做的紀律(見下方「單點 skills」)。**從來源 pin 安裝、不 fork 進本 repo**——它們互相依賴又會更新,複製進來只會半截又 drift。

## 為什麼不自造

Superpowers 的 spec→plan→TDD→review 鏈成熟、更新勤,自造只會更差。**自建的力氣留給 project-level**(PRD 進入點、ARCH、歸宿機制),那是現成框架沒有的。

## 單點 skills(mattpocock/skills · MIT · 接現成,pin 不 fork)

這 4 個正好自動化本 kit 一路手動在做的事;**登記為 pinned 依賴,由來源安裝**,不複製進 repo。

| Skill | 它做什麼(自動化哪件手動事) | 來源(pin) |
|---|---|---|
| `grill-me` | 無情拷問式訪談,逼問把 plan / design 的鬆處釘緊(純拷問,不產文件)= 你手動 grill PRD | `productivity/grill-me` |
| `grill-with-docs` | 同上,但邊拷問邊產 ADR 與 glossary = grill + 釘術語 + 記決策一次到位 | `engineering/grill-with-docs` |
| `domain-modeling` | 主動建/磨 domain model:挑戰術語、造邊界 scenario、即時寫 glossary;**ADR 只在「難逆轉 + 無脈絡會困惑 + 真有取捨」三條皆中才提** = 你的術語紀律 + ADR 觸發判準 | `engineering/domain-modeling` |
| `handoff` | 把當前對話壓成交接文件給下一個 agent;引用既有 artifact 而非複製、脫敏、存 OS temp 不進 repo = HANDOFF-005/006 | `productivity/handoff` |

來源 repo:`github.com/mattpocock/skills`(MIT)。

**依賴(整組裝,別只挑 4 個 SKILL.md)**:`grill-with-docs` → `/grilling` + `domain-modeling`;`grill-me` → `/grilling`;`domain-modeling` → 同目錄 `CONTEXT-FORMAT.md` / `ADR-FORMAT.md`。安裝時連同 `/grilling` 與這些 format 檔一起拉。

⚠ **路徑對齊(採用前釘)**:
- `domain-modeling` 預設 glossary 在 root `CONTEXT.md`、ADR 在 `docs/adr/`。本 scaffold **採 root `CONTEXT.md` 為 glossary 單一來源**(已建於根目錄、首個術語釘下時填),ADR 落點對映到本 scaffold 的 `docs/architecture/adr/`(非 skill 預設的 `docs/adr/`)。其「ADR 三條件」正好就是 ADR-0001 用的判準——一致。
- `handoff` 存 OS temp、不進 workspace ——正好對齊本 kit 把 handoff 當過渡鷹架、不發佈(我們也把 HANDOFF 移出 kit)。一致,無需改。

## 自建 skill 放這裡(僅當現成框架沒有時)

只有當某個 project-level 需求 Superpowers/mattpocock 都沒覆蓋時,才在此寫自建 skill。例如:把 PRD 的 FR/歸宿餵給 Superpowers brainstorm 的 adapter(接縫,見 WORKFLOW OD-6)。
