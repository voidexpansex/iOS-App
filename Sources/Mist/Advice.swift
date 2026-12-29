import Foundation

struct Advice {
    let weather:Weather
    let time:Int
    let prefs:Preferences
    var day:Int { TW.midnight(time) }
    var row:Hour? { weather.hour(time) }
    var atHome:Hour? { weather.hour(day+60*prefs.returnAt+(TW.hour(time)>prefs.returnAt ? 1440:0)) }
    var leaving:Hour? { weather.hour(day+60*prefs.depart+(TW.hour(time)>prefs.returnAt ? 1440:0)) }
    var commute:[Hour] { [row,leaving,atHome].compactMap{$0} }
    func wet(_ h:Hour) -> Bool { (h.chance ?? 0)>=40 || (h[.rain] ?? 0)>0.1 }
    var needsUmbrella:Bool { commute.contains(where:wet) || !(weather.radar(time)?.events(from:time) ?? []).isEmpty }
    var carry:String {
        if needsUmbrella { return "記得帶傘" }
        if commute.contains(where:{$0.chance == nil}) { return "雨勢未明，備把傘" }
        if (row?[.sun] ?? 0)>0 && commute.contains(where:{($0[.uv] ?? 0)>=3}) { return "戴帽防曬" }
        return "輕裝出門即可"
    }
    var outfit:String {
        guard let v = row?[.feel] else { return "缺少體感資料，暫無穿搭建議。" }
        let t = v+Double(prefs.warmth-1)*3
        let top = t>=27 ? "透氣短袖" : (t>=20 ? "薄長袖" : "保暖上衣")
        return "穿"+top+"，"+carry+"。"
    }
    var coat:String {
        guard let minT = commute.compactMap({$0[.feel]}).min() else { return "缺少體感" }
        if minT < 17 { return "保暖外套" }
        if minT < 23 || commute.contains(where:{($0.gust ?? 0)>32}) { return "備薄風衣" }
        return "室外可不穿外套"
    }
    var overview:String {
        if let a = row?[.aqi], a>100 { return "AQI \(num(a))，減少戶外激烈活動。" }
        guard let r = row else {return "此時段尚無逐時資料。"}
        if let stop = weather.radar(time)?.events(from:time).first?.1 { return "雨勢可能在 "+TW.time(time+stop,prefs.twelve)+" 前後減弱。" }
        if let uv = r[.uv],uv>=6 { return "紫外線 \(num(uv))，盡量在陰影下活動。" }
        if TW.hour(time)>=prefs.returnAt,let next=weather.hour(time+60) {
            let when=next.start>=day+1440 ? "明天 ":""
            return when+TW.time(next.start,prefs.twelve)+" "+next.sky+"，體感 "+prefs.value(next[.feel],.feel)+"。"
        }
        if let temp = atHome?[.feel],let current = r[.feel] {
            let diff = (temp-current)*(prefs.fahrenheit ? 1.8:1)
            return TW.time(day+60*prefs.returnAt,prefs.twelve)+" 體感"+(abs(diff)<1 ? "相近。" : (diff<0 ? "下降 " : "升高 ")+num(abs(diff))+"°。")
        }
        return "返家時段資料未發布。"
    }
    static let prompts = ["今天下午五點放學要帶傘嗎？","明早比今天冷多少？","哪段時間適合跑步？","為什麼現在這麼悶？"]
    func reply(_ q:String) -> String {
        let prefix = weather.city.name+" · "
        let tomorrow = q.contains("明")
        let base = tomorrow ? weather.today+1440 : (q.contains("今天") ? weather.today:day)
        func fmt(_ t:Int)->String { TW.date(t)+" "+TW.time(t,prefs.twelve) }
        if q.contains("冷") || q.contains("比較") {
            let t = weather.today+prefs.depart*60
            guard let a = weather.hour(t)?[.temp], let b = weather.hour(t+1440)?[.temp] else { return "缺少兩天同期的氣溫。" }
            let delta = (b-a)*(prefs.fahrenheit ? 1.8:1)
            return prefix+fmt(t)+" "+prefs.value(a,.temp)+"，明天同期 "+prefs.value(b,.temp)+"，"+(abs(delta)<0.5 ? "幾乎相同。" : (delta<0 ? "冷 " : "暖 ")+num(abs(delta),precise:true)+"°。")
        }
        if q.contains("跑") || q.contains("運動") || q.contains("曬衣") || q.contains("外出") {
            let good = weather.hours.filter { a in
                TW.midnight(a.start)==base && a.start>=time && (6...20).contains(TW.hour(a.start)) &&
                (a.chance ?? 100)<35 && (a[.feel] ?? 99)<32 && (a[.uv] ?? 99)<4 && (a[.wind] ?? 99)<25 && (a[.aqi] ?? 0) <= 100
            }
            guard let best = good.first else { return "當天沒有找到符合低雨、低 UV、體感低於 32°C 的剩餘時段。" }
            return prefix+fmt(best.start)+" 起一小時，體感 "+prefs.value(best[.feel],.feel)+"、降雨機率 "+num(best.chance)+"%、UV "+num(best[.uv])+"。出門前再確認空品。"
        }
        if q.contains("悶") || q.contains("濕") || q.contains("開窗") {
            guard let rh = row?[.humidity],let dew = row?[.dew] else { return "缺少濕度或露點資料。" }
            return prefix+fmt(time)+" 濕度 \(num(rh))%、露點 "+prefs.value(dew,.dew)+(dew>22 ? "，汗水不易蒸發。空品良好時可通風。" : "，悶熱感也可能來自日照與弱風。")
        }
        guard q.contains("傘") || q.contains("雨") || q.contains("放學") else { return "目前可查帶傘、早晨溫差、跑步與悶熱感。請點選下方問題或改寫。" }
        let hh = q.contains("五點") || q.contains("5點") || q.contains("17:") ? 17 : (q.contains("放學") ? prefs.returnAt:TW.hour(time))
        let t = base+hh*60
        guard let a=weather.hour(t),a.chance != nil || a[.rain] != nil else { return prefix+fmt(t)+" 降雨預報尚未發布。" }
        let chance = a.chance.map { "降雨機率 "+num($0)+"%" } ?? "機率缺測"
        return prefix+fmt(t)+"–"+TW.time(t+60,prefs.twelve)+" "+chance+"，雨量 "+prefs.value(a[.rain],.rain)+(wet(a) ? "。建議帶傘，放學前再看一次雷達。" : "。下雨訊號較弱，出門前再看雷達。")
    }
}
