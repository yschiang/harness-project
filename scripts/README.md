# scripts/

Kit 的生成 / 安裝工具。
每支都是 self-contained 的 bash,開頭註解就是完整用法(跑 `--help` 也行)。

| 檔案 | 用途 |
|---|---|
| `init-project.sh` | 從 kit scaffold 生成一份乾淨的產品 repo |
| `skills/install-understand-anything.sh` | 把外部的 Understand-Anything skills 裝進 Claude Code(不走 `/plugin install`) |

## init-project.sh

從 `scaffold/software-product/` 複製出一份新的產品 repo。
順手把 `AGENTS.md -> CLAUDE.md` 的 symlink 重建好,讓 Codex / Cursor 和 Claude Code 讀同一份 instruction 檔。

```bash
scripts/init-project.sh <target-dir>
scripts/init-project.sh --with-cross-runtime-skills <target-dir>
```

`--with-cross-runtime-skills` 會把可攜的 `research-codebase` skill 裝進 `~/.agents/skills/`,給只讀 user-level skill 目錄的 Codex / Gemini CLI 用。
預設關閉,避免意外寫入 `$HOME`。
Claude Code 不需要這個旗標。

## skills/install-understand-anything.sh

把 [Understand-Anything](https://github.com/Egonex-AI/Understand-Anything) 的 8 個 skill 裝進 Claude Code,**不用 `/plugin install`**。

上游自己的 `install.sh` 平台清單裡沒有 Claude Code,而且不論如何都會重新 git clone。
這支改成抓(或重用)release ZIP,把 skills 直接 symlink 進 Claude 的 skills 目錄,再跑一次 skills 依賴的 pnpm build。

```bash
scripts/skills/install-understand-anything.sh              # 抓 main,裝 user-level(~/.claude/skills)
scripts/skills/install-understand-anything.sh --ref v2.8.1 # 釘在某個 release tag
scripts/skills/install-understand-anything.sh --src DIR    # 用已解壓的 repo,跳過下載
scripts/skills/install-understand-anything.sh --project DIR # 只裝給某個專案(DIR/.claude/skills)
scripts/skills/install-understand-anything.sh --uninstall  # 移除 symlink(保留複製出來的 repo)
```

裝完重開 Claude Code,輸入 `/understand` 驗證。

執行細節:
- 來源會被複製到 `~/.understand-anything/repo`(穩定落腳處),所以下載用的暫存 ZIP 刪掉也不影響 symlink。
- skill 不是純 prompt,會呼叫 bundled 的 Node(`.mjs`/`.cjs`)+ Python(`.py`)腳本和一個要編譯的 TypeScript core,所以需要 **node >= 22、pnpm、python3**(下載模式另需 curl + unzip)。
- 上游 plugin 的 `hooks/` 在純 skill 安裝下不會自動註冊;核心 `/understand` 不受影響。
