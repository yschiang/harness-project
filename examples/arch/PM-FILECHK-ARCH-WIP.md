# PM-FILECHK Architecture — WIP

| 欄位 | 值 |
|---|---|
| 編號 | PM-FILECHK-ARCH-001(WIP 重構) |
| 狀態 | WIP — 套用 grilling 定案結構於 PM-FILECHK,作為 ARCH 模板抽取的對照範例 |
| 對應 PRD | PM-FILECHK-PRD-001 |
| 詞彙 | 見 `PM-FILECHK-CONTEXT.md`（glossary 單一真相） |
| 來源 | 內容取自 `PM-FILECHK-ARCH-001.md`;此檔只重排結構、不改設計 |

> **定位:** 本文件定 project-level 的 **how** —— 跨 codebase 的結構、邊界、契約、不變式、關鍵決策(**shape**)。**單一 feature 的 step-by-step how(procedure)不寫這**,交 feature spec(Superpowers)。判別:寫到「第 1 步…第 2 步…」的逐步流程 / 逐拍 trace = procedure → 下沉 feature spec(跨 container 的關鍵路徑可留為 conditional helper)。
> **節標記:** 未標者 = **必填**;標 **｜條件性** 者得視專案省略。本 WIP 暫不編 §號(待結構定案再加)。
> **本 WIP 已落定的 grilling 結論:** Invariants = `不變式 \| 守在哪`(破壞半徑降為 membership 測試,不設欄;承重者 bold) · 3 必填骨幹(System & Components / Interfaces & Boundaries / Invariants) · Decisions = inline ledger + `→ADR` 指針(3 條件閘) · 未決 = 單一 `Open Questions` 表(`ID \| 待決 \| 歸宿`;破壞半徑/退路 欄與 by-owner 索引皆 觸發才長) · PRD→ARCH 覆蓋 = 必填 appendix(只索引、不複製,降級列可見)。

---

## Invariants

> 本系統「絕不可破」的標準屬性 —— AI agent 不得重構掉、會 block PR 的那些。**few-and-load-bearing**:若列到 15 條,多半是錯放的 decision 或 domain-reality。
> **欄義:** **不變式** = 標準屬性;**守在哪** = 靠什麼守住(topology / test / review-gate;早期可填「TBD / 靠 review」,但不可空 —— 這欄會抓出「never break *if X*」的隱性條件)。
> **membership 測試(不設欄,authoring 時套用):** 每條問「破了炸多廣?」—— 答不出嚴重破壞半徑 → 不是 invariant,降為 decision。**承重者(AC 級 / 安全事故級)statement bold。**

| 不變式 | 守在哪 |
|---|---|
| **本系統任何異常/不可用,絕不導致機台無法 run lot(fail-open)** | D4/D7 + 既有 track-in 地板;**依賴 A4**(constraint 可 fail-open) |
| 跨區呼叫嚴格單向 high→low,零 low→high 出站 | **topology 方向寫死(D3),非自律**;C9 |
| Safety 把關環閉合於 low zone,零 high-zone 依賴 | gate 環在 low zone(D2);**依賴 §5-f backstop 已實作**(否則 C6 不成立) |
| 每事實單一權威,無同一事實雙寫 | 資料權威分工(Data Design);trace 寫入欄 |
| Safety path 只讀 Oracle(驗證權威),永不讀 MariaDB | gate 讀 Oracle(C2);trace T20 |
| Gate 即時推導解禁,無快取核准態 | 即時推導(C7);trace T20 |
| **Track-in 即時重比為不可拆地板;逃生門最壞 = alarm,絕非 false PASS** | track-in 重比(D6 / C8);trace T21 |
| 機台 state 永不走 edge;edge 永不碰 state(互斥) | 互斥邊界(見 Interfaces);I5 / I6 |
| Safety transition 一律讀回實際狀態 | 各 postcheck 讀回(C5);trace T15 / T16 / TA2 |

---

## System & Components

> 形式 = C4 **Context(L0)** + **Container(L1)**:Context 框「我方 vs 外部」(= integration points),Container 拆內部元件 + 職責 + 跨區介面。更深的 C4 層(component-internal / code)不放這 —— 單 feature 的 how 交 feature spec(depth cap)。
> **圖是本節的承重產出,非裝飾** —— 職責表是圖的伴讀,不可只給表不給圖(notation 可換:C4 / flowchart / ASCII 擇一,但要有)。

**Context(L0):** 本系統(High A / Low A)與外部角色之關係。跨區方向一律 high→low。

