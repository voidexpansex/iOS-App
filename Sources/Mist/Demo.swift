import Foundation

extension Weather {
    static let initial = Weather.demo()
    static func demo(_ scene:Int = 0,_ city:Place = Place.cities[0]) -> Weather {
        let midnight = 29690880 + (scene==3 ? 6*1440:0) // 月相展示為 6 月 21 日
        let now = midnight + (scene == 3 ? 23*60+30 : 14*60)
        var w = Weather(city:city,now:now,fetched:now-(scene == 5 ? 245:4),scenario:scene)
        let offset = min(4,abs(Int((city.lat-24.08)*2)))
        for i in -24..<168 {
            let t = midnight+i*60
            let h = TW.hour(t), d = (i+24)/24-1
            let alt = Astro.altitude(t,city)
            let day = max(0,sin(alt*Astro.rad))
            let crest = cos(Double(h-14)*Double.pi/12)
            let wet = (d == 0 && (scene == 2 || ([0,5,7].contains(scene) && (14...17).contains(h)))) || ([2,3,6].contains(d) && (13...17).contains(h))
            let bias = Double([1,0,2,-2,-3,0,1,-1][d+1]+offset+(scene == 1 ? 5:0))
            let temp = 26.5+3.5*crest+bias-(wet && h != 14 ? 2:0)
            let humidity = min(99,74-12*crest+(wet ? 11:0))
            let wind = Double(6+(h*3+offset)%9+(wet ? 4:0))
            let cloud:Double = wet ? (h==14 && scene==0 ? 59:87) : (scene == 1 ? 11:42)
            let rain:Double = wet ? [0.8,2.2,0.6,3.8][h%4] : 0
            let air:Double? = t > now ? nil : Double((scene == 4 ? 146:43)+h%8)
            let uv = day*(wet ? 4:10)
            let dew = temp-(100-humidity)/5
            let values:[Double?] = [temp,temp+day*3.2+1,rain,uv,wet ? 9:22,1008-3*crest+Double(d),humidity,dew,wind,cloud,air,alt]
            var row = Hour(start:t,values:values,chance:wet ? 80:10,gust:wind*1.6,direction:Double((190+h*4)%360),low:cloud*0.55,middle:cloud*0.7,high:cloud*0.4,code:wet && (scene == 2 || h != 14) ? 80 : (cloud < 25 ? 0:2))
            if scene == 6 { row.values[3] = nil; row.values[4] = nil; row.values[10] = nil; row.chance = nil; row.values[2] = nil }
            w.hours.append(row)
        }
        if ![5,6].contains(scene) {
            let rates:[Double?] = (0...120).map { i in
                let x = Double(i-offset)
                if scene == 2 { return 3+2*sin(x/9) }
                if scene != 0 && scene != 7 { return 0 }
                let y = max(0,1-abs(x-33)/15)
                return y*(5+sin(x*0.7))+max(0,1-abs(x-43)/9)*1.8
            }
            w.rain = RainSeries(observed:now-(scene == 7 ? 50:8),base:now,rates:rates,spread:5,confidence:"模擬雨帶 · 未校準")
        }
        w.status = [scene == 5 ? "無網路 · 離線快取" : "固定展示資料 · 2026/"+TW.date(now),scene == 7 ? "雷達已過期" : "所有讀數與預報皆為模擬"]
        return w
    }
}
