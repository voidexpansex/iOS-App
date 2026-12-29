import SwiftUI

struct MistDock:View {
    @Binding var page:Int
    let stop:()->Void
    @GestureState private var touch:CGFloat? = nil
    private let sections = [0,2,5,3]
    private let names = ["今天","雷達","問答","設定"]
    private let signs = ["sun.max","map","bubble.left","gearshape"]
    private var active:Int { sections.firstIndex(of:page) ?? 0 }
#if os(iOS)
    @Environment(\.accessibilityReduceMotion) var reduced
#else
    private let reduced = false
#endif
    func go(_ i:Int) {
        stop()
        page=i
    }
    var body:some View {
        GeometryReader { geo in
            let step = geo.size.width/4
            let x = touch.map { max(step/2,min(geo.size.width-step/2,$0)) } ?? ((CGFloat(active)+0.5)*step)
            let index = Int(x/step)
            ZStack(alignment:.leading) {
                Capsule().fill(ink.opacity(0.09))
                    .frame(width:step*(touch==nil ? 0.78:1.04),height:touch==nil ? 43:48)
                    .position(x:x,y:30)
                HStack(spacing:0) {
                    ForEach(0..<4,id:\.self) { i in
                        let chosen = index==i
                        Button {go(sections[i])} label:{
                            VStack(spacing:3) {
                                Image(systemName:signs[i]+(chosen ? ".fill":"")).font(.system(size:20,weight:.medium))

                            }.frame(width:step,height:60).contentShape(Rectangle())
                                .foregroundColor(chosen ? ink:ink.opacity(0.64))
                        }.accessibilityLabel(names[i])
#if os(iOS)
                        .accessibilityAddTraits(chosen ? .isSelected:[])
#endif
                    }
                }
                if touch != nil {
                    Text(names[index]).font(.subheadline).bold().padding(.horizontal,14).padding(.vertical,7)
                        .background(Capsule().fill(ink)).foregroundColor(paper).position(x:x,y:-18).allowsHitTesting(false)
                }
            }.contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance:6)
                .updating($touch) { v,s,_ in s=v.location.x }
                .onEnded { v in go(sections[max(0,min(3,Int(v.location.x/step)))]) })
#if os(iOS)
            .sensoryFeedback(.selection,trigger:index)
            .animation(reduced || touch != nil ? nil:.snappy(duration:0.27),value:x)
#endif
        }.frame(height:60).padding(.horizontal,30)
    }
}

struct HourlyIcon:View {
    let hour:Hour
    var body:some View {
#if os(iOS)
        Image(systemName:hour.symbol).accessibilityLabel(hour.sky)
#else
        if (hour.code ?? 0)>=50 {
            VStack(spacing:0) {
                Image(systemName:"cloud.fill")
                Path { p in
                    for i in 0...2 {
                        let x=CGFloat(i*5+3)
                        p.move(to:CGPoint(x:x,y:0))
                        p.addLine(to:CGPoint(x:x-1,y:3))
                    }
                }.stroke(Color.primary,lineWidth:1.25).frame(width:15,height:3)
            }.accessibilityLabel(hour.sky)
        } else {
            Image(systemName:(hour[.sun] ?? 1)<0 ? "moon.fill" : hour.symbol).accessibilityLabel(hour.sky)
        }
#endif
    }
}
