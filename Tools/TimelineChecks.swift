import Foundation

// Exercise the unmodified app models without UIKit, networking or location services.
@main struct TimelineChecks {
    static func main() {
        let w=Weather.demo()
        let prefs=Preferences()
        let a=Advice(weather:w,time:w.now+1440,prefs:prefs)
        for hour in 0...23 {
            for minute in 0...59 {
                let query="今天 "+TW.two(hour)+":"+TW.two(minute)+" 會下雨嗎？"
                let expected=w.today+60*hour+minute
                precondition(a.requestedTime(query)==expected,query)
                precondition(w.hour(expected)?.start==expected-minute)
            }
        }
        print("All 1440 local minute selections resolve to the correct hourly bucket")
        precondition(a.requestedTime("上午五點")==w.today+1440+300)
        precondition(a.requestedTime("下午五點半")==w.today+1440+1050)
        precondition(a.requestedTime("今天15點")==w.today+900)
        precondition(a.requestedTime("後天二十三時")==w.today+2880+1380)
        precondition(a.requestedTime("現在")==w.now)
        precondition(a.requestedTime("明天 17：30")==w.today+1440+1050)
        for invalid in ["17:90","12:","29:15","八點和十點","12:00 至 14:00"] {
            precondition(a.requestedTime(invalid)==nil,invalid)
        }
        precondition(a.reply(Advice.prompts[0]).contains("17:00–18:00 降雨機率 80%"))
        precondition(a.reply("下午五點下雨嗎？").contains("6/16 17:00"))
        print("Dates, Chinese times, invalid times and hourly advice passed")
        for scenario in Weather.scenes.indices {
            let demo=Weather.demo(scenario)
            for day in 0...6 {
                let hours=demo.day(day)
                precondition(hours.count==24)
                for (i,row) in hours.enumerated() {
                    precondition(TW.hour(row.start)==i)
                    precondition(row.values.count==Metric.allCases.count)
                    if row.start>demo.now {precondition(demo.hour(row.start)?[.aqi]==nil)}
                }
            }
        }
        print("All eight scenes cover seven days without future observations")
        let night=Weather.demo(3)
        let before=SkyPosition(night.now,night.city,night.hour(night.now))
        let after=SkyPosition(night.now+30,night.city,night.hour(night.now+30))
        precondition(before.opacity>0.9 && after.opacity==0)
        precondition(night.hour(night.now)?[.sun]==Astro.altitude(night.now,night.city))
        var wind=w.hours[0]
        wind.direction=90
        precondition(SkyPosition(w.now,w.city,wind).crosswind<0)
        wind.direction=270
        precondition(SkyPosition(w.now,w.city,wind).crosswind>0)
        print("Lunar horizon, minute-specific solar elevation and crosswind passed")
        var live=w
        live.scenario = -1
        live.rain=nil
        let t=w.now
        let long=Report(source:"測試",label:"鄉鎮預報",text:"12 小時",start:t,end:t+720,reading:20)
        let short=Report(source:"測試",label:"鄉鎮預報",text:"3 小時",start:t,end:t+180,reading:60)
        let air=Report(source:"測試",label:"空氣品質",text:"測站",start:t+30,end:t+120,reading:74)
        live.reports=[long,short,air]
        live.now=t+90
        live.installAirReadings(from:nil)
        precondition(live.rainReport(t+179)?.reading==60)
        precondition(live.rainReport(t+180)?.reading==20)
        precondition(live.rainReport(t+720)==nil)
        precondition(live.hour(t+29)?[.aqi]==nil)
        precondition(live.hour(t+30)?[.aqi]==74)
        precondition(live.hour(t+91)?[.aqi]==nil)
        precondition(live.usableCache(for:w.city,at:w.fetched+1439))
        precondition(!live.usableCache(for:w.city,at:w.fetched+1440))
        precondition(!live.usableCache(for:Place.cities[1],at:t))
        print("Interval priority, AQI observation boundaries and cache validity passed")
    }
}
