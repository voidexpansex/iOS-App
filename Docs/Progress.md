# 晴隙 Mist 開發進度

## 真機版 IPA · 1.0

[原生重測](https://github.com/voidexpansex/iOS-App/actions/runs/52665139666) 在 iPhone 17 Pro Max 模擬器執行 bash Tools/ios-test.sh，11 項單元和 6 項介面測試皆通過。

[真機 Release 建置](https://github.com/voidexpansex/iOS-App/actions/runs/52718698653) 採 Xcode 26.6、iPhoneOS 26.5 SDK，最低 iOS 26.0。可於 Actions 手動執行 Mist unsigned IPA，完整指令見 [ipa.yml](../.github/workflows/ipa.yml)。已下載驗證主程式與 MistRain 都是 arm64 iOS，含 Metal 程式庫。未簽章，安裝前需簽署主程式和擴充套件，尚未真機實測。

本次 IPA SHA-256 為 `d45276fc46c93f424f960d038981e8d2723a671603d490b8708016f6b8b49c3d`。

## 第一版試用 · v1.0.0-preview.1

[下載專案](https://github.com/voidexpansex/iOS-App/releases/tag/v1.0.0-preview.1) · [操作方式](../README.md) · [驗證範圍](Validation.md)

從彰化市的固定雨帶開始，點雨勢摘要查看分鐘圖，選 17 時後切換三個指標，再到設定選擇夜間並切過午夜。展示資料可離線操作。個人金鑰僅在原生 App 設定中輸入。此版未提供 IPA 或 TestFlight。

[候選版修正](https://github.com/voidexpansex/iOS-App/commit/3c554ad99c92820b61fe6773256e5a41fe29c16b) 拆出首頁預報的有效時間與雷達區塊，解決過長的 SwiftUI 表達式。通用預覽的選時、雨量區間、連續切換、重啟及問答已重測。原生測試紀錄分為 [iOS 26.5](https://github.com/voidexpansex/iOS-App/actions/runs/52662312234) 與 [iOS 26.2](https://github.com/voidexpansex/iOS-App/actions/runs/52662310715)。

### 試用版後續修正

原生 iPhone 17 Pro Max 模擬器已成功建置並啟動，11 項單元測試通過。介面測試初次 2 項通過、4 項失敗。已擴大情境與詳情列的觸控範圍，原始發布標籤保留不變。[取得修正版](https://github.com/voidexpansex/iOS-App/archive/refs/heads/main.zip) · [原生重測](https://github.com/voidexpansex/iOS-App/actions/runs/52665139666)

## 專案範圍

正式需求原文見 [Requirements.md](Requirements.md)。從空目錄新建，個人使用。後續指示優先，通用 Phone 預覽可接受，四個分頁只取材第一支錄影的操作方式。另兩支只參考星軌和雲景。API 金鑰在 App 內輸入。

|階段|實作與現況|待辦|
|---|---|---|
|設計|三套 SwiftUI 首頁／UV 草稿。採光影、時間線，主分頁自繪。|實機測對比、效能和材質。|
|日常|離線八情境，定位、收藏、當地時間、逐時、七日、12 指標、觀測與備援、Keychain。|用本人金鑰驗證目前 CWA 及 AQX 回應，測拒絕定位。|
|短時|C 解碼、運動估計、時效檢核、雨量校正、MapKit、ECMWF 匯入、回測工具。|不同天氣及測站真值校準、外島、行動網路成本。|
|生活|裝置端模型選擇適用建議、規則問答、通知、動態島與鎖定畫面。|驗證真機權限、啟用、逾時、背景過期與字級。|
|交付|同源 SwiftUI 子集可互動，提供 Xcode 專案和測試。|在 Mac 上依 README 跑正式 Scheme。|

雲端是 Linux，無 Apple SDK、Xcode、CoreSimulator、簽章，無指定機型。SwiftUI 預覽的通過範圍見 [Validation.md](Validation.md)。原生測試改由 GitHub 的 macOS 執行環境進行。依後續指示遷移至 GitHub。未上架、未配置付費服務。

## 12/30 · 天空、月落與風向

[程式版本 f18c34f](https://github.com/voidexpansex/iOS-App/commit/f18c34f298325b05bc5db0565859fddb2e6a5849) 已依地點與所選分鐘估算太陽、月亮高度及東西向位置。東西風會反向改變雨線斜率與兩層雲的移動方向。原生 Metal 加入低角度光散射和山坡雲影。見 [設計原理與限制](Design.md)。

|驗證項目|結果與證據|
|---|---|
|共用 Swift、C 核心、歷史資料|[測試通過](https://github.com/voidexpansex/iOS-App/actions/runs/52642395492)。含日月高度、風向、一天 1,440 分鐘、21 項資料檢查及歷史回放結果比對。|
|通用 Phone 預覽|重啟後已操作晴熱、持續降雨、夜間與跨日。6/21 23:30 為 24°，月亮在地平線上方。6/22 00:00 為 25°，月亮淡出。17 時切換三個指標及回到現在均通過。|
|iPhone 17 Pro Max|[本版原生建置與測試](https://github.com/voidexpansex/iOS-App/actions/runs/52642395539) 已送出，記錄時仍等待執行。Metal 實際動態、效能和原生畫面須另行核對。|

## 12/30 · 原生建置與跨指標選時

[首次 GitHub Actions 建置](https://github.com/voidexpansex/iOS-App/actions/runs/52639719249) 確認 macOS 執行環境可啟動 Xcode 26.6 及指定模擬器。首頁警特報字串超出 Swift 型別檢查時間，已拆開資訊區與日期格式化。詳情新增指標切換列，可保留 17 時並直接切換紫外線、能見度及氣壓。已補原生 UI 測試、離線情境截圖與大字體驗收入口。追蹤 [最新測試](https://github.com/voidexpansex/iOS-App/actions/workflows/ios.yml)。

## 12/30 · 雷達回測與預覽驗收

- 修正三種方法可比樣本數不一的問題，現在同時顯示各自有效樣本與三法共同樣本。缺幀、無法起報均列入排除。新增四項回歸測試，[21 項測試](EngineTests.txt) 通過，[兩次回放](Backtest.txt) 結果一致。資料來自一段歷史回波，無法代替雨量站驗證。
- 通用 Phone 互動預覽完成「17 時 → 全部指標 → 紫外線 → 能見度 → 氣壓 → 現在」，重啟後再次選時成功。

## 12/30 · 時段與資料來源

氣象署 3 小時和 12 小時預報重疊時，先列有效且較短的區間。保留逐時模式值與官方原始時段。空品依實際發布時刻顯示，保留同地點觀測歷史，停止採用滿 24 小時的逐時快取。切換日期後提問可用「下午五點半」，明確指定「今天」或「現在」會依實際資料時間回答。新增日期切換、地點、雷達比較、AQI 時效與區間預報測試。執行結果以 [iOS 測試紀錄](https://github.com/voidexpansex/iOS-App/actions/workflows/ios.yml) 為準。

## 12/30 · 持續整合

[Linux 測試](https://github.com/voidexpansex/iOS-App/actions/runs/52641837571) 通過。Swift 6.4.3 核對 1,440 個分鐘時刻、中文提問、區間及快取。C 核心和資料的 21 項檢查通過，雷達回放報表逐位元相符。正式環境的通用預覽完成重啟與問答。另可追蹤 [iOS 26.5](https://github.com/voidexpansex/iOS-App/actions/runs/52641355942) 及 [iOS 26.2](https://github.com/voidexpansex/iOS-App/actions/runs/52641557869) 的 iPhone 17 Pro Max 測試。原生結果與 Linux 驗證分開記錄。

## 12/30 · 原生測試排程

GitHub 回報 [ARM 主機容量不足](https://github.com/voidexpansex/iOS-App/actions/runs/52641355942)，該次未執行任何測試。自動測試改用標準 macOS 26 Intel 執行器，沿用 Xcode 26.6、iOS 26.5 模擬器、iPhone 17 Pro Max 及同一條測試指令。追蹤 [目前的建置](https://github.com/voidexpansex/iOS-App/actions/workflows/ios.yml)。

## 12/30 · Xcode 與雷達詳情

1. 兩個 Intel 執行環境起初缺少可用的 Metal 編譯器。CI 會先以 Xcode 準備官方元件，僅在失敗時另標示靜態天空。Xcode 26.3 和 26.6 重試時都已走 Metal 建置路徑。
2. 修正 Xcode 指出的雷達比較與降雨詳情型別檢查逾時。以明確的 Float 門檻逐分鐘比較，新增缺值、剛好達標與最大範圍驗證。將各指標的 SwiftUI 區塊及雨量計算分離。
3. 共用預覽重新驗證峰值、累積量、起停區間及跨指標選時。[驗證紀錄](Validation.md) 有數值和步驟。[程式版本](https://github.com/voidexpansex/iOS-App/commit/4b0149f5f5139a25e564d2479d24b517e1854ed7) 對應的原生工作為 [26.2](https://github.com/voidexpansex/iOS-App/actions/runs/52645752523) 與 [26.5](https://github.com/voidexpansex/iOS-App/actions/runs/52645751847)。
