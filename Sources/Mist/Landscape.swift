import SwiftUI
import Foundation

let deep = Color(red:0.034,green:0.16,blue:0.205)
let foam = Color(red:0.60,green:0.892,blue:0.888)
let gold = Color(red:1,green:0.78,blue:0.37)
#if os(iOS)
import UIKit
let ink = Color(uiColor:.label)
let paper = Color(uiColor:.systemBackground)
let field = Color(uiColor:.secondarySystemBackground)
let tide = Color(uiColor:UIColor { traits in
    if traits.accessibilityContrast == .high { return .label }
    return traits.userInterfaceStyle == .dark ? .systemMint:UIColor(red:0.0,green:0.36,blue:0.41,alpha:1)
})
let onTint = paper
#else
let paper = Color(red:0.963,green:0.976,blue:0.98)
let ink = deep
let field = Color.white
let onTint = Color.white
let tide = Color(red:0,green:0.365,blue:0.41)
#endif

struct Landscape:View {
    let hour:Hour?
    let minute:Int
    var animated:Bool
    let position:SkyPosition
#if os(iOS)
    @Environment(\.scenePhase) var scene
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var origin=Date()
    @State private var shiftTime = Date.distantPast
    @State var visible = false
    var live:Bool {
        animated && !reduced && visible && scene == .active && !ProcessInfo.processInfo.isLowPowerModeEnabled && ProcessInfo.processInfo.thermalState.rawValue < 2
    }
#endif
    var body:some View {
#if os(iOS) && !MIST_NO_METAL
        TimelineView(.animation(minimumInterval:(hour?[.rain] ?? 0)>0 ? 1/24:1/12,paused:!live)) { tick in
            Sky(hour:hour,minute:minute,position:position,drift:live ? tick.date.timeIntervalSince(origin):0,
                shift:live ? max(0,1-tick.date.timeIntervalSince(shiftTime)/0.85):0)
        }.onChange(of:minute/60) { shiftTime=Date() }.onAppear { visible=true }.onDisappear { visible=false }
#else
        Sky(hour:hour,minute:minute,position:position,drift:0)
#endif
    }
}

struct Sky:View {
    let hour:Hour?
    let minute:Int
    let position:SkyPosition
    var drift:Double
    var shift:Double = 0
    var night:Bool { (hour?[.sun] ?? 1) < -4 }
    static func zenith(_ hour:Hour?) -> Color {
        if (hour?[.sun] ?? 1) < -4 {return Color(red:0.037,green:0.077,blue:0.157)}
        let c = (hour?[.cloud] ?? 60)/100
        return Color(red:0.43+c*0.28,green:0.755+c*0.04,blue:0.94-c*0.087)
    }
    var body:some View {
        let mist = min(1,(hour?[.cloud] ?? 70)/100)
        let rain = (hour?.code ?? 0)>=50 ? (hour?[.rain] ?? 0):0
        let top = Self.zenith(hour)
        let alt = (hour?[.sun] ?? 0)/90
        let light = night ? Color(red:0.19,green:0.31,blue:0.48):Color(red:1,green:0.925-mist*0.035,blue:0.77+mist*0.05)
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let sx = w*position.x
            let sy = h*position.y
            ZStack {
                LinearGradient(colors:[top,top,light,light],startPoint:UnitPoint(x:0.5,y:-0.27),endPoint:UnitPoint(x:0.5,y:0.91))
#if os(iOS) && !MIST_NO_METAL
                Rectangle().fill(Color.white)
                    .colorEffect(ShaderLibrary.terrain(.float2(g.size),.float(drift),.float(mist),.float(rain),
                        .float2(CGPoint(x:sx,y:sy)),.float(alt),.float(Astro.phase(minute)),
                        .float(position.crosswind),.float(hour?[.visibility] ?? 25),.float(shift),.float(position.opacity)))
#else
                RadialGradient(colors:[Color.white.opacity(night ? 0.32:0.98),gold.opacity(night ? 0:0.32),light.opacity(0)],center:UnitPoint(x:position.x,y:position.y),startRadius:8,endRadius:134)
                    .opacity(position.opacity)

                if night {

                    Path { p in
                        for j in 0..<54 {
                            let x = w*CGFloat((j*31)%97)/97
                            let y = h*CGFloat((j*73)%101)/181
                            p.addEllipse(in:CGRect(x:x,y:y,width:1.6,height:1.6))
                        }
                    }.fill(Color.white.opacity(0.68))
                }
                Moon(phase:night ? Astro.phase(minute):0.5)
                    .fill(night ? Color(red:0.99,green:0.965,blue:0.843):Color.white)
                    .frame(width:49,height:49).position(x:sx,y:sy)
                    .opacity((rain>0 ? 0.12:0.97)*position.opacity)
                ForEach(0..<5,id:\.self) { row in
                    let white = night ? Color(red:0.35,green:0.44,blue:0.59):Color.white
                    let shade = night ? top:Color(red:0.32,green:0.46,blue:0.60)
                    Bank(layer:row).fill(LinearGradient(colors:[white,white.opacity(0.8),shade.opacity(0.37),white.opacity(0.09),white.opacity(0)],startPoint:.top,endPoint:.bottom))
                        .frame(height:h*0.37).opacity((night ? 0.5:0.76)*mist)
                        .position(x:w/2,y:h*(0.25+Double(row)*0.102))
                }
                ForEach(0..<4,id:\.self) { k in
                    Ridge(layer:k).fill(LinearGradient(colors:[deep.opacity(0.17+Double(k)*0.178),light.opacity(0.15),deep],startPoint:.top,endPoint:.bottom))
                }
                if rain > 0 {
                    Path { p in
                        for j in 0..<Int(min(160,36+rain*32)) {
                            let x = w*CGFloat((j*71)%191)/191
                            let y = h*CGFloat((j*57)%157)/157
                            p.move(to:CGPoint(x:x,y:y))
                            let slope=max(-0.5,min(0.5,position.crosswind*0.02))
                            p.addLine(to:CGPoint(x:x+slope*(8+rain),y:y+CGFloat(8+rain)))
                        }
                    }.stroke(Color.white.opacity(0.46),lineWidth:0.8)
                }
#endif
                LinearGradient(colors:[(night ? Color.black:Color.white).opacity(0.13),Color.clear],startPoint:.leading,endPoint:.trailing)
                LinearGradient(colors:[deep.opacity(0),deep.opacity(0.73),deep],startPoint:UnitPoint(x:0.5,y:0.56),endPoint:.bottom)
            }
        }.clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}
