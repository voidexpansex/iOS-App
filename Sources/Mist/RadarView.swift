import SwiftUI
import Foundation

struct EchoMap:View {
    let data:Weather
    let time:Int
    var compare = false
    var arrow = true
    var zoom = 1.0
    var pick:((Double,Double)->Void)?
    @State private var split = 0.53
    var body:some View {
        GeometryReader { g in
            let w=g.size.width, h=g.size.height
            let x=w*split
            ZStack {
                Color(red:0.75,green:0.86,blue:0.86)
                Path { p in
                    p.move(to:CGPoint(x:w*0.11,y:h))
                    p.addLine(to:CGPoint(x:w*0.25,y:h*0.73))
                    p.addLine(to:CGPoint(x:w*0.27,y:h*0.56))
                    p.addLine(to:CGPoint(x:w*0.38,y:h*0.25))
                    p.addLine(to:CGPoint(x:w*0.42,y:0))
                    p.addLine(to:CGPoint(x:w,y:0));p.addLine(to:CGPoint(x:w,y:h));p.closeSubpath()
                }.fill(Color(red:0.91,green:0.91,blue:0.80))
                Path { p in
                    for i in 0..<12 {
                        let dx = CGFloat(i)*w/18
                        p.move(to:CGPoint(x:w*0.44+dx,y:0))
                        p.addCurve(to:CGPoint(x:w*0.32+dx,y:h),control1:CGPoint(x:w*0.61+dx,y:h*0.37),control2:CGPoint(x:w*0.12+dx,y:h*0.65))
                    }
                }.stroke(tide.opacity(0.2),lineWidth:1.2)
                if data.scenario>=0 && abs(time-data.now)<=120 && ![5,6,7].contains(data.scenario) {
                    let dt = time-data.now
                    ForEach(0..<(compare ? 2:1),id:\.self) { k in
                        if [0,2].contains(data.scenario) {
                            ZStack {
                            ForEach(0..<4,id:\.self) { j in
                                let cx = w*(0.50+Double(dt-33)*0.009*zoom+Double(k)*0.16)
                                let rx = w*zoom*(0.18-Double(j)*0.032)
                                Path { p in
                                    for a in 0..<9 {
                                        let xx = cx+sin(Double(a)*0.8)*w*0.072
                                        let yy = h*Double(a)/8-h*0.14
                                        p.addEllipse(in:CGRect(x:xx-rx,y:yy,width:rx*2,height:h*0.35))
                                    }
                                }.fill([foam,tide,gold,Color.orange][j].opacity(0.77))
                            }
                            }.mask(Rectangle().frame(width:compare ? (k == 0 ? x:w-x):w).position(x:compare ? (k == 0 ? x/2:x+(w-x)/2):w/2,y:h/2))
                        }
                    }
                    if compare {
                        Color.white.opacity(0.29).frame(width:w-x).position(x:(x+w)/2,y:h/2)
                    }
                    if arrow && [0,2].contains(data.scenario) {
                        Text("→    →    →").font(.title).bold().position(x:w*0.4,y:h*0.28)
                    }
                }
                VStack(spacing:4) {
                    Circle().fill(ink).frame(width:13,height:13).overlay(Circle().stroke(Color.white,lineWidth:3))
                    Text(data.city.name).font(.caption).bold().padding(4).background(paper)
                }
                if compare {
                    Rectangle().fill(ink).frame(width:2).position(x:x,y:h/2)
                    Text("↔").bold().frame(width:44,height:44).background(Circle().fill(paper)).position(x:x,y:h*0.68)
                }
            }.clipped().contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged { a in
                    if compare {split = min(0.94,max(0.06,a.location.x/w))}
                }.onEnded { a in
                    if !compare {pick?((a.location.x/w-0.5)/zoom,(0.5-a.location.y/h)/zoom)}
                })
        }
    }
}
extension MistView {
    var validEcho:Bool {
#if os(iOS)
        if data.scenario<0 {
            guard let archive, data.now-archive.last.time<=20,offset >= -120 else {return false}
            if time<=archive.last.time {return archive.frame(time) != nil}
            return data.rain?.rate(max(time,data.now)) != nil && archive.analysis != nil
        }
#endif
        return data.rain != nil && data.now-(data.rain?.observed ?? 0)<=20 && abs(offset)<=120
    }
    var layer:String {
#if os(iOS)
        if data.scenario<0 {
            if validEcho, let a=archive,let f=a.frame(time),time<=a.last.time {return clock(f.time)+" 回波 · dBZ"}
            if !validEcho,let b=imported?.frame(time) {return "ECMWF "+clock(b.start)+"–"+clock(b.end)+" · mm/h"}
        }
#endif
        if !validEcho { return "無對應雷達 · 不外推" }
        return time <= (data.rain?.observed ?? 0) ? "歷史回波 · dBZ":"雷達外推 · mm/h"
    }
    var mapPanel:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text(layer).bold()
                Spacer()
#if os(iOS)
                Button("全螢幕") {immersive=true}
#endif
                Button(showLegend ? "收合圖例":"圖例") { showLegend.toggle() }
            }
