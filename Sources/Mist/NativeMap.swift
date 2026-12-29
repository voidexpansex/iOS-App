#if os(iOS)
import SwiftUI
import MapKit

extension Place {
    var coordinate:CLLocationCoordinate2D {CLLocationCoordinate2D(latitude:lat,longitude:lon)}
}
struct NativeMap:View {
    let weather:Weather
    let selected:Int
    let favorites:[Place]
    let radar:Archive?
    @Binding var compare:Bool
    let arrows:Bool
    let model:ModelGrid?
    @Binding var selectedPoint:Place?
    @State private var rect:MKMapRect?
    @State private var divider:CGFloat=0.51
    @State private var position:MapCameraPosition = .automatic
    var demo:Bool {weather.scenario>=0}
    var hasRadar:Bool {
        if demo {return [0,1,2,3,4].contains(weather.scenario) && abs(selected-weather.now)<=120}
        guard let radar,weather.now-radar.last.time<=20 else {return false}
        if selected<weather.now-120 {return false}
        if selected<=radar.last.time {return radar.frame(selected) != nil}
        return weather.rain?.rate(max(selected,weather.now)) != nil && radar.analysis != nil
    }
    var split:Bool {compare && hasRadar && selected>=weather.now && (demo || model?.contains(selected)==true)}
    var body:some View {
        MapReader { proxy in
            Map(position:$position,interactionModes:[.pan,.zoom]) {
                Marker(weather.city.name,coordinate:weather.city.coordinate).tint(tide)
                ForEach(favorites.filter{$0.id != weather.city.id},id:\.id) { p in
                    Marker(p.name,systemImage:"star.fill",coordinate:p.coordinate)
                }
                if let p=selectedPoint { Marker("讀取雨勢",coordinate:p.coordinate).tint(.orange) }
                UserAnnotation()
            }
            .mapStyle(.standard(elevation:.flat,emphasis:.muted))
            .onAppear {
                position = .region(MKCoordinateRegion(center:weather.city.coordinate,latitudinalMeters:108000,longitudinalMeters:108000))
            }
            .onMapCameraChange(frequency:.continuous) { rect=$0.rect }
            .onTapGesture { tap in
                if let c=proxy.convert(tap,from:.local) {
                    selectedPoint=Place(name:"選取座標",county:"",lat:c.latitude,lon:c.longitude)
                }
            }
            .overlay {
                if let rect {
                    Canvas(rendersAsynchronously:true) { context,size in
                        draw(&context,size,rect)
                    }.allowsHitTesting(false)
                }
            }
            .overlay {
                if split {
                    GeometryReader { geo in
                        let x=geo.size.width*divider
                        Rectangle().fill(.white).frame(width:2).position(x:x,y:geo.size.height/2).allowsHitTesting(false)
                        Image(systemName:"arrow.left.and.right").frame(width:44,height:44)
                            .glassEffect(.regular,in:.circle)
                            .position(x:x,y:geo.size.height*0.62)
                            .gesture(DragGesture(minimumDistance:0,coordinateSpace:.named("split")).onChanged { v in
                                divider=min(0.94,max(0.06,v.location.x/geo.size.width))
                            }).accessibilityLabel("比較分界").accessibilityAdjustableAction { d in
                                divider=max(0.06,min(0.94,divider+(d == .increment ? 0.05 : -0.05)))
                            }
                    }.coordinateSpace(name:"split")
                }
            }
        }
        .id(weather.city.id)
    }
    private func draw(_ context:inout GraphicsContext,_ size:CGSize,_ rect:MKMapRect) {
        let bin=model?.frame(selected)
        let dt=Double(selected-weather.now)
        let historic=radar.flatMap { selected<=$0.last.time ? $0.frame(selected):nil }
        let observation=(selected <= (weather.rain?.observed ?? 0))
        let frame=historic ?? radar?.last
        let flow=radar?.analysis
        let leadMinutes=Double(selected-(frame?.time ?? selected))
        let side=max(3.0,size.width/110.0)
        let levels:[Color]=[foam,tide,gold,.orange]
        let show=hasRadar
        guard show || bin != nil else {return}
        for y in stride(from:0.0,to:size.height,by:side) {
            for x in stride(from:0.0,to:size.width,by:side) {
                let p=MKMapPoint(x:rect.minX+rect.width*(x+side/2)/size.width,y:rect.minY+rect.height*(y+side/2)/size.height).coordinate
                let numeric = !show || (split && x>=size.width*divider)
                var rate:Float=0
                if demo {
                    guard [0,2].contains(weather.scenario) else {continue}
                    let dy=p.latitude-weather.city.lat
                    let dx=p.longitude-weather.city.lon-(numeric ? 0.13:0)
                    let delta=dx-(dt-33)*0.009+0.06*sin(10*dy)
                    rate=Float(max(0,1-abs(delta)/(weather.scenario==2 ? 1.2:0.16))*10)
                } else if numeric,let model,let bin {
                    let col=Int(((p.longitude-model.west)/model.step).rounded())
                    let row=Int(((p.latitude-model.south)/model.step).rounded())
                    guard (0..<model.nx).contains(col),(0..<model.ny).contains(row),
                          let v=bin.rate[row*model.nx+col] else {continue}
                    rate=v
                } else if let frame {
                    var gx=0.0,gy=0.0
                    let g=frame.header
                    guard mist_xy(g,p.longitude,p.latitude,&gx,&gy)==1 else {continue}
                    if historic==nil,let flow {
                        gx-=leadMinutes*Double(flow.vx)
                        gy-=leadMinutes*Double(flow.vy)
                    }
                    let i=Int(gx.rounded()),j=Int(gy.rounded())
                    guard i>=0,j>=0,i<Int(g.width),j<Int(g.height) else {continue}
                    let z=frame.grid[j*Int(g.width)+i]
                    if z<=(-99) {
                        if (Int(x/side)+Int(y/side))%5==0 {context.fill(Path(CGRect(x:x,y:y,width:side,height:side)),with:.color(.gray.opacity(0.35)))}
                        continue
                    }
                    rate=mist_rate(z)
                }
                guard rate>=0.3 else {continue}
                let tier=rate>=10 ? 3:rate>=3 ? 2:rate>=1 ? 1:0
                context.fill(Path(CGRect(x:x,y:y,width:side+0.25,height:side+0.25)),with:.color(levels[tier].opacity(0.64)))
            }
        }
        if arrows && !observation && show {
            let dx=demo ? 0.7 : Double(flow?.vx ?? 0)
            let dy=demo ? 0.0 : Double(flow?.vy ?? 0)
            guard abs(dx)+abs(dy)>0.01 else {return}
            for y in [0.24,0.76] {
                var pen=context
                pen.translateBy(x:size.width*(split ? divider:1)/2,y:size.height*y)
                pen.rotate(by:.radians(atan2(-dy,dx)))
                pen.draw(Text("➜").font(.title).foregroundColor(deep),at:CGPoint.zero)
            }
        }
    }
}
extension MistView {
    var wideMap:some View {
        NativeMap(weather:data,selected:time,favorites:prefs.favorites,radar:archive,compare:$comparing,arrows:arrows,model:imported,selectedPoint:$mapPoint)
            .safeAreaInset(edge:.top) {
                HStack {
                    Button("完成") {immersive=false}
                    Spacer()
                    Text((data.scenario>=0 ? "模擬 · ":"")+layer).font(.subheadline)
                    Spacer()
                    Button("現在") {offset=0;playing=false}
                }.padding(14).background(.regularMaterial)
            }
            .safeAreaInset(edge:.bottom) {
                VStack(spacing:9) {
                    Text(data.city.name+"　"+TW.date(time)+"　"+clock(time)).bold()
                    if comparing { Text(comparisonMessage).font(.footnote) }
                    if let p=mapPoint {Text(data.scenario<0 ? pointResult:Weather.demo(data.scenario,p).rainTitle(time)).font(.footnote)}
                    Slider(value:Binding(get:{Double(max(-120,min(120,offset)))},set:{offset=Int($0)}),in:-120...120,step:10)
                    HStack {
                        Button(playing ? "暫停":"播放") {playing.toggle()}
                        Spacer()
                        Button(arrows ? "隱藏箭頭":"顯示箭頭") {arrows.toggle()}
                        Spacer()
                        Button(comparing ? "結束比較":"左右比較") {comparing.toggle()}
                    }.buttonStyle(.glass)
                }.padding(16).background(.regularMaterial)
            }
    }
}
#endif
