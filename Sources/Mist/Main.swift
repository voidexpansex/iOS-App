import SwiftUI
import Foundation

struct MistView:View {
    @State var data = Weather.initial
    @State var prefs = Preferences()
    @State var offset = 0
    @State var page = 0
    @State var metric = Metric.temp
    @State var channel = Metric.temp
    @State var playing = false
    @State var query = ""
    @State var answer = ""
    @State var comparing = false
    @State var arrows = true
    @State var showLegend = true
    @State var zoom = 1.0
    @State var mapPoint:Place?
    @State var keyHelp = false
    @State var search = ""
    @State var found:[Place] = []
#if os(iOS)
    @State var forecastReady = true
#else
    @State var forecastReady = false
#endif
    @State var expanded = false
    @State var showingHours = false
    @State var generated = ""
    @State var slot = 0
    @State var pinned = false
#if os(iOS)
    @Environment(\.scenePhase) var phase
    @Environment(\.accessibilityReduceTransparency) var solid
    @Environment(\.dynamicTypeSize) var textSize
    @State var device = Device()
    @State var cwaKey = ""
    @State var airKey = ""
    @State var importing = false
    @State var immersive = false
    @State var feedback = ""
    @State var pointResult = ""
    var locationStatus:String {device.locationMessage}
    var archive:Archive? {device.archive}
    var imported:ModelGrid? {device.model}
#endif
    var time:Int { data.now+offset }
    var day:Int { (TW.midnight(time)-data.today)/1440 }
    var h:Hour? { data.hour(time) }
    var dark:Bool { (h?[.sun] ?? 1) < -4 }
    var title:String { ["今天","地點","雷達","設定",metric.title,"天氣問答","逐日預報","外出建議"][page] }
    func clock(_ t:Int) -> String { TW.time(t,prefs.twelve) }
    func select(_ t:Int) {
        let target=min(data.today+10079,max(min(data.today,TW.midnight(time)),t))
        playing=false
        offset=target-data.now
        if (0..<24).contains(target/60-data.now/60) {slot=(target/60-data.now/60)/6}
    }
    func goNow() {
        playing=false
        offset=0
        slot=0
    }
    func detail(_ m:Metric) { showingHours=false;metric=m;page=4 }
    func change(_ i:Int,_ c:Place) { offset = 0; playing = false; page = 0; answer = ""; slot = 0; mapPoint = nil; search = ""; found = []; generated = ""
#if os(iOS)
        cancelLive()
        if i<0 { refresh(c); return }
#endif
        data = Weather.demo(i,c) }
    var body:some View {
        ZStack {
            paper.ignoresSafeArea()
            if page == 0 && !pinned {
                VStack(spacing:0) {
                    Sky.zenith(h).frame(height:100)
                    Spacer()
                    paper.frame(height:60)
                }.ignoresSafeArea()
            }
            VStack(spacing:0) {
                if page != 0 {
                    HStack {
                        Button("‹  今天") { page = 0 }
                        Spacer()
                        Text(title).bold()
                        Spacer()
                        Button("現在") { goNow() }
                    }.padding(.horizontal,20).frame(height:48)
                    Text("\(data.city.name)   \(TW.date(time))  \(clock(time))   ·   \(data.scenario >= 0 ? "模擬" : (offset == 0 ? "現在" : offset < 0 ? "過去":"預報"))").font(.caption)
                }
                else if pinned {
                    HStack {
                        Button(data.city.name) {page=1}
                        Spacer()
                        Text(TW.date(time)+" "+clock(time)).font(.subheadline)
                        Spacer()
                        Button("現在") {goNow()}
                    }.padding(.horizontal,20).frame(height:48).background(paper)
                }
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:0) {
                        if page == 0 { home }
                        else if page == 1 { places }
                        else if page == 2 { mapPanel }
                        else if page == 3 { settings }
                        else if page == 5 { ask }
                        else if page == 7 { guidance }
                        else { details }
                    }.frame(maxWidth:.infinity,alignment:.leading)
#if os(iOS)
                    Color.clear.frame(height:92)
#endif
                }.id(page)
#if os(iOS)
                .scrollEdgeEffectStyle(page==3 ? .hard:.soft, for:.top)
                .onScrollGeometryChange(for: Int.self) { Int($0.contentOffset.y + $0.contentInsets.top) } action: { old,new in
                    pinned = page==0 && new>(pinned ? 171:240)
                }
                .scrollDismissesKeyboard(.interactively)
                .overlay(alignment:.bottom) {
                    ZStack(alignment:.bottom) {
                        Rectangle().fill(solid ? AnyShapeStyle(paper):AnyShapeStyle(.regularMaterial))
                            .mask(LinearGradient(colors:[.clear,.black,.black],startPoint:.top,endPoint:.bottom))
                            .frame(height:98).ignoresSafeArea(edges:.bottom).allowsHitTesting(false)
                        dock
                    }
                }
#endif
#if !os(iOS)
                dock
#endif
            }
        }.foregroundColor(ink).buttonStyle(.plain)
