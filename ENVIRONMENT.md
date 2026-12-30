# 建置環境

原生目標為 Swift 5 語言模式、iOS 26、Xcode 26、iPhone。SwiftUI、Charts、MapKit、Core Location、Foundation Models、ActivityKit、WidgetKit、UserNotifications、Security、Metal 均用 SDK。無需第三方 iOS 套件。專案已提交，可直接開啟。Tools/project.py 用 Python 標準庫重建專案與 plist，會覆蓋生成檔，先保存手動變更。

```sh
xcodebuild -list -project Mist.xcodeproj
bash Tools/ios-test.sh
```

腳本從目前選用的 Xcode 尋找 iOS 26 的 iPhone 17 Pro Max，找不到時停止。啟動參數 `-mist-demo` 跳過已儲存地點的自動更新。GitHub Actions 使用公開儲存庫的標準執行環境，僅需程式碼讀取權限。自動流程用 macOS 26 的標準 Intel 執行器與 Xcode 26.6，手動相容性流程用 macOS 15 的標準 Intel 執行器與 Xcode 26.3。只匯出 UI 測試指定的模擬情境 PNG 圖片，保留一天。不可用實際定位、私人收藏或金鑰建立測試。

## 共用資料層

有 Swift 工具鏈的 Mac 或 Linux 可直接編譯下列檢查，不需要 Xcode 專案。它逐分鐘比對一天中 1,440 個時刻，並核對中文問答、快取、觀測、八個情境、日月高度及東西風。僅涵蓋共用模型。

```sh
swiftc -swift-version 5 Sources/Mist/{Advice,Astronomy,Demo,Weather}.swift Tools/TimelineChecks.swift -o /tmp/mist-timeline
/tmp/mist-timeline
```

## 雷達與歷史回放

雲端 Linux 可執行以下測試，需 C11 編譯器、Python 3.12 與 NumPy。測試會暫時編譯同一個 C 核心。

```sh
python3 -m venv .venv
. .venv/bin/activate
python3 -m pip install numpy==2.3.5
python3 -m unittest discover -s Tools -p 'test_*.py' -v
python3 Tools/backtest.py Samples/CWA-20261229.npz
```

另備 curl 與 Python eccodes，執行 python3 Tools/ecmwf.py YYYYMMDDHH /tmp/ifs.json。時間填近期已發布的 UTC 00 或 12 起報，預設 84 小時。舊起報可能已離線。將輸出放到「檔案」後在 App 設定匯入。歷史回放可用 python3 Tools/backtest.py /tmp/event.npz --xml /path/to/event/*.xml，XML 需為同規格的氣象署連續格網。
