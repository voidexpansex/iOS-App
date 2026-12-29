# 晴隙 Mist

台灣繁體中文的 iPhone 天氣 App。以彰化市示範，首頁把體感、雨帶起停和出門建議放在一起。正在開發，尚未通過 Apple SDK 建置與實機驗收。

## 開始操作

在 macOS 安裝 Xcode 26 與 iOS 26 模擬器，執行下列指令。

```sh
git clone https://github.com/voidexpansex/iOS-App.git
cd iOS-App
open Mist.xcodeproj
```

選 Mist Scheme 與 iPhone 17 Pro Max，按 ⌘R。或打開 Sources/Mist/MistApp.swift 的 Canvas，啟用 Live 模式。真機需在 App 和 MistRain 設定同一簽章團隊及有效且具前綴關係的 Bundle ID。

1. 初次開啟固定模擬資料。點城市可搜尋與收藏。點 17 時再點「全部指標」進入紫外線，按「現在」還原。
2. 在底部四圖示之間橫拖。進入雷達開啟左右比較，拖曳分界與時間軸。點問答可查放學帶傘。
3. 設定可切換八個情境，夜間從 23:30 跨日。預覽畫布的七日和指標需向下捲動並展開。

## 連線與權限

原生 App 的設定 → API 金鑰與來源，分別輸入[氣象署](https://opendata.cwa.gov.tw/)及[環境部](https://data.moenv.gov.tw/)個人金鑰，點驗證儲存。只存裝置鑰匙圈，可在原處移除。點「切換即時資料」，無金鑰仍可用 Open-Meteo。首次載入雷達可能超過 100 MB，建議 Wi-Fi。地點頁點「使用目前位置」才請求定位，拒絕後可手動選擇。

在設定指定追蹤地點、時間與雨勢門檻，開啟通知並授權。只有即時模式正在查看追蹤地點、預報有效時才更新通知與即時動態。模擬不推播。裝置模型不可用時自動顯示規則摘要。

詳見 [環境與測試](ENVIRONMENT.md)、[交接](HANDOFF.md)、[設計](Docs/Design.md)、[資料和授權](Docs/Data.md)、[驗證](Docs/Validation.md)、[後續工作](ROADMAP.md)。