#if os(iOS)
        .sensoryFeedback(.selection,trigger:time)
        .onChange(of:page) { pinned=false;playing=false }
        .fullScreenCover(isPresented:$immersive) {wideMap}
        .onChange(of:prefs) { savePreferences() }
        .onOpenURL { openActivity($0) }
        .task { restore() }
        .task(id:phase) { await tick() }
        .task(id:inferenceID) { await infer() }
        .task(id:pointID) { await probe() }
#endif
        .task(id:playing) {
            while playing && !Task.isCancelled {
                do { try await Task.sleep(nanoseconds:1_600_000_000) } catch { return }
                if offset>=120 {playing=false} else {offset=min(120,offset+10)}
            }
        }
    }
    var dock:some View {
        MistDock(page:$page) {playing=false}
    }
    var more:Bool {
#if os(iOS)
        true
#else
        expanded
#endif
    }
    var home:some View {
        LazyVStack(alignment:.leading,spacing:0) {
            currentConditions
            nearTerm
            if forecastReady { hourlyForecast }
        }.task {forecastReady=true}
    }
    func reportInterval(_ report:Report) -> String {
        let start=TW.date(report.start)+" "+clock(report.start)
        let end=TW.date(report.end)+" "+clock(report.end)
        return "\(start)–\(end)"
    }
    func reportText(_ r:Report) -> String {
        "\(r.source) · \(reportInterval(r))\n\(r.text)"
    }
    var currentConditions:some View {
        ZStack(alignment:.topLeading) {
            Landscape(hour:h,minute:time,animated:prefs.motion,position:SkyPosition(time,data.city,h))
            VStack(alignment:.leading,spacing:0) {
                HStack {
                    Button { page = 1 } label:{
                        HStack(spacing:6) { Text(data.city.name).font(.title2).bold().lineLimit(1); Image(systemName:"chevron.down").font(.caption) }
                    }.accessibilityLabel(data.city.name)
                    Spacer()
                    Button { page = 3 } label:{
                        Text((data.scenario >= 0 ? "模擬 · " : "") + (data.fetched>0 ? clock(data.fetched)+" 更新":"來源狀態")).font(.caption)
                    }
                }.frame(height:48)
                HStack(alignment:.bottom,spacing:10) {
                    Button { detail(.temp) } label:{
                        Text(prefs.value(h?[.temp],.temp)).font(.system(size:prefs.fahrenheit ? 58:86,weight:.light)).minimumScaleFactor(0.65)
                    }
                    VStack(alignment:.leading,spacing:5) {
                        Text(h?.sky ?? "缺測").font(.title3).bold()
                        Text("體感 "+prefs.value(h?[.feel],.feel)).font(.subheadline)
                    }.padding(.bottom,14)
                    Spacer()
                }.padding(.top,10)
                let temps = data.day(day).compactMap { $0[.temp] }
                Text("高 "+prefs.value(temps.max(),.temp)+"    低 "+prefs.value(temps.min(),.temp)).font(.subheadline)
                if data.scenario<0,offset==0,let obs=data.reports.first(where:{$0.label=="氣溫" && $0.valid(time)}) {
                    Text(obs.source+"  "+clock(obs.start)+"  "+obs.text).font(.caption)
                }
                Spacer()
                HStack {
                    Text(offset == 0 ? "現在   "+clock(time) : TW.date(time)+"  "+clock(time)+(offset < 0 ? "  過去":"  預報")).font(.headline)
                    Spacer()
                    if offset != 0 { Button("回到現在") { goNow() } }
                }.foregroundColor(.white).frame(height:44)
            }.foregroundColor(dark ? .white : deep).padding(.horizontal,22)
        }
#if os(iOS)
        .frame(height:textSize.isAccessibilitySize ? 448:358)
#else
        .frame(height:306)
#endif
    }
    @ViewBuilder var nearTermRain:some View {
        if let radar=data.radar(time),radar.complete(from:time) {
            MinuteStrip(series:radar,start:time,twelve:prefs.twelve,select:select)
        } else if let report=data.rainReport(time) {
            Text(reportInterval(report)+" · 區間預報").font(.caption)
        } else {
            let note=h?.chance == nil ? "雷達與時段機率資料不足":"無完整雷達推估 · 逐時模式"
            Text(note).font(.caption)
        }
    }
    var nearTerm:some View {
        VStack(alignment:.leading,spacing:12) {
            if data.scenario<0 && data.hours.isEmpty {Text(data.status.first ?? "正在更新…")}
            if data.scenario==5 || data.scenario==7 || data.old {Text(data.scenario==7 ? "雷達過期":"資料過舊 · 僅供參考").foregroundColor(gold)}
            ForEach(data.reports.filter{$0.label=="警特報" && $0.valid(time)},id:\.text) { a in
                Text(reportText(a)).foregroundColor(gold)
#if os(iOS)
                if let link=a.link,let url=URL(string:link) {Link("查看官方原文",destination:url)}
#endif
            }
            Button { detail(.rain) } label:{
                HStack {
                    Text(data.rainTitle(time)).font(.title3).bold()
                    Spacer()
                    Text("›").font(.title2)
                }.contentShape(Rectangle())
            }
            nearTermRain
            Button { page = 7 } label:{
                VStack(alignment:.leading,spacing:4) {
                    Text(generated.isEmpty ? guide.overview:generated).foregroundColor(foam)
                    Text(guide.outfit+"   ›")
                }.font(.subheadline)
            }.frame(minHeight:40)
        }.frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,22).padding(.vertical,17).foregroundColor(.white).background(deep)
    }
    var hourlyForecast:some View {
        VStack(alignment:.leading,spacing:15) {
            HStack {
                Text(channel == .wind ? "風速 km/h" : "逐時預報").font(.headline)
                Spacer()
                ForEach([Metric.temp,.rain,.wind],id:\.rawValue) { m in
                    Button(m.title) { channel = m }.font(.subheadline).foregroundColor(channel == m ? tide: ink.opacity(0.6))
                }
            }
            VStack(spacing:2) {
                GeometryReader { geo in
                HStack(spacing:8) {
                    ForEach(Array(data.next(data.now).dropFirst(slot*6).prefix(6)),id:\.start) { a in
                        Button { if h?.start == a.start {page=6} else {select(a.start)} } label:{
                            VStack(spacing:10) {
                                Text(prefs.twelve ? clock(a.start).replacingOccurrences(of:":00",with:""):TW.two(TW.hour(a.start))+" 時").font(.caption).minimumScaleFactor(0.6)
                                HourlyIcon(hour:a).frame(height:20)
                                Text(channel == .rain ? num(a.chance)+"%" : channel == .temp ? prefs.value(a[.temp],.temp):num(a[channel])).bold()
                            }.frame(maxWidth:.infinity).frame(height:93)
                                .foregroundColor(h?.start == a.start ? onTint:ink)
                                .background(RoundedRectangle(cornerRadius:17).fill(h?.start == a.start ? tide:Color.clear))
                        }
#if os(iOS)
                        .accessibilityIdentifier("hour-\(TW.hour(a.start))")
#endif
                    }
                }
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance:12).onChanged { v in
                guard abs(v.translation.width)>abs(v.translation.height) else {return}
                let i=slot*6+max(0,min(5,Int(6*v.location.x/max(1,geo.size.width))))
                let rows=data.next(data.now)
                if rows.indices.contains(i) {select(rows[i].start)}
            })
                }.frame(height:93)
            }
            HStack {
                Button("‹  前六小時") { slot = (slot+3)%4 }
                Spacer()
                Text("\(slot+1) / 4").font(.caption)
                Spacer()
                Button("後六小時  ›") { slot = (slot+1)%4 }
            }.font(.subheadline)
            Button {page=6} label:{line(clock(time)+" 時段詳情","全部指標  ›").frame(minHeight:44).contentShape(Rectangle())}