#if os(iOS)
            NativeMap(weather:data,selected:time,favorites:prefs.favorites,radar:archive,compare:$comparing,arrows:arrows,model:imported,selectedPoint:$mapPoint)
                .frame(height:390)
#else
            EchoMap(data:data,time:time,compare:comparing && offset>=0 && validEcho,arrow:arrows,zoom:zoom,pick:{ x,y in
                mapPoint=Place(name:"選取座標",county:"",lat:data.city.lat+y,lon:data.city.lon+x)
            }).frame(height:328)
            HStack {
                Button("縮小") {zoom=max(0.65,zoom-0.3)}
                Spacer()
                Text("模擬示意範圍 · \(num(zoom,precise:true)) 倍").font(.caption)
                Spacer()
                Button("放大") {zoom=min(3,zoom+0.3)}
            }
#endif
#if os(iOS)
            if data.scenario<0 {
                if let model=imported {
                    Text("ECMWF Open Data · "+TW.date(model.issue)+" "+clock(model.issue)+" 起報 · 時段平均").font(.caption)
                    ScrollView(.horizontal) {
                        HStack {
                            ForEach(model.frames,id:\.start) { b in
                                Button(TW.date(b.start)+" "+clock(b.start)+"–"+clock(b.end)) {
                                    offset=max(0,b.start-data.now);playing=false
                                }.buttonStyle(.bordered).disabled(b.end<=data.now)
                            }
                        }
                    }
                }
                if let a=archive {
                    HStack {
                        Button("最新觀測  "+clock(a.last.time)){offset=a.last.time-data.now;playing=false}
                        Spacer()
                        Text("斜紋為缺測").font(.caption)
                    }
                }
            }
#endif
            if showLegend {
                HStack {
                    Text("弱")
                    ForEach(0..<4,id:\.self) { i in
                        Rectangle().fill([foam,tide,gold,Color.orange][i]).frame(height:7)
                    }
                    Text("強")
                    Text(layer.contains("dBZ") ? "15–45 dBZ":"0.3–10+ mm/h")
                }.font(.caption)
            }
            if abs(offset)>120 { Text("所選時間超過雷達範圍。回到現在可重新播放。").font(.caption) }
            Slider(value:Binding(get:{Double(min(120,max(-120,offset)))},set:{offset=Int($0)}),in:-120...120,step:10)
            HStack {
                Button("−10 分") {offset=min(120,max(-120,offset-10))}
                Spacer()
                Button(playing ? "暫停":"播放") { playing.toggle() }
                Spacer()
                Button("+10 分") {offset=max(-120,min(120,offset+10))}
                Spacer()
                Button("現在") { offset=0;playing=false }
            }.frame(minHeight:44)
            HStack {
                Button(arrows ? "隱藏移動箭頭":"顯示移動箭頭") {arrows.toggle()}
                Spacer()
                Button(comparing ? "結束比較":"左右比較") {comparing.toggle()}
            }.frame(minHeight:44)
            if comparing {
                Text(comparisonMessage).font(.subheadline)
            }
            if let point=mapPoint {
                Text("選取位置  "+num(point.lat,precise:true)+"°N  "+num(point.lon,precise:true)+"°E")
#if os(iOS)
                if data.scenario < 0 {
                    Text(pointResult)
                } else { Text(Weather.demo(data.scenario,point).rainTitle(time)) }
#else
                Text(Weather.demo(data.scenario,point).rainTitle(time))
#endif
            }
            if let r=data.rain { Text("最新觀測 "+clock(r.observed)+" · 箭頭為回波移動方向").font(.caption) }
            if offset>=0 { Text(data.rainTitle(time)).bold() }
        }.padding(18)
    }
    var comparisonMessage:String {
        if !validEcho || offset<0 {return "沒有共同的外推有效時間。"}
        if data.scenario >= 0 {return "左  模擬雷達外推　右  模擬模式\n共同時間 "+clock(time)+" · mm/h"}
#if os(iOS)
        if let model=imported,model.contains(time) {return "左 QPESUMS 外推  /  右 ECMWF · mm/h"}
#endif
        return "此時無共同的空間模式格網。單點預報不顯示為圖層。"
    }
}