struct Moon:Shape {
    var phase:Double
    func path(in rect:CGRect)->Path {
        var p=Path()
        let right = phase<0.5 ? 1.0 : -1.0
        for j in 0...64 {
            let angle=Double(j)*Double.pi/32
            let dx=sin(angle)*right*(j>32 ? -cos(phase*2*Double.pi):1)
            let dot=CGPoint(x:rect.midX+dx*rect.width/2,y:rect.midY-cos(angle)*rect.height/2)
            if j==0 {p.move(to:dot)} else {p.addLine(to:dot)}
        }
        p.closeSubpath()
        return p
    }
}
struct Bank:Shape {
    var layer:Int
    func path(in rect:CGRect) -> Path {
        var p = Path()
        let l = Double(layer)
        p.move(to:CGPoint(x:0,y:rect.height))
        for j in 0...68 {
            let x=Double(j)/68
            let swell=cos(6*x+2.41*l)*0.137+sin(17*x-3.1*l)*0.076
            let tops=abs(cos(10*x+1.9*l))*0.1+abs(sin(36*x-l))*0.043
            let edge=0.34+swell-tops+cos(102*x+l)*0.012
            p.addLine(to:CGPoint(x:x*rect.width,y:edge*rect.height))
        }
        p.addLine(to:CGPoint(x:rect.width,y:rect.height))
        p.closeSubpath()
        return p
    }
}
struct Ridge:Shape {
    var layer:Int
    func path(in rect:CGRect) -> Path {
        var p = Path()
        p.move(to:CGPoint(x:0,y:rect.height))
        for j in 0...53 {
            let x = Double(j)/53
            let l = Double(layer)
            let side = layer%2 == 0 ? 1-x : x
            let base = 0.51+0.087*l+0.159*side
            let ripple = sin(x*12+l*2.2)*0.043+cos(x*21+l)*0.014+sin(x*53-l)*0.01+cos(x*237+l)*0.006
            p.addLine(to:CGPoint(x:rect.width*x,y:rect.height*(base+ripple)))
        }
        p.addLine(to:CGPoint(x:rect.width,y:rect.height))
        p.closeSubpath()
        return p
    }
}