```mermaid
%%{init: {"theme":"neutral", "themeVariables": {"background":"#FFFFFF"}}}%%
flowchart LR
    U([User<br/>equipment engineer]):::ext
    TS([Tech support]):::ext
    subgraph HZ[High Zone · 1 serve 多 low]
        HA[High A · workflow / case 管理]:::ours
    end
    subgraph LZ[Low Zone · critical / 機台 communications]
        LA[Low A · 驗證與機台 domain service]:::ours
        CS[Constraint System<br/>下貨控制點]:::ddisp
        D[Dispatcher<br/>業務優先序來源]:::ddisp
        ES[Edge Server<br/>Low A↔機台中介]:::dedge
        M[機台]:::ext
    end
    U -->|建 case / trigger / 監看| HA
    TS -->|介入 OD-4| HA
    HA ==>|domain service API（比對）· 單向 high→low<br/>含 config-time 查詢| LA
    LA <-->|track-in 比對 / fetch local| ES
    ES <-->|機台協定| M
    HA -->|"註冊 constraint（OD-21 a，High A orchestrate）"| CS
    CS -->|"答「此 lot 解禁沒?」（Low A 答詢）"| LA
    HA -.->|"lookahead 查後續 lot（OD-23 b，High A 直連）"| D
    D -->|派送前詢問| CS
    style HZ fill:#FFFFFF,stroke:#16222C,stroke-width:2px,color:#16222C
    style LZ fill:#FFFFFF,stroke:#16222C,stroke-width:2px,color:#16222C
    classDef ours fill:#1565D8,stroke:#0B3C8C,stroke-width:2px,color:#fff
    classDef dedge fill:#1E8E55,stroke:#0F5C36,stroke-width:2px,color:#fff
    classDef ddisp fill:#E8821E,stroke:#9C5410,stroke-width:2px,color:#fff
    classDef ext fill:#FFFFFF,stroke:#9AA7B0,stroke-width:1px,color:#16222C,stroke-dasharray:4
```

**Container(L1):** 兩 zone 內部元件 + 跨區介面。Low A **至少兩部署**(同源比對 code):新建部署做預驗 + 答 constraint gate 查詢;既有 full-auto 部署做下貨 track-in、**不與 High A 溝通**;兩部署共用 edge / golden / Oracle。

```mermaid
%%{init: {"theme":"neutral", "themeVariables": {"background":"#FFFFFF"}}}%%
flowchart TB
    subgraph HIGH["High Zone（user-facing，1 serve 多 low）"]
        UI[User UI<br/>case / config / diagnosis view]:::ours
        CON[Conductor 服務<br/>workflow 編排 / fan-out 驅動]:::ours
        HAPI[High A Domain API 服務<br/>跨區 client：I1/I2 比對 + constraint 註冊/de-register · 冪等 · 重試]:::ours
        MDB[(MariaDB<br/>workflow 事實權威)]:::ours
        UI --- CON
        CON --- MDB
        CON -->|呼叫（編排時驅動跨區）| HAPI
    end

    subgraph LOW["Low Zone（critical，機台 communications）"]
        LAW[Low A · Domain Service<br/>新建部署：與 High A / constraint 溝通，預驗]:::ours
        LAF[Low A · Full-auto 部署<br/>既有：下貨 track-in，不與 High A 溝通]:::ours
        DIS[Dispatcher]:::ddisp
        CS[Constraint System]:::ddisp
        ES[Edge Server<br/>Low A↔機台唯一中介]:::dedge
        M[機台]:::ext
        GS[(Golden Storage<br/>cloud copy · Low A 持有)]:::ours
        ORA[(Oracle<br/>驗證事實權威 · 兩部署共用)]:::ours
        ES <--> M
        DIS -->|"可派 (機台, lot, recipes)?"| CS
        LAW <-->|fetch local| ES
        LAW --- GS
        LAW --- ORA
        CS -->|"此 lot 解禁沒?（答詢端 = Low A，讀 Oracle）"| LAW
        LAF <-->|track-in 比對 / fetch local| ES
        LAF --- GS
        LAF --- ORA
    end

    HAPI ==>|"I1 + I2：比對之跨區通道（本系統新增）"| LAW
    HAPI -->|"註冊 / de-register constraint（OD-21 a：High A orchestrate）"| CS
    CON -.->|"lookahead 查後續 lot（OD-23 b：High A 直連；⚠ down 期可得 A1）"| DIS
    style HIGH fill:#FFFFFF,stroke:#16222C,stroke-width:2px,color:#16222C
    style LOW fill:#FFFFFF,stroke:#16222C,stroke-width:2px,color:#16222C
    classDef ours fill:#1565D8,stroke:#0B3C8C,stroke-width:2px,color:#fff
    classDef dedge fill:#1E8E55,stroke:#0F5C36,stroke-width:2px,color:#fff
    classDef ddisp fill:#E8821E,stroke:#9C5410,stroke-width:2px,color:#fff
    classDef ext fill:#FFFFFF,stroke:#9AA7B0,stroke-width:1px,color:#16222C,stroke-dasharray:4
```

