# 資料、授權與限制

各來源轉為 Unix 分鐘，顯示台灣時間。區間含開始不含結束。缺值用破折號，過期移除近時推估。模擬八情境固定於 2026 年 6 月，夜間為 6 月 21 日。Samples 中的外部資料保留原有時間。

|來源|欄位與用途|處理|
|---|---|---|
|[Open-Meteo](https://open-meteo.com/en/docs) Best Match|temperature_2m、apparent_temperature、dew_point_2m °C，relative_humidity_2m %，pressure_msl hPa，visibility m，uv_index，weather_code|逐時主曲線，能見度換 km。昨日同時段也屬模式。OpenMeteo.json 為彰化市附近查詢樣本|
|同上|precipitation mm、precipitation_probability %、wind_speed_10m、wind_gusts_10m km/h、wind_direction_10m °、cloud_cover 與 low、mid、high %|前一小時雨量及機率對齊時段起點。免費端點限非商業使用，每日 10,000、每小時 5,000、每分鐘 600 次，以官網為準|
|[中央氣象署](https://opendata.cwa.gov.tw/)|O-A0003-001 氣溫、O-A0002-001 過去十分鐘雨量、W-C0033-001 警特報、F-D0047 鄉鎮預報|需金鑰。分列測站、時間及原始機率區間，警報優先。官方預報目前只接區間機率|
|[QPESUMS](https://data.gov.tw/dataset/76629)|O-A0059-001 XML 反射率 dBZ|歷史目錄及產品 URL。個人歷史權限、配額依帳號。CWA-20261229.npz 為裁切回波|
|[環境部](https://data.moenv.gov.tw/dataset/detail/AQX_P_432)|AQI、主要污染物、PM2.5、PM10 μg/m³、O₃、NO₂、SO₂ ppb、CO ppm|需金鑰，僅觀測，未取得預報|
|[ECMWF Open Data](https://www.ecmwf.int/en/forecasts/datasets/open-data)|IFS tp 累積 m|2026-12-29 00 UTC，差分除以三小時，25×25 台灣區域，28 段。匯入後與同時間雷達比較，屬區間平均|
|本機天文與模型|太陽高度、月相、升落時間、建議|近似天文，未計地形。裝置模型只從已計算的文字選擇建議，問題由規則解析|

台灣政府資料採[政府資料開放授權條款第 1 版](https://data.gov.tw/license)。Open-Meteo、ECMWF 資料依 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 標示，以上處理由 Mist 執行。使用前依各服務最新條款及帳號額度核對。未啟用付費或持續推播服務。

## 雷達

實測 XML 為 TWD67，西南角 115°E、18°N，921×881，間隔 0.0125°，先西向東再南向北。解碼器讀檔頭，排除 -99、-999，使用近似平移校正 WGS84。近期 6–12 幀依觀測時序估計，發布與有效時間分開。延遲超過 20 分或相鄰幀差超過 25 分時停止。局部區塊匹配，回溯上游並更新速度，限制增強衰減。地圖使用所選城市附近向量，點選另算。Z = 200 R^1.6，15 dBZ 以下設零，55 以上截斷。雨量站校正考慮時間、距離和高程，缺高程時不校正。以 0.3 mm/h 連續 3 分判開始，低於七成門檻 4 分判停。門檻、時間窗和分歧程度均待校準。

圖層使用 Canvas 和 CPU，暫無 Accelerate 效益資料。前景重新取得資料，本地通知僅排到有效期。穩定背景通知需要另建授權資料擷取、格網快取與 APNs 服務，涉及運算、流量、簽章、位置隱私和維運費用。

## 時效處理

有效且完整的一小時雷達摘要先顯示。無完整推估時優先取氣象署鄉鎮預報的有效區間，3 小時優先於 12 小時，再退回逐時模式。各區間保留整段的機率，逐時圖表不拆分官方機率。空品僅顯示所選時間已發布、90 分鐘內的最新觀測，逐時格按整點核對，未來一律留空。僅採用同一地點、過去 24 小時內的快取。官方端點仍須以個人帳號驗證。
