# 晴隙 Mist 開發進度

正式需求原文見 [Requirements.md](Requirements.md)。從空目錄新建，個人使用。後續指示優先，通用 Phone 預覽可接受，四個分頁只取材第一支錄影的操作方式。另兩支只參考星軌和雲景。API 金鑰在 App 內輸入。

|階段|實作與現況|待辦|
|---|---|---|
|設計|三套 SwiftUI 首頁／UV 草稿。採光影、時間線，主分頁自繪。|實機測對比、效能和材質。|
|日常|離線八情境，定位、收藏、當地時間、逐時、七日、12 指標、觀測與備援、Keychain。|用本人金鑰驗證目前 CWA 及 AQX 回應，測拒絕定位。|
|短時|C 解碼、運動估計、時效檢核、雨量校正、MapKit、ECMWF 匯入、回測工具。|不同天氣及測站真值校準、外島、行動網路成本。|
|生活|裝置端模型選擇適用建議、規則問答、通知、動態島與鎖定畫面。|驗證真機權限、啟用、逾時、背景過期與字級。|
|交付|同源 SwiftUI 子集可互動，提供 Xcode 專案和測試。|在 Mac 上依 README 跑正式 Scheme。|

雲端是 Linux，無 Apple SDK、Xcode、CoreSimulator、簽章，無指定機型。SwiftUI 預覽的通過範圍見 [Validation.md](Validation.md)。原生測試改由 GitHub 的 macOS 執行環境進行。依後續指示遷移至 GitHub。未上架、未配置付費服務。

## 12/30 · 原生建置與跨指標選時

[首次 GitHub Actions 建置](https://github.com/voidexpansex/iOS-App/actions/runs/52639719249) 確認 macOS 執行環境可啟動 Xcode 26.6 及指定模擬器。首頁警特報字串超出 Swift 型別檢查時間，已拆開資訊區與日期格式化。詳情新增指標切換列，可保留 17 時並直接切換紫外線、能見度及氣壓。已補原生 UI 測試、離線情境截圖與大字體驗收入口。追蹤 [最新測試](https://github.com/voidexpansex/iOS-App/actions/workflows/ios.yml)。

## 12/30 · 雷達回測與預覽驗收

- 修正三種方法可比樣本數不一的問題，現在同時顯示各自有效樣本與三法共同樣本。缺幀、無法起報均列入排除。新增四項回歸測試，[21 項測試](EngineTests.txt) 通過，[兩次回放](Backtest.txt) 結果一致。資料來自一段歷史回波，無法代替雨量站驗證。
- 通用 Phone 互動預覽完成「17 時 → 全部指標 → 紫外線 → 能見度 → 氣壓 → 現在」，重啟後再次選時成功。

## 12/30 · 時段與資料來源

氣象署 3 小時和 12 小時預報重疊時，先列有效且較短的區間。保留逐時模式值與官方原始時段。空品依實際發布時刻顯示，保留同地點觀測歷史，停止採用滿 24 小時的逐時快取。切換日期後提問可用「下午五點半」，明確指定「今天」或「現在」會依實際資料時間回答。新增日期切換、地點、雷達比較、AQI 時效與區間預報測試。執行結果以 [iOS 測試紀錄](https://github.com/voidexpansex/iOS-App/actions/workflows/ios.yml) 為準。

## 12/30 · 持續整合

[Linux 測試](https://github.com/voidexpansex/iOS-App/actions/runs/52641837571) 通過。Swift 6.4.3 核對 1,440 個分鐘時刻、中文提問、區間及快取。C 核心和資料的 21 項檢查通過，雷達回放報表逐位元相符。正式環境的通用預覽完成重啟與問答。另可追蹤 [iOS 26.5](https://github.com/voidexpansex/iOS-App/actions/runs/52641355942) 及 [iOS 26.2](https://github.com/voidexpansex/iOS-App/actions/runs/52641557869) 的 iPhone 17 Pro Max 測試。原生結果與 Linux 驗證分開記錄。