**High Zone 元件**

| Component | Storage / Tech | Responsibility |
|---|---|---|
| Conductor 服務 | workflow 引擎 | 4-step workflow 編排 · fan-out 驅動 · case 管理 |
| High A Domain API 服務 | 無狀態,可多 replica | Conductor 之跨區 client(封裝 I1/I2 比對 + constraint 註冊/de-register)· Idempotency + Retry |
| MariaDB | MariaDB(既有主從) | workflow / 進度 / audit 事實權威 |

**Low Zone 元件**

| Component | Storage / Tech | Responsibility |
|---|---|---|
| Low A · Domain Service(新建) | Oracle / golden(共用) | 預驗比對 · 結果寫 Oracle · 與 High A / constraint 溝通 |
| Low A · Full-auto(既有) | Oracle / golden(共用) | 下貨 track-in 即時比對 · 不與 High A 溝通 |
| Oracle | Oracle(驗證權威) | `(機台, recipe) × golden_version` 驗證結果權威(per-機台)· 兩部署共用 |
| Golden Storage | cloud(Low A 持有) | recipe 正本(比對基準) |
| Edge Server | 另部門 | Low A↔機台唯一中介 · fetch local · 通知 track-in |
| Dispatcher / Constraint System | 既有 | 派工 / 派送前詢問 constraint;by 機台 id 註冊、答 ok / hold |

---

## Interfaces & Boundaries

**Interface Catalog**（跨元件介面單一定義出處;`sync/async ⚠` 僅落在我方新加之跨區行為 I3a/I3b/I4)

| I# | 介面 | 端點 / 方向 | sync/async | 狀態 |
|---|---|---|---|---|
| I1 | compare command(觸發單-recipe 比對) | HAPI → Low A,high→low | async(202)·冪等 | 本系統自主 |
| I2 | status / progress pull | HAPI → Low A,high→low | pull(零 low→high 出站) | 本系統自主 |
| I3a | constraint 註冊 / de-register | HAPI → CS,high→low | ⚠ 待 CS team | 方向已定(OD-21 a) |
| I3b | constraint gate 查詢「此 lot 解禁沒?」 | CS → Low A,**low zone 內** | ⚠ 待 CS team | 答詢端 = Low A(讀 Oracle) |
| I4 | dispatcher lookahead | HAPI / Conductor → dispatcher,high→low | ⚠ 待 dispatcher owner | actor 已定(OD-23 b) |
| I5 | recipe 內容搬運(fetch local + track-in 重比,**永不碰 state**) | Low A ↔ edge ↔機台,low 內 | 既有 edge 協定(消費) | 既有 |
| I6 | 機台 state 控制(切 down/up + 讀回,**永不碰 edge**) | workflow 既有積木 →機台 | 既有積木(消費) | 既有 |

**互斥邊界(invariant 落地):** 機台 state 永不走 edge(I6);edge 只搬 recipe 內容、永不碰 state(I5)。C9 保證的是**方向**(無 low→high),非「單一 high→low 通道」—— gate 答詢(I3b)為 low zone 內、不出站,故不破 C9。

**跨區失敗行為:** High→Low 重試,持續失敗 → 流程無法發起,**不影響在跑的 low zone 把關**;Low→High **零出站**,high pull 失敗 → view stale,**不影響把關**。

---

## Design Decisions ｜條件性

> inline ledger:塑形當前架構的標準決策,一行 rationale。過 **ADR 三條件**(難逆轉 + 無脈絡會困惑 + 真有取捨)者另開 ADR 檔,本表只留**指針**、不複製深度脈絡。

| Decision | Rationale | →ADR |
|---|---|---|
| **Invariant 改寫**:「全驗完才 up」→「每 lot 執行前其相依 recipe 必 PASS」;up 僅代表開始接受派工,correctness 靠 per-lot gate | 把驗證 latency 藏進派工佇列,縮短 down-to-up;gate 補回安全 | →ADR-0002 |
| **把關環閉合於 low zone**(safety gate 零 high-zone 依賴) | 共用單點絕不允許拖垮 low 把關、且不應擋下貨(AC) | →ADR-0003 |
| **跨區嚴格單向 high→low、零 low→high 出站**(方向寫死於 topology) | 守住把關環自持;不靠自律 | →ADR-0003 |
| **Fail-open**:本系統元件不可用 → 視為「無此功能」、不擋下貨;地板是既有 track-in | 本系統是加速層非把關地板;寧退回地板,不可用故障擋貨違反 AC | →ADR-0004 |
| **golden_version case 級鎖版本(V0)** | 押在 A5(case 期間 golden 不發版)+ track-in 地板雙層;A5 證偽 → 退逐 recipe 鎖 | →ADR-0005 |
| Auto transition 僅 happy path,step 失敗 → halt(含 de-register constraint) | 「全自動」與「故障 fail-open」不打架:step 失敗是 halt(等人),非元件故障 | — |
| 既有 constraint 鏈不可用 → 同樣 fail-open(與上一致) | AC > G2:不得卡 lot | — |
| Constraint 註冊採 lease/TTL;本系統死 → 租約過期自動失效 | 落實 AC:本系統死,gate 須隨之解除;依賴 A8 | — |
| Step 4 明確終態(golden 全集全 PASS)→ 本系統退場、de-register、case done | 收掉「無終態 → constraint 永久掛 / 預驗永久跑」之洩漏 | — |
| constraint de-register 多層兜底(終態 / halt / lease / watchdog) | 任一異常路徑都不得讓 constraint 永久掛 | — |

