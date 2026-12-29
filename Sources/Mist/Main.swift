import SwiftUI
import Foundation

struct MistView:View {
    @State var data = Weather.demo()
    @State var prefs = Preferences()
    @State var offset = 0
    @State var page = 0
    @State var metric = Metric.temp
    @State var channel = Metric.temp
    @State var playing = false
    @State var query = ""
    @State var answer = ""
    @State var choice = 0
    var time:Int { data.now+offset }
    var day:Int { (time-data.today)/1440 }
    var h:Hour? { data.hour(time) }
    var dark:Bool { (h?[.sun] ?? 1) < -4 }
    var title:String { ["今天","地點","雷達","設定",metric.title,"天氣問答","逐日預報","外出建議"][page] }
    func clock(_ t:Int) -> String { TW.time(t,prefs.twelve) }
    func select(_ t:Int) { offset = min(data.today+10079,max(data.today,t))-data.now }
    func detail(_ m:Metric) { metric = m; page = 4 }
    func change(_ i:Int,_ c:Place) { data = Weather.demo(i,c); offset = 0; playing = false; page = 0; answer = "" }
    var body:some View {
        ZStack {
            paper.ignoresSafeArea()
            VStack(spacing:0) {
                if page != 0 {
                    HStack {
                        Button("‹  今天") { page = 0 }
                        Spacer()
                        Text(title).bold()
                        Spacer()
                        Button("現在") { offset = 0; playing = false }
                    }.padding(.horizontal,20).frame(height:48)
                    Text("\(data.city.name)   \(TW.date(time))  \(clock(time))   ·   \(data.scenario >= 0 ? "模擬" : "預報")").font(.caption)
                }
                ScrollView {
                    VStack(alignment:.leading,spacing:0) {
                        if page == 0 { home }
                        else if page == 1 {
                            ForEach(Place.cities,id:\.id) { city in
                                Button(city.name) { change(data.scenario,city) }.padding()
                            }
                        } else if page == 3 {
                            ForEach(0..<8,id:\.self) { i in
                                Button(Weather.scenes[i]) { change(i,data.city) }.padding()
                            }
                        } else {
                            Button("返回今天") { page = 0 }.padding()
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.id(page)
                dock
            }
        }.foregroundColor(ink).buttonStyle(.plain)
    }
    var dock:some View {
        HStack(spacing:0) {
            ForEach([1,0,2,5,3],id:\.self) { i in
                Button { page = i } label:{
                    VStack(spacing:4) {
                        Image(systemName:["sun.max.fill","mappin.and.ellipse","map","slider.horizontal.3","","bubble.left"][i])
                            .font(.system(size:18,weight:.medium))
                        Text(["今天","地點","雷達","設定","","問答"][i]).font(.caption)
                    }.frame(maxWidth:.infinity).frame(height:60)
                        .foregroundColor(i == page ? tide : ink.opacity(0.75))
                }
            }
        }.background(Color.white)
    }
    var home:some View {
        VStack(alignment:.leading,spacing:0) {
            ZStack(alignment:.topLeading) {
                Landscape(hour:h,minute:time)
                VStack(alignment:.leading,spacing:0) {
                    HStack {
                        Button { page = 1 } label:{
                            Text(data.city.name+" ﹀").font(.title2).bold()
                        }
                        Spacer()
                        Button { page = 3 } label:{
                            Text((data.scenario >= 0 ? "模擬 · " : "") + clock(data.fetched)+" 更新").font(.caption)
                        }
                    }.frame(height:48)
                    HStack(alignment:.bottom,spacing:10) {
                        Button { detail(.temp) } label:{
                            Text(prefs.value(h?[.temp],.temp)).font(.system(size:86,weight:.light)).minimumScaleFactor(0.65)
                        }
                        VStack(alignment:.leading,spacing:5) {
                            Text(h?.sky ?? "缺測").font(.title3).bold()
                            Text("體感 "+prefs.value(h?[.feel],.feel)).font(.subheadline)
                        }.padding(.bottom,14)
                        Spacer()
                    }.padding(.top,10)
                    let temps = data.day(day).compactMap { $0[.temp] }
                    Text("高 "+prefs.value(temps.max(),.temp)+"    低 "+prefs.value(temps.min(),.temp)).font(.subheadline)
                    Spacer()
                    HStack {
                        Text(offset == 0 ? "現在   "+clock(time) : TW.date(time)+"  "+clock(time)+"  預報").font(.headline)
                        Spacer()
                        if offset != 0 { Button("回到現在") { offset = 0 } }
                    }.foregroundColor(.white).frame(height:44)
                }.foregroundColor(dark ? .white : ink).padding(.horizontal,22)
            }.frame(height:290)
            VStack(alignment:.leading,spacing:12) {
                Button { detail(.rain) } label:{
                    HStack {
                        Text(data.rainTitle(time)).font(.title3).bold()
                        Spacer()
                        Text("›").font(.title2)
                    }
                }
                if let r = data.radar(time), r.rate(time+60) != nil {
                    MinuteStrip(series:r,start:time,select:{ select($0) })
                } else {
                    Text("無完整雷達推估 · 逐時模式").font(.caption)
                }
                Button { page = 7 } label:{
                    Text((h?[.feel] ?? 0) > 28 ? "穿透氣短袖，出門帶把折傘。" : "早晚偏涼，隨身帶件薄外套。").font(.subheadline)
                }.frame(minHeight:40)
            }.padding(.horizontal,22).padding(.vertical,17).foregroundColor(.white).background(ink)
            VStack(alignment:.leading,spacing:15) {
                HStack {
                    Text("逐時預報").font(.headline)
                    Spacer()
                    ForEach([Metric.temp,.rain,.wind],id:\.rawValue) { m in
                        Button(m.title) { channel = m }.font(.subheadline).foregroundColor(channel == m ? tide: ink.opacity(0.6))
                    }
                }
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:8) {
                        ForEach(data.next(data.now),id:\.start) { a in
                            Button { select(a.start) } label:{
                                VStack(spacing:10) {
                                    Text(TW.two(TW.hour(a.start))+" 時").font(.caption)
                                    Image(systemName:(a[.rain] ?? 0)>0 ? "cloud.rain.fill" : "sun.max.fill")
                                    Text(channel == .rain ? num(a.chance)+"%" : num(a[channel])+(channel == .temp ? "°":"")).bold()
                                }.frame(width:51,height:100)
                                    .foregroundColor(h?.start == a.start ? .white:ink)
                                    .background(RoundedRectangle(cornerRadius:17).fill(h?.start == a.start ? tide:Color.clear))
                            }
                        }
                    }
                }
                Text("七日預報").font(.headline)
                ForEach(0..<7,id:\.self) { i in
                    let rows = data.day(i)
                    let temps = rows.compactMap { $0[.temp] }
                    Button { select(data.today+i*1440+TW.hour(time)*60) } label:{
                        HStack {
                            Text(i == 0 ? "今天" : "週"+TW.week(data.today+i*1440))
                            Spacer()
                            Text(prefs.value(temps.min(),.temp)+"    —    "+prefs.value(temps.max(),.temp))
                            Text("›")
                        }.frame(height:42)
                    }
                }
            }.padding(22)
        }
    }
}
struct MinuteStrip:View {
    let series:RainSeries
    let start:Int
    let select:(Int)->Void
    @State var minute = 0
    var body:some View {
        VStack(spacing:6) {
            GeometryReader { g in
                let peak = max(1,series.rates.compactMap{$0}.max() ?? 1)
                ZStack(alignment:.leading) {
                    Path { p in
                        for i in 0..<60 {
                            let v = series.rate(start+i) ?? 0
                            let ht = 3+48*v/peak
                            let dx = g.size.width/60
                            p.addRect(CGRect(x:dx*CGFloat(i),y:56-ht,width:max(1,dx-2),height:ht))
                        }
                    }.fill(foam)
                    Rectangle().fill(gold).frame(width:2,height:56).offset(x:g.size.width*CGFloat(minute)/60)
                }.frame(height:56).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:0).onChanged { value in
                        minute = min(59,max(0,Int(60*value.location.x/g.size.width)))
                    })
            }.frame(height:56)
            HStack {
                Text(TW.time(start+minute)+"  "+num(series.rate(start+minute),precise:true)+" mm/h")
                Spacer()
                Text("+30")
                Spacer()
                Text("+60 分")
            }.font(.caption).foregroundColor(foam)
        }
    }
}
