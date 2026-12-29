import Foundation

struct Advice {
    let weather:Weather
    let time:Int
    let prefs:Preferences
    var day:Int { TW.midnight(time) }
    var row:Hour? { weather.hour(time) }
    var atHome:Hour? { weather.hour(day+60*prefs.returnAt+(TW.hour(time)>prefs.returnAt ? 1440:0)) }
    var leaving:Hour? { weather.hour(day+60*prefs.depart+(TW.hour(time)>prefs.returnAt ? 1440:0)) }
    var commute:[Hour] { [row,leaving,atHome].compactMap{$0}.filter{$0.start+60>time} }
    func probability(_ a:Hour) -> Double? { weather.rainReport(a.start)?.reading ?? a.chance }
    func wet(_ h:Hour) -> Bool { (probability(h) ?? 0)>=40 || (h[.rain] ?? 0)>0.1 }
    var needsUmbrella:Bool { commute.contains(where:wet) || !(weather.radar(time)?.events(from:time) ?? []).isEmpty }
    var carry:String {
        if needsUmbrella { return "記得帶傘" }
        if row == nil || atHome == nil || commute.contains(where:{probability($0) == nil}) { return "雨勢未明，備把傘" }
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
    // Resolve the requested local minute before choosing any weather values.
    func requestedTime(_ question:String) -> Int? {
        let q=question.replacingOccurrences(of:"：",with:":").replacingOccurrences(of:" ",with:"")
        if q.contains("現在") {return weather.now}
        let today=weather.today
        var base=day
        if q.contains("今") {base=today}
        if q.contains("明天") || q.contains("明早") || q.contains("明晚") || q.contains("明日") {base=today+1440}
        if q.contains("後天") {base=today+2880}
        let am=q.contains("早") || q.contains("上午") || q.contains("凌晨")
        let pm=q.contains("下午") || q.contains("晚") || q.contains("傍晚") || q.contains("中午")
        let digits=Array("零一二三四五六七八九")
        func number(_ c:Character) -> Int? {
            if c=="兩" {return 2}
            return digits.firstIndex(of:c) ?? c.wholeNumberValue
        }
        func parse(_ token:String) -> Int? {
            if let i=token.firstIndex(of:"十") {
                let before=token[..<i],after=token[token.index(after:i)...]
                guard before.count<=1,after.count<=1 else {return nil}
                let tens=before.first.flatMap(number) ?? 1
                let ones=after.first.flatMap(number) ?? 0
                return 10*tens+ones
            }
            guard !token.isEmpty,token.count<=2 else {return nil}
            return token.compactMap(number).reduce(0){$0*10+$1}
        }
        let chars=Array(q)
        let marks=chars.indices.filter{ idx in
            let c=chars[idx]
            return idx>0 && (c=="點" || c=="時" || c==":") && (number(chars[idx-1]) != nil || chars[idx-1]=="十")
        }
        if marks.isEmpty {
            if q.contains(":") || q.contains("點") || chars.contains(where:{$0.wholeNumberValue != nil}) {return nil}
            if q.contains("放學") || q.contains("下班") {return base+prefs.returnAt*60}
            if am {return base+prefs.depart*60}
            if pm {return nil}
            return base+time-day
        }
        guard marks.count==1,let mark=marks.first else {return nil}
        var i=mark
        while i>0 && (number(chars[i-1]) != nil || chars[i-1]=="十") {i-=1}
        guard var hour=parse(String(chars[i..<mark])),(0...23).contains(hour) else {return nil}
        let tail=chars[(mark+1)...]
        let token=String(tail.prefix{number($0) != nil || $0=="十"})
        if chars[mark]==":" && token.count != 2 {return nil}
        let minute=tail.first=="半" ? 30 : (token.isEmpty ? 0 : parse(token) ?? 60)
        guard minute<60,!(am && pm),!am || hour<=12 else {return nil}
        if pm && hour<12 {hour+=12}
        if am && hour==12 {hour=0}
        return base+hour*60+minute
    }
    func reply(_ q:String) -> String {
        let prefix = weather.city.name+" · "
        guard let requested=requestedTime(q) else {return "請指定一個時間，例如「明天 17:30 要帶傘嗎？」"}
        let base=TW.midnight(requested)
        func fmt(_ t:Int)->String { TW.date(t)+" "+TW.time(t,prefs.twelve) }
        if q.contains("比較") || (q.contains("冷") && q.contains("明") && !q.contains("點") && !q.contains(":")) {
            let t = weather.today+prefs.depart*60
            guard let a = weather.hour(t)?[.temp], let b = weather.hour(t+1440)?[.temp] else { return "缺少兩天同期的氣溫。" }
            let delta = (b-a)*(prefs.fahrenheit ? 1.8:1)
            return prefix+fmt(t)+" "+prefs.value(a,.temp)+"，明天同期 "+prefs.value(b,.temp)+"，"+(abs(delta)<0.5 ? "幾乎相同。" : (delta<0 ? "冷 " : "暖 ")+num(abs(delta),precise:true)+"°。")
        }
        if q.contains("跑") || q.contains("運動") || q.contains("曬衣") || q.contains("外出") {
            let good = weather.hours.filter { a in
                TW.midnight(a.start)==base && a.start>=max(requested,weather.now) && (6...20).contains(TW.hour(a.start)) &&
                (a.chance ?? 100)<35 && (probability(a) ?? 100)<35 && (a[.feel] ?? 99)<32 && (a[.uv] ?? 99)<4 && (a[.wind] ?? 99)<25 && (a[.aqi] ?? 0) <= 100
            }
            guard let best = good.first else { return "當天沒有找到符合低雨、低 UV、體感低於 32°C 的剩餘時段。" }
            return prefix+fmt(best.start)+" 起一小時，體感 "+prefs.value(best[.feel],.feel)+"、降雨機率 "+num(best.chance)+"%、UV "+num(best[.uv])+"。出門前再確認空品。"
        }
        if q.contains("悶") || q.contains("濕") || q.contains("開窗") {
            guard let r=weather.hour(requested),let rh = r[.humidity],let dew = r[.dew] else { return "缺少濕度或露點資料。" }
            return prefix+fmt(requested)+" 濕度 \(num(rh))%、露點 "+prefs.value(dew,.dew)+(dew>22 ? "，汗水不易蒸發。空品良好時可通風。" : "，悶熱感也可能來自日照與弱風。")
        }
        guard q.contains("傘") || q.contains("雨") || q.contains("放學") else { return "目前可查帶傘、早晨溫差、跑步與悶熱感。請點選下方問題或改寫。" }
        if let forecast=weather.rainReport(requested),let pop=forecast.reading {
            let span=fmt(forecast.start)+"–"+fmt(forecast.end)
            let note = pop>=40 ? "建議帶傘。" : "出門前再確認雷達。"
            return prefix+span+" 氣象署"+forecast.text+"。這是整段機率。"+note
        }
        guard let a=weather.hour(requested),a.chance != nil || a[.rain] != nil else {
            return prefix+fmt(requested)+" 降雨預報尚未發布。"
        }
        let chance = a.chance.map { "降雨機率 "+num($0)+"%" } ?? "機率缺測"
        let amount = a[.rain].map { "，雨量 "+prefs.value($0,.rain) } ?? ""
        let when = fmt(a.start)+"–"+TW.time(a.start+60,prefs.twelve)
        let note=wet(a) ? "建議帶傘，出門前再看一次雷達。" : "下雨訊號較弱，出門前再看雷達。"
        return prefix+when+" "+chance+amount+"。"+note
    }
}