---

## Open Questions / 未決 ｜條件性

> 一切未決同一紀律:**掛歸宿**。出口 = 無空歸宿(同 PRD G1)。歸宿分兩類 —— **⊙owner:X** = 外部前提(賭它,owner 證/退路);**→** = 我方未定之設計選擇(誰/何時決)。
> **觸發才長(預設不長):** 某外部前提是**承重-未驗**(賭它且未驗、若假則 invariant 破)→ 補 `破壞半徑/退路` 欄;owner 多到要索引 → 聚一張 by-owner 表。PM-FILECHK 兩者皆觸發(見 `-001` §1.5 + Appendix A),故 `-001` 看起來重 —— 那是觸發後的重,非模板預設。

| ID | 待決 | 歸宿 |
|---|---|---|
| A1/A2 | lookahead 夠深 / 派工順序穩(復歸期不被插單) | ⊙owner:dispatcher(A2 風險高) |
| A3 | PM 起至復歸完成 local+golden 凍結 | ⊙owner:製造流程 |
| A4 | constraint 未註冊預設放行 / 故障可 fail-open | ⊙owner:constraint(**AC 硬前提**) |
| A5 | case 期間 cloud golden 不發新版 | ⊙owner:golden 發版 |
| A6 | lot→recipe 相依清單可得性與來源 | ⊙owner:工程師先確認 |
| A7 | 預驗 recipe 清單與 track-in 比對集合同源一致 | ⊙owner:track-in(**silent 漏正確性,風險中高**) |
| A8 | constraint 提供 lease/TTL 自動失效 | ⊙owner:constraint(預判不支持 → 自建 watchdog) |
| OD-7 | golden/manifest 進 low zone 路徑 | →下一輪設計(決定把關環自持是否守得住) |
| OD-9 | 單檔比對機制(搬運 vs hash/manifest) | →下一輪設計(牽動每 recipe 成本曲線) |
| FR-5 | 三類 diff(MISSING/EXTRA)落地 | →先問 track-in owner,再拍 set vs recipe 層(另開一輪) |

> 外部前提(⊙owner)vs 我方選擇(→)由**歸宿欄**區分,不靠分節。invariants 的「守在哪」指 A4/A3 等,仍解析到此表。by-owner 視圖 = 篩 ⊙owner 列。

---

## Appendix A — PRD →Architecture 覆蓋

> ARCH 入口閘(必填):PRD 每條標 `→Architecture` 的 OD / 假設 / NFR-TBD,都須在此列出並指向本文件何處接住。**出口條件:無一懸空。**
> 本表**只索引、不複製** —— 細節以正文 / PRD 為唯一真相。接法三態:**✓接住** / **⊙降為外部假設**(掛 owner)/ **↑回退 PRD**(屬 what 不屬 how)。
> 可雙向讀:OD-first(覆蓋稽核)或按「落在」欄反查(某節被哪些 OD 釘住)。

| PRD OD | 內容(摘要) | 接法 | 落在 |
|---|---|---|---|
| OD-7 | golden/manifest 進 low zone 路徑 | ✓接住(open) | Open Questions / 未決 |
| OD-9 | 單檔比對機制 | ✓接住(open) | Open Questions / 未決 |
| OD-16 | constraint 接哪個 Low A 部署 | ✓接住 | System & Components |
| OD-21 | constraint 註冊端 = High A orchestrate | ✓接住(已定) | Design Decisions / Interfaces(I3a) |
| OD-23 | lookahead = High A 直連 dispatcher | ✓接住(已定) | Design Decisions / Interfaces(I4) |
| OD-11 | constraint 故障可否 fail-open | **⊙降為外部前提 A4** | Open Questions / 未決 |
| OD-13 | local/golden 凍結範圍 | **⊙降為外部前提 A3** | Open Questions / 未決 |

> **降級列(⊙)是本表的真價值** —— OD→假設 的重分類(OD-11→A4、OD-13→A3)只有在此一處可見;✓接住 列若覺重複,正是「正文不再帶 trace 欄」換來的集中稽核點。
