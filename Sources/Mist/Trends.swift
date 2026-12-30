import SwiftUI
import Foundation
#if os(iOS)
import Charts
#endif

struct Trace:View {
    var rows:[Hour]
    var metric:Metric
    var time:Int
    var select:(Int)->Void
    var extra:Metric? { metric == .temp ? .feel : (metric == .feel ? .temp:nil) }
    var body:some View {
        let all = rows.compactMap{$0[metric]}
        let both = all + rows.compactMap{ row in extra.flatMap{row[$0]} }
        let lo = min(both.min() ?? 0,metric == .rain || metric == .uv ? 0:10000)
        let hi = max(lo+1,both.max() ?? 0)
        let i = rows.firstIndex(where:{$0.start == time-time%60}) ?? 0
        VStack(spacing:9) {
            if all.isEmpty { Text("此日沒有可用資料").frame(height:110) }
            else {
#if os(iOS)
                Chart {
                    if metric == .uv {
                        ForEach([3,6,8,11],id:\.self) { mark in
                            RuleMark(y:.value("分級",mark)).foregroundStyle(.orange.opacity(0.4))
                        }
                    }
                    ForEach(rows,id:\.start) { a in
                        if let v = a[metric] {
                            if metric == .rain {
                                BarMark(x:.value("時間",TW.hour(a.start)),y:.value("雨量",v)).foregroundStyle(tide)
                            } else {
                                LineMark(x:.value("時間",TW.hour(a.start)),y:.value("讀數",v),series:.value("指標",metric.title)).foregroundStyle(tide)
                                PointMark(x:.value("時間",TW.hour(a.start)),y:.value("讀數",v)).foregroundStyle(tide).symbolSize(10)
                            }
                        }
                        if let extra,let v = a[extra] {
                            LineMark(x:.value("時間",TW.hour(a.start)),y:.value("對照",v),series:.value("指標",extra.title)).foregroundStyle(.orange)
                        }
                    }
                    RuleMark(x:.value("選取",TW.hour(time))).foregroundStyle(ink)
                }.chartYScale(domain:lo...max(hi,metric == .uv ? 11:hi)).chartXScale(domain:0...23)
                    .chartXAxis(.hidden).frame(height:145)
                    .chartXSelection(value:Binding<Int?>(get:{ TW.hour(time) },set:{ v in
                        if let v, (0...23).contains(v) {select(TW.midnight(time)+60*v)}
                    }))
#else
                GeometryReader { g in
                    let dx = g.size.width/23
                    ZStack(alignment:.topLeading) {
                        ForEach([0,1],id:\.self) { line in
                            Path { path in
                                var pen = false
                                for a in rows {
                                    if let v = line == 0 ? a[metric] : extra.flatMap({a[$0]}) {
                                        let x = CGFloat(TW.hour(a.start))*dx
                                        let y = 130-120*(v-lo)/(hi-lo)
                                        if metric == .rain { path.move(to:CGPoint(x:x,y:132)) }
                                        if pen || metric == .rain {path.addLine(to:CGPoint(x:x,y:y))}
                                        else {path.move(to:CGPoint(x:x,y:y))}
                                        pen = true
                                    } else { pen = false }
                                }
                            }.stroke(line == 0 ? tide:gold,lineWidth:metric == .rain ? 7:3)
                        }
                        Rectangle().fill(ink.opacity(0.5)).frame(width:1.5,height:138).offset(x:dx*CGFloat(TW.hour(time)))
                    }.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged { v in
                        select(TW.midnight(time)+60*max(0,min(23,Int((v.location.x/dx).rounded()))))
                    })
                }.frame(height:142)
#endif
                HStack {
                    ForEach([0,6,12,18,23],id:\.self) { v in
                        if v != 0 { Spacer() }
                        Text(TW.two(v)+" 時")
                    }
                }.font(.caption)
                if let extra { Text("青線 "+metric.title+"    金線 "+extra.title).font(.caption) }
            }
            HStack {
                Button("‹  前一時") { select(time-60) }.frame(minHeight:44)
                Spacer()
                Text("第 \(i+1) / \(max(1,rows.count)) 時段").font(.caption)
                Spacer()
                Button("下一時  ›") { select(time+60) }.frame(minHeight:44)
            }
        }
#if os(iOS)
        .accessibilityElement(children:.contain)
        .accessibilityLabel("\(metric.title)最低 \(num(all.min()))，最高 \(num(all.max()))")
        .accessibilityAdjustableAction { dir in select(time+(dir == .increment ? 60:-60)) }
#endif
    }
}