#if os(iOS)
            .accessibilityIdentifier("open-day")
#endif
#if !os(iOS)
            Button {expanded.toggle()} label:{line("七日預報 · 雷達與指標",expanded ? "收合":"展開  ﹀")}
#endif
            if more {
            Text("七日預報").font(.headline)
            ForEach(0..<7,id:\.self) { i in
                let rows = data.day(i)
                let temps = rows.compactMap { $0[.temp] }
                Button { select(data.today+i*1440+TW.hour(time)*60); page = 6 } label:{
                    HStack {
                        Text(i == 0 ? "今天" : "週"+TW.week(data.today+i*1440))
                        Spacer()
                        Text(prefs.value(temps.min(),.temp)+"    —    "+prefs.value(temps.max(),.temp))
                        Text("›")
                    }.frame(height:44).contentShape(Rectangle())
                }
            }
            extendedHome
            }
        }.padding(20)
    }

}
struct MinuteStrip:View {
    let series:RainSeries
    let start:Int
    let twelve:Bool
    let select:(Int)->Void
    @State var minute = 0
    var body:some View {
        VStack(spacing:6) {
            GeometryReader { g in
                let peak = max(1,series.rates.compactMap{$0}.max() ?? 1)
                ZStack(alignment:.leading) {
                    Path { p in
                        for i in 0..<60 {
                            guard let v = series.rate(start+i) else {continue}
                            let ht = 3+48*v/peak
                            let dx = g.size.width/60
                            p.addRect(CGRect(x:dx*CGFloat(i),y:56-ht,width:max(1,dx-2),height:ht))
                        }
                    }.fill(foam)
                    Rectangle().fill(gold).frame(width:2,height:56).offset(x:g.size.width*CGFloat(minute)/60)
                }.frame(height:56).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:0).onChanged { value in
                        minute = min(59,max(0,Int(60*value.location.x/g.size.width)))
                    }.onEnded { _ in if minute != 0 {select(start+minute); minute=0} })
            }.frame(height:56)
#if os(iOS)
            .accessibilityElement()
            .accessibilityLabel("預估每分鐘雨勢")
            .accessibilityValue(TW.time(start+minute,twelve)+"，每小時 "+num(series.rate(start+minute),precise:true)+" 毫米")
            .accessibilityAdjustableAction { minute=max(0,min(59,minute+($0 == .increment ? 1:-1))) }
#endif
            HStack {
                Text(TW.time(start+minute,twelve)+"  "+num(series.rate(start+minute),precise:true)+" mm/h")
                Spacer()
                Text("+30")
                Spacer()
                Text("+60 分")
            }.font(.caption).foregroundColor(foam)
        }
    }
}
