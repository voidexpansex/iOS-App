# Codex 協作指引

先讀 HANDOFF.md、Docs/Requirements.md、ROADMAP.md。檢查目前分支、差異與索引，保留其他人的工作。用台灣繁體中文交付。

- 共用資料在 Sources/Mist，Apple 專用程式以 os(iOS) 保護。勿用 WebView 重做畫面。修改 App 檔案列表須同步 Tools/project.py 與共用 Scheme。
- 維持相同城市、相同有效時間的資料契約。模式值、測站觀測、雷達推估與模擬分開。任何缺值都要保留缺值。
- 修改雷達先重跑 ENVIRONMENT.md 的測試與歷史回放，逐項更新 Docs/Validation.md。原生結果須附機型、SDK、指令。
- 公開庫不含個資、錄影、私鑰或原始授權回應。提交前檢查 Git 姓名和 noreply 信箱，執行 python3 Tools/audit.py INDEX 並人工核對差異。勿將私人歷史合併到公開庫。
- 與 Claude Code、Antigravity 共用前，記錄更動和未驗證項目。禁止覆寫其他人的提交。
