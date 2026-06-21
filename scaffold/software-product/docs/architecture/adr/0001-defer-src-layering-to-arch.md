# ADR-0001 — `src/` 內部分層延後至 ARCH 決定（scaffold 不預設架構）

| 欄位 | 值 |
|---|---|
| 狀態 | Accepted（scaffold 的預設立場;新 repo 在自己的 ARCH 階段可 supersede） |
| 日期 | <填> |
| 決策者 | Lead Architect |
| 性質 | scaffold 設計決定;落在 seed repo 即每個新 repo 的起手立場 |

> 這是 scaffold 隨附的**種子 ADR**:示範 ADR 格式,同時就是新 repo 第一天的架構立場——「先不選分層」。各新 repo 在階段 2 定案後,另開 ADR-0002+ 記錄實際選了什麼分層。

## Context / Problem

scaffold 原本第一天就在 `src/` 鋪了 hexagonal 五層(`domain / application / infrastructure / interfaces / shared`),全為空 `.gitkeep`。三個問題:

1. **與自身原則衝突**:STRUCTURE 原則 #2 寫明「結構反映現在有什麼,不是希望變成什麼」,並把 `grpc/` `k8s/` 列為「觸發才長」。五個空層正是「希望變成什麼」,且是它自己警告的「空殼讓人 / AI 誤判功能已存在」。
2. **層級錯位**:選不選某種分層是 how,屬階段 2 ARCH 的產物(該寫進 `docs/architecture/overview.md` + ADR)。階段 0 的 scaffold 預鋪分層,等於越權替階段 2 把架構拍掉。
3. **取向偏誤**:hexagonal / DDD 分層是產品後端 app 的慣例;對 data / infra / pipeline 類專案(loader、CronJob、batch),常見的是按 pipeline stage、按 job、或扁平 `src/<pkg>`。預設 hexagonal 把 scaffold 往 app 那邊拉,不合多數實際引力。

## Options Considered

- **A 維持原狀**:第一天鋪 hexagonal 五層。→ 三個問題照舊。
- **B 留 hexagonal 但標 opt-in 範例**:擺進變體區、註明非預設。→ scaffold 仍偏 app,與 data / infra 引力不合;且仍在階段 0 暗示一種架構。
- **C（採）`src/` 收成單一自我說明 `.gitkeep`,內部分層交 ARCH**。

## Decision

採 **C**。`src/` 第一天只放一個自我說明的 `.gitkeep`(講清「分層待 ARCH 定」),**不預鋪任何內部分層**。分層由階段 2 ARCH 於 `docs/architecture/overview.md` 拍板;定案後另開 ADR(本 repo 的 0002+)記錄選了什麼分層與理由。hexagonal / DDD / 扁平等皆為 ARCH 的可選結果,scaffold 不預判。

連動更新:`src/` 從「第一天就放(含五層)」改為「第一天放空殼、內部分層觸發才長」;STRUCTURE 結構樹、原則 #2、兩張對照表同步。

## Consequences / Trade-offs

- ＋ scaffold 回到「反映現在有什麼」,消除與原則 #2 的自相矛盾。
- ＋ 階段邊界乾淨:階段 0 不再替階段 2 決定 how。
- ＋ 對 data / infra / pipeline 類專案不再被 app 慣例綁架。
- － 新 repo 第一天 `src/` 是空的,要等 ARCH 才有分層骨架——可接受,因為這本就該由 ARCH 定。
- － 邊界判斷:`tests/`(unit + integration)暫保留為「第一天就放」,因近乎所有專案通用;若要更純淨,可比照本 ADR 一併延後(未納入本決策範圍,留待需要時另議)。

## Status Notes

本 ADR 為 scaffold 層決定。對 kit 而言,它同時是「scaffold 不預設架構分層」這條規則的記錄;對新 repo 而言,它是繼承來的起手立場,可在該 repo 的 ARCH 階段被 ADR-0002+ supersede(並標本條為 superseded)。
