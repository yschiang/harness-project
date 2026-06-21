# Rules — project-level 約束(自建)

> 給 AI agent 的硬規則。**這是自建 harness 的核心**(現成框架沒有 project-level 約束)。

放這裡的 rules(對應 STYLE-001 的落地):
- `architecture.md` — 不變式、layer boundary(domain 不依賴外層等)。建議 alwaysApply。
- `conventions.md` — naming、檔案結構、ID 規範(FR-n / OD-n / D-n)。
- `style.md` — 承接 STYLE-001 的硬規則(章節英文內文中文、半形空格、歸宿標籤…)。

> rules 給 AI 用(精簡、可執行);docs/ 給人讀(完整脈絡)。別把整份 architecture.md 塞進 rules。
