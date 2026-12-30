# 專案交接

需求基準是 [開發文件](Docs/Requirements.md)，歷次修訂如下。

- 目標是個人用台灣天氣 App，使用者接受目前雲端無 Xcode 或指定機型。通用 Phone 畫布執行共用 SwiftUI 子集。指定原生驗收機型仍為 iPhone 17 Pro Max。
- 第一支錄影只參考 Claude 導航的圖示、浮標與滑動。後兩支只看星軌、光影與多層雲。參考圖用於捲動邊緣和系統材質。一般按鈕使用 SDK，底欄自行繪製。偏好擬真天氣和 Apple 語意配色。
- 兩組 API 金鑰由使用者在原生 App 內設定。公開內容去識別，私人備份分開保存。原雲端環境保留。

## 工程入口

MistApp → Main 的 MistView，共用 time、offset 和 data。Panels 管設定、地點與問答，Trends 管逐日與指標。Navigation 是自繪底欄。Landscape 使用 Engine/Sky.metal，預覽採 SwiftUI Path。Device 協調請求，Providers 處理來源，RadarArchive 呼叫 Engine/MistRadar.c，NativeMap 顯示圖層。Signals 和 Widgets 管即時動態。Intelligence 從程式先算好的文字選取建議。

目前共用預覽已編譯，C 核心和資料測試已執行。Xcode 驗收狀態記錄在 [開發進度](Docs/Progress.md)，GitHub Actions 的 iOS 測試和 Linux 資料測試分開執行。從 [驗證表](Docs/Validation.md) 和 [優先順序](ROADMAP.md) 接手。避免讓多個工具同時寫 project.pbxproj。
