# 視覺與操作

Design/Directions.swift 有三套原生研究，點擊可切換首頁和 UV 詳情。

|方向|辨識度與密度|拇指操作與易讀性|成本與耐看度|
|---|---|---|---|
|天空光影|地景有辨識度，密度中|大數字易讀，操作置下方|渲染昂貴，低動態時保留景深|
|曲線優先|密度高，數字容易比較|選時便利，掃讀需要看軸|成本低，長期適合詳情|
|雷達優先|空間辨識強，資訊多|雙手縮放，容易遮擋讀數|圖層耗資源，集中在地圖頁|

主畫面採第一案，結合第二案的雨勢時間線與第三案的地圖入口。主區 20–22 點邊距，溫度使用大字輕字重，警特報在建議前。雨勢保留數值、單位和時間。原生背景以雲層雜訊、光照、雨滴折射、能見度、月相和換時星軌呈現。低耗電、過熱、減少動態時停播。

## 實際參考

- UI UX Pro Max 的 SwiftUI 指引用於資訊次序和觸控尺寸。Design Taste Frontend 2.5.1 用於留白與字級節奏。[Anti-AI Design](https://github.com/huyhoangnhh98/anti-ai-design) 用於刪減重複卡片。
- [SwiftUI Expert](https://github.com/AvdLee/SwiftUI-Agent-Skill) 用於狀態拆分與玻璃材質。[SwiftUI Pro](https://github.com/twostraws/SwiftUI-Agent-Skill) 用於輔助操作與效能檢查。[Swift Charts](https://github.com/dpearson2699/swift-ios-skills) 用於圖表選時。
- [iOS Color and Materials](https://github.com/jpoindexter/ios-skills) 和 [Apple HIG](https://developer.apple.com/design/human-interface-guidelines/color) 用於 label、systemBackground、對比與動態配色。深海色與金色是自訂色。底部以 regularMaterial 漸隱，設定採清晰邊緣，內容採柔化邊緣。未使用 Apple 內部資產。
- Apple Design Awards 的 Moonlitt、Apple 天氣支援文件、CARROT 和 RainViewer 提供時間敘事、首屏密度和雷達播放參考。動效採 Apple HIG。外部技能以閱讀為主，未執行第三方安裝腳本。

## 天空的時間和風向

依選定的台灣地點與分鐘計算日月高度角，用東西方向分量把弧線投影到讀數右側。這是構圖用的縮放，無法用來定位星體。月亮落至地平線下時淡出。估算未校正山形遮蔽、月球視差與瞬間大氣折射。以正北為畫面朝向，東風吹向畫面左側，西風相反。近地觀測無法代表各層實際風向，兩層雲採不同漂移速率作視覺模擬。Metal 版依低角度散射、光源方向與雲厚著色，山坡加入移動雲影。通用預覽只呈現靜態分層與選時變化，無法驗收 Metal 動態。
