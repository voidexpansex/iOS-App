import Foundation

// All times are absolute Unix minutes. Buckets contain half-open intervals.
struct Place: Codable, Equatable, Hashable {
    var name: String
    var county: String
    var lat: Double
    var lon: Double
    var district = ""
    var id: String { "\(lat)/\(lon)" }
    static let cities = [
        Place(name:"彰化市", county:"彰化縣", lat:24.0809, lon:120.542),
        Place(name:"臺中市", county:"臺中市", lat:24.146, lon:120.68, district:"中區"),
        Place(name:"臺北市", county:"臺北市", lat:25.034, lon:121.565, district:"信義區"),
        Place(name:"高雄市", county:"高雄市", lat:22.63, lon:120.302, district:"新興區"),
        Place(name:"臺南市", county:"臺南市", lat:22.995, lon:120.201, district:"中西區"),
        Place(name:"花蓮市", county:"花蓮縣", lat:23.976, lon:121.603),
        Place(name:"宜蘭市", county:"宜蘭縣", lat:24.75, lon:121.75),
        Place(name:"鹿港鎮", county:"彰化縣", lat:24.056, lon:120.435),
        Place(name:"員林市", county:"彰化縣", lat:23.96, lon:120.57),
        Place(name:"新竹市", county:"新竹市", lat:24.805, lon:120.97, district:"東區"),
        Place(name:"恆春鎮", county:"屏東縣", lat:22.003, lon:120.746),
        Place(name:"阿里山鄉", county:"嘉義縣", lat:23.47, lon:120.81)
    ]
}
enum TW {
    static func midnight(_ t:Int) -> Int { t - (t+480)%1440 }
    static func hour(_ t:Int) -> Int { (t/60+8)%24 }
    static func two(_ i:Int) -> String { i < 10 ? "0\(i)" : "\(i)" }
    static func time(_ t:Int, _ am:Bool = false) -> String {
        let h = hour(t)
        return (am ? (h < 12 ? "上午" : "下午") + String((h+11)%12+1) : two(h)) + ":" + two(t%60)
    }
    static func week(_ t:Int) -> String { ["日","一","二","三","四","五","六"][((t+480)/1440+4)%7] }
    static func date(_ t:Int) -> String {
        var d = (t+480)/1440
        var y = 1970
        func leap(_ n:Int) -> Bool { n%4==0 && (n%100 != 0 || n%400==0) }
        while d >= (leap(y) ? 366 : 365) { d -= leap(y) ? 366 : 365; y += 1 }
        let days = [31,leap(y) ? 29:28,31,30,31,30,31,31,30,31,30,31]
        var m = 0
        while d >= days[m] { d -= days[m]; m += 1 }
        return "\(m+1)/\(d+1)"
    }
}
enum Metric:Int, CaseIterable, Codable {
    case temp, feel, rain, uv, visibility, pressure, humidity, dew, wind, cloud, aqi, sun
    var title:String { ["氣溫","體感","降雨","紫外線","能見度","海平面氣壓","相對濕度","露點","風速","雲量","空氣品質","日照與月相"][rawValue] }
    var icon:String { ["thermometer.medium","figure.walk","cloud.rain","sun.max","eye","gauge.medium","humidity","drop","wind","cloud","aqi.medium","sun.horizon"][rawValue] }
    var unit:String { ["°","°"," mm",""," km"," hPa","%","°"," km/h","%"," AQI","°"][rawValue] }
    var explanation:String { [
        "看早晚溫差，回家時轉涼就多帶一層。","風、濕度和日照會改變體感，選衣服時可優先看這一條。",
        "雨量是時段累積，機率是發生的可能性。雷達強度另以 mm/h 表示。","指數達 3 宜防曬，達 8 盡量移到陰影下。",
        "霧、雨和懸浮微粒都會縮短視距，低於 2 公里請放慢車速。","氣壓已換算到海平面。快速下降可能伴隨天氣變化，請搭配雷達判讀。",
        "相對濕度越高，汗水越不易蒸發。","露點高於 22° 時容易感到黏膩，運動時多補水。",
        "風向表示風吹來的方向。過橋、騎車也要留意陣風。","總雲量是天空被雲遮住的比例，分層雲量可能重疊。",
        "台灣 AQI 超過 100，敏感族群宜減少戶外劇烈活動。","太陽高度接近 0° 是晨昏。天文計算未考慮山脈遮蔽。"][rawValue] }
}
func num(_ v:Double?, precise:Bool = false) -> String {
    guard let v, v.isFinite else { return "—" }
    if !precise { return String(Int(v.rounded())) }
    let n = Int((abs(v)*10).rounded())
    return (v < 0 ? "−" : "") + "\(n/10).\(n%10)"
}
struct Preferences:Codable, Equatable {
    var twelve = false, fahrenheit = false, motion = true, intelligence = true
    var warmth = 1, depart = 7, returnAt = 17
    var favorites = Array(Place.cities.prefix(3))
    var notify = false, activity = false, lead = 20, threshold = 0.5, quietStart = 22, quietEnd = 6
    var notifyStart = true, notifyEnd = true, notifyStrong = true
    var watch = Place.cities[0]
    func value(_ v:Double?,_ m:Metric) -> String {
        guard let v else { return "—" }
        if fahrenheit && [.temp,.feel,.dew].contains(m) { return num(v*1.8+32)+"°F" }
        return num(v,precise:m == .rain)+m.unit
    }
}
struct Hour:Codable, Equatable {
    var start:Int
    var values:[Double?]
    var chance:Double?, gust:Double?, direction:Double?, low:Double?, middle:Double?, high:Double?
    var code:Int?
    subscript(_ metric:Metric) -> Double? { values[metric.rawValue] }
    var symbol:String {
        if (code ?? 0)>=95 {return "cloud.bolt.rain.fill"}
        if (code ?? 0)>=50 {return "cloud.rain.fill"}
        if (self[.sun] ?? 0)<0 {return (self[.cloud] ?? 0)>50 ? "cloud.moon.fill":"moon.fill"}
        return (self[.cloud] ?? 0)>65 ? "cloud.fill":"sun.max.fill"
    }
    var sky:String {
        guard let c = code else { return "暫無資料" }
        if c >= 95 { return "雷陣雨" }
        if c >= 80 { return "短暫陣雨" }
        if c >= 60 { return "有雨" }
        if c >= 50 { return "毛毛雨" }
        if c >= 45 { return "有霧" }
        return ["晴朗","晴時多雲","多雲","陰天"][min(3,max(0,c))]
    }
}
struct Report:Codable, Equatable {
    var source:String, label:String, text:String
    var start:Int, end:Int
    var issued:Int?
    var link:String?
    var coordinate:Place?
    var reading:Double?
    func valid(_ t:Int) -> Bool { t >= start && t < end }
}
struct RainSeries:Codable, Equatable {
    var observed:Int, base:Int
    var rates:[Double?]
    var spread:Int
    var confidence:String
    func rate(_ t:Int) -> Double? {
        let i = t-base
        return rates.indices.contains(i) ? rates[i] : nil
    }
    func complete(from t:Int)->Bool { (0...60).allSatisfy{rate(t+$0) != nil} }
    func events(from t:Int, threshold:Double = 0.3) -> [(Int,Int?)] {
        var result:[(Int,Int?)] = []
        var start:Int?, wet = 0, dry = 0
        for i in 0...60 {
            guard let r = rate(t+i) else { break }
            wet = r >= threshold ? wet+1 : 0
            dry = r < threshold*0.7 ? dry+1 : 0
            if start == nil && wet >= 3 { start = i-2 }
            if let s = start, dry >= 4 { result.append((s,i-3)); start = nil }
        }
        if let s = start { result.append((s,nil)) }
        return result
    }
    func summary(_ t:Int) -> String {
        guard (0...60).allSatisfy({rate(t+$0) != nil}) else { return "雷達資料不足，無法推估整小時" }
        let e = events(from:t)
        guard let first = e.first else { return "未來一小時未見明顯雨帶" }
        if first.0 == 0 {
            if let stop = first.1 { return "約 \(max(1,stop-spread))–\(stop+spread) 分鐘後雨停" }
            return "雨勢可能持續至少一小時"
        }
        return "約 \(max(1,first.0-spread))–\(first.0+spread) 分鐘後有雨"
    }
}
struct Weather:Codable {
    var city:Place, now:Int, fetched:Int, scenario:Int
    var hours:[Hour] = []
    var elevation:Double?
    var rain:RainSeries?
    var reports:[Report] = []
    var status:[String] = []
    var source:String { scenario >= 0 ? "模擬" : "Open-Meteo · Best Match" }
    var today:Int { TW.midnight(now) }
    var old:Bool { scenario < 0 && fetched>0 && now-fetched > 180 }
    func usableCache(for place:Place,at t:Int) -> Bool {
        city==place && scenario<0 && fetched>0 && (0..<1440).contains(t-fetched)
    }
    func rainReport(_ t:Int) -> Report? {
        reports.filter { r in
            r.label=="鄉鎮預報" && r.valid(t) && r.reading.map{ (0...100).contains($0) } == true
        }.min { a,b in
            let width=a.end-a.start
            if width != b.end-b.start {return width < b.end-b.start}
            return (a.issued ?? a.start) > (b.issued ?? b.start)
        }
    }
    func visibleReports(_ t:Int) -> [Report] {
        var list=reports.filter { r in
            t<=now && r.valid(t) && !["警特報","鄉鎮預報","空氣品質"].contains(r.label)
        }
        if let air=airReport(t) {list.append(air)}
        if let forecast=rainReport(t) {list.append(forecast)}
        return list
    }
    func airReport(_ t:Int) -> Report? {
        guard t<=now else {return nil}
        return reports.filter{$0.label=="空氣品質" && $0.valid(t)}.max{$0.start<$1.start}
    }
    mutating func installAirReadings(from cached:Weather?) {
        guard scenario<0 else {return}
        if let cached,cached.city==city,cached.scenario<0 {
            for prior in cached.reports where prior.label=="空氣品質" && (0..<1440).contains(now-prior.start) {
                if !reports.contains(where:{$0.label=="空氣品質" && $0.start==prior.start}) {
                    reports.append(prior)
                }
            }
        }
        let values=hours.map{ airReport($0.start)?.reading }
        for i in hours.indices {hours[i].values[Metric.aqi.rawValue]=values[i]}
    }
    func hour(_ t:Int) -> Hour? {
        guard var row=hours.first(where:{ $0.start<=t && t<$0.start+60 }) else {return nil}
        if row.start != t,row[.sun] != nil {row.values[Metric.sun.rawValue]=Astro.altitude(t,city)}
        if t>now {row.values[Metric.aqi.rawValue]=nil}
        else if scenario<0 {row.values[Metric.aqi.rawValue]=airReport(t)?.reading}
        return row
    }
    func day(_ i:Int) -> [Hour] { hours.filter { TW.midnight($0.start) == today+1440*i } }
    func next(_ t:Int) -> [Hour] { hours.filter { $0.start >= t-t%60 && $0.start < t-t%60+1440 } }
    func radar(_ t:Int) -> RainSeries? {
        guard let r = rain, now-r.observed <= 20, t >= r.base, t <= r.base+120, r.observed <= now else { return nil }
        return r
    }
    func rainTitle(_ t:Int) -> String {
        if let r = radar(t), r.complete(from:t) { return r.summary(t) }
        if let r=rainReport(t) {return "氣象署 · "+r.text}
        if let p = hour(t)?.chance { return "逐時降雨機率 \(num(p))%" }
        return "暫無降雨推估"
    }
    static let scenes = ["雨帶靠近","晴熱","持續降雨","夜間","空品不佳","無網路","缺測","雷達過期"]
}