extension MistView {
    var calendar:some View {
        HStack(spacing:0) {
            ForEach(0..<7,id:\.self) { j in
                let t = data.today+1440*j
                Button { select(t+time-TW.midnight(time)) } label:{
                    VStack(spacing:4) {
                        Text(j == 0 ? "今" : TW.week(t)).bold()
                        Text(TW.date(t)).font(.caption)
                    }.frame(maxWidth:.infinity).frame(height:56)
                    .foregroundColor(j == day ? onTint:ink)
                    .background(RoundedRectangle(cornerRadius:13).fill(j == day ? tide:Color.clear))
                }
            }
        }
    }
    func line(_ a:String,_ b:String) -> some View {
        HStack(alignment:.firstTextBaseline,spacing:16) {
            Text(a).font(.subheadline)
            Spacer()
            Text(b).bold().multilineTextAlignment(.trailing)
        }.frame(minHeight:37).contentShape(Rectangle())
    }
    func peak(_ rows:[Hour],_ m:Metric,_ maximum:Bool) -> String {
        let valid = rows.filter { $0[m] != nil }
        guard let a = valid.min(by:{ l,r in maximum ? (l[m] ?? 0) > (r[m] ?? 0) : (l[m] ?? 0) < (r[m] ?? 0) }) else { return "缺測" }
        return clock(a.start)+"  "+prefs.value(a[m],m)
    }
    var sunInfo:some View {
        let s=Astro.crossings(time,data.city,false)
        let m=Astro.crossings(time,data.city,true)
        let phase = Astro.phase(time)
        let moon = ["新月","眉月","上弦月","盈凸月","滿月","虧凸月","下弦月","殘月"][Int(phase*8+0.5)%8]
        return VStack(spacing:4) {
            line("日出 / 日落",(s.0.map(clock) ?? "—")+" / "+(s.1.map(clock) ?? "—"))
            if let a=s.0, let b=s.1 { line("白晝長度","\((b-a)/60) 小時 \((b-a)%60) 分") }
            line("月出 / 月落",(m.0.map(clock) ?? "—")+" / "+(m.1.map(clock) ?? "—"))
            line(moon,"照明 "+num(50-50*cos(2 * .pi*phase))+"%")
            Text("天文近似值 · 未計地形").font(.caption)
        }
    }
    func accumulation(_ start:Int) -> String {
        let rain = data.next(start).compactMap{$0[.rain]}
        return rain.count == 24 ? prefs.value(rain.reduce(0,+),.rain) : "僅 \(rain.count) 小時資料"
    }
    func rainPeak(_ series:RainSeries) -> String? {
        var total=0.0
        var peak=0.0
        var minute=0
        for i in 0..<60 {
            guard let rate=series.rate(time+i) else {return nil}
            total+=rate
            if rate>peak {peak=rate;minute=i}
        }
        let amount=prefs.value(total/60,.rain)
        let peakTime=clock(time+minute)
        let maximum=num(peak,precise:true)
        return "約 \(amount) · 峰值 \(peakTime)  \(maximum) mm/h"
    }
    func rainIntervals(_ series:RainSeries) -> [String] {
        func window(_ minute:Int) -> String {
            let a=clock(time+max(0,minute-series.spread))
            let b=clock(time+minute+series.spread)
            return a+"–"+b
        }
        var result=[String]()
        for (start,stop) in series.events(from:time) {
            let beginning=start==0 ? "正在下雨":"起雨 "+window(start)
            let ending=stop.map{"停雨 "+window($0)} ?? ("至少到 "+clock(time+60))
            result.append(beginning+" · "+ending)
        }
        return result
    }
    func rainSummary(_ series:RainSeries) -> some View {
        VStack(alignment:.leading,spacing:11) {
            Text(series.summary(time)).bold()
            MinuteStrip(series:series,start:time,twelve:prefs.twelve,select:select)
            if let summary=rainPeak(series) {Text(summary)}
            ForEach(rainIntervals(series),id:\.self) { item in Text(item) }
            Text("雷達 \(clock(series.observed)) · \(series.confidence)。每分鐘取樣，可能漏掉新生對流。").font(.caption)
        }.padding().foregroundColor(.white).background(deep)
    }
    var rainInfo:some View {
        VStack(alignment:.leading,spacing:7) {
            let chance=h?.chance.map{num($0)+"%"} ?? "未發布"
            line("逐時降雨機率 · "+data.source,chance)
            line("前 24 小時 · 模式",accumulation(time-1440))
            line("後 24 小時 · 模式",accumulation(time))
            if let r=data.radar(time),r.complete(from:time) {
                rainSummary(r)
            } else { Text("此時沒有完整 60 分鐘雷達推估。") }
        }
    }
    var windInfo:some View {
        VStack(alignment:.leading,spacing:7) {
            if let d=h?.direction,(0...360).contains(d) {
                let index=Int((d+22.5)/45)%8
                let name=["北","東北","東","東南","南","西南","西","西北"][index]
                HStack {
                    Text("↑").font(.largeTitle).rotationEffect(.degrees(d)).frame(width:60,height:60).background(Circle().stroke(tide))
                    line("風從",name+"方吹來 "+num(d)+"°")
                }
            }
            line("陣風",prefs.value(h?.gust,.wind))
        }
    }
    var atmosphereInfo:some View {
        let distances=data.day(day).compactMap{$0[.visibility]}
        let limited=distances.filter{$0<2}.count
        return VStack(alignment:.leading,spacing:7) {
            if metric == .visibility {
                line("低於 2 km",distances.isEmpty ? "缺測":"\(limited) 小時（共 \(distances.count) 筆）")
            } else if metric == .pressure {
                if let a=h?[.pressure],let b=data.hour(time-180)?[.pressure] {line("近 3 小時",num(a-b,precise:true)+" hPa")}
            } else if metric == .humidity || metric == .dew {
                line("濕度 / 露點",prefs.value(h?[.humidity],.humidity)+" / "+prefs.value(h?[.dew],.dew))
            } else if metric == .cloud {
                if let v=h?.low { line("低層雲",num(v)+"%") }
                if let v=h?.middle { line("中層雲",num(v)+"%") }
                if let v=h?.high { line("高層雲",num(v)+"%") }
            }
        }
    }
    var heatInfo:some View {
        let rows=data.day(day)
        return VStack(alignment:.leading,spacing:7) {
            if metric == .uv {
                if let u=h?[.uv] {
                    let grade=u<3 ? "低量級" : u<6 ? "中量級" : u<8 ? "高量級" : u<11 ? "過量級":"危險級"
                    line("紫外線等級",grade)
                }
                let sun=rows.filter {($0[.uv] ?? 0)>=3}
                if let a=sun.first,let b=sun.last {line("加強防曬",clock(a.start)+" – "+clock(b.start+60))}
            } else {
                line("氣溫 / 體感",prefs.value(h?[.temp],.temp)+" / "+prefs.value(h?[.feel],.feel))
                let t=rows.compactMap{$0[.temp]}
                if let hi=t.max(),let lo=t.min() {
                    let delta=(hi-lo)*(prefs.fahrenheit ? 1.8:1.0)
                    line("日夜溫差",num(delta)+"°")
                }
            }
        }
    }
    var specific:some View {
        let reports=data.visibleReports(time).filter{$0.label==metric.title || (metric == .rain && $0.label=="鄉鎮預報")}
        return VStack(alignment:.leading,spacing:7) {
            if metric == .temp || metric == .feel || metric == .uv {heatInfo}
            else if metric == .wind {windInfo}
            else if metric == .rain {rainInfo}
            else if metric == .sun {sunInfo}
            else if metric == .aqi {
                Text("測站觀測 · 不延伸為預報").bold()
                if data.scenario>=0 && h?[.aqi] != nil {
                    Text("模擬市區站 · 2.1 km · 主要污染物 PM2.5\nPM2.5  \(data.scenario == 4 ? 52:11) μg/m³　PM10  54 μg/m³\nO₃  32 ppb　NO₂  16 ppb　SO₂  2 ppb　CO  0.4 ppm")
                }
            } else {atmosphereInfo}
            ForEach(reports,id:\.text) { r in Text(reportText(r)).font(.subheadline) }
        }
    }
    func detailSource(_ m:Metric) -> String {
        if m == .sun {return "本機天文估算 · "+TW.date(time)}
        if m == .aqi && data.scenario<0 {
            if let report=data.airReport(time) {return report.source+" · "+TW.date(report.start)+" "+clock(report.start)+" 觀測"}
            return "環境部 AQX_P_432 · 所選時間沒有有效觀測"
        }
        guard data.fetched>0 else {return data.source+" · 尚未取得"}
        return data.source+" · "+TW.date(data.fetched)+" "+clock(data.fetched)+" 更新"
    }
    var metricBar:some View {
        ScrollView(.horizontal,showsIndicators:false) {
            HStack(spacing:20) {
                ForEach([Metric.uv,.visibility,.pressure,.temp,.feel,.rain,.humidity,.dew,.wind,.cloud,.aqi,.sun],id:\.rawValue) { m in
                    let chosen=page==4 && metric==m
                    Button { detail(m) } label:{
                        VStack(spacing:5) {
                            Text(m.title).font(.subheadline).bold()
                            Capsule().fill(chosen ? tide:Color.clear).frame(height:3)
                        }.fixedSize(horizontal:true,vertical:false).frame(minHeight:44).contentShape(Rectangle())
                    }.foregroundColor(chosen ? tide:ink)
#if os(iOS)
                    .accessibilityIdentifier("metric-\(m.rawValue)")
                    .accessibilityAddTraits(chosen ? .isSelected:[])
#endif
                }
            }
        }
    }
    var details:some View {
        let rows = data.day(day)
        let active = page == 6 ? Metric.temp:metric
        return VStack(alignment:.leading,spacing:13) {
            calendar
            metricBar
            HStack {
                Text(prefs.value(h?[active],active)).font(.largeTitle).bold()
                Spacer()
                Text("現在  "+prefs.value(data.hour(data.now)?[active],active)).font(.subheadline)
            }
            Trace(rows:rows,metric:active,time:time,select:select)
            if page == 6 {
                sunInfo
                let wet = rows.filter { ($0[.rain] ?? 0)>0 }
                Text("有雨時段  "+(wet.isEmpty ? "未見或缺測":wet.map{clock($0.start)}.joined(separator:"、")))
                indicators
            } else { specific }
            Divider()
            Text(active.explanation)
            line("最高",peak(rows,active,true))
            line("最低",peak(rows,active,false))
            line("前一天同期",prefs.value(data.hour(time-1440)?[active],active))
            Text("七日趨勢 · 每日最高").font(.headline)
            ForEach(0..<7,id:\.self) { j in
                Button { select(data.today+1440*j+time-TW.midnight(time)) } label:{
                    line(TW.date(data.today+j*1440),peak(data.day(j),active,true))
                }
            }
            Text(detailSource(active)).font(.caption)
            Button {showingHours.toggle()} label:{line("逐時資料 · \(rows.count) 筆",showingHours ? "收合":"展開  ﹀")}
            if showingHours {
            ForEach(rows,id:\.start) { r in
                Button { select(r.start) } label:{
                    line(clock(r.start),prefs.value(r[active],active)+(active == .wind ? "  "+num(r.direction)+"°" : active == .rain ? "  "+num(r.chance)+"%":""))
                }
            }
            }
        }.padding(20)
    }
    var indicators:some View {
        VStack(alignment:.leading,spacing:6) {
            Text("氣象指標").font(.headline)
            ForEach(Metric.allCases,id:\.rawValue) { m in
                Button {detail(m)} label:{
                    HStack {
                        Text(m.title)
                        Spacer()
                        let a = h?[m], b=data.hour(time+180)?[m]
                        if let a,let b {
                            Text(abs(a-b)<0.3 ? "持平" : b>a ? "3h ↗":"3h ↘").font(.caption).foregroundColor(tide)
                        } else { Text(m == .aqi ? "觀測":"—").font(.caption) }
                        Text(prefs.value(a,m)).bold().frame(minWidth:82,alignment:.trailing)
                        Text("›")
                    }.frame(minHeight:46).contentShape(Rectangle())
                }
                Divider()
            }
        }
    }
}
