import SwiftUI
import Foundation

let ink = Color(red:0.035,green:0.19,blue:0.21)
let tide = Color(red:0.02,green:0.40,blue:0.42)
let paper = Color(red:0.968,green:0.972,blue:0.948)
let foam = Color(red:0.64,green:0.91,blue:0.84)
let gold = Color(red:1,green:0.78,blue:0.37)

struct Landscape:View {
    let hour:Hour?
    let minute:Int
    var drift:Double = 0
    var night:Bool { (hour?[.sun] ?? -1) < -4 }
    var body:some View {
        let mist = min(1,(hour?[.cloud] ?? 70)/100)
        let rain = hour?[.rain] ?? 0
        let top = night ? Color(red:0.025,green:0.10,blue:0.18) : Color(red:0.51+mist*0.29,green:0.83+mist*0.05,blue:0.91-mist*0.03)
        let sky = night ? Color(red:0.20,green:0.38,blue:0.44) : Color(red:1,green:0.935,blue:0.75)
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let sx = w*0.765
            let sy = h*(0.48-0.19*max(0,(hour?[.sun] ?? 0)/90))
            ZStack {
                LinearGradient(colors:[top,sky,sky],startPoint:.top,endPoint:.bottom)
                ForEach(0..<6,id:\.self) { j in
                    let s = CGFloat(94+j*31)
                    Circle().fill(night ? Color.white.opacity(0.025) : gold.opacity(0.09))
                        .frame(width:s,height:s).position(x:sx,y:sy)
                }
                Circle().fill(night ? Color.white : Color(red:1,green:0.79,blue:0.39))
                    .frame(width:84,height:84).position(x:sx,y:sy)
                if night {
                    Circle().fill(top).frame(width:80,height:80).position(x:sx+CGFloat(Astro.phase(minute)*126-63),y:sy-10)
                    Path { p in
                        for j in 0..<52 {
                            let x = w*CGFloat((j*31)%97)/97
                            let y = h*CGFloat((j*73)%101)/180
                            p.addEllipse(in:CGRect(x:x,y:y,width:1.7,height:1.7))
                        }
                    }.fill(Color.white.opacity(0.7))
                }
                ForEach(0..<2,id:\.self) { row in
                    Path { p in
                        for j in 0..<6 {
                            let x = CGFloat(j*37-35+row*47)+CGFloat(drift)
                            let y = CGFloat(16.0*sin(Double(j)*0.45+Double(row)))
                            let y0 = h*0.4+CGFloat(row*16)
                            p.addEllipse(in:CGRect(x:x,y:y+y0,width:128,height:CGFloat((j*37)%20+13)))
                        }
                    }.fill(Color.white.opacity((night ? 0.035:0.22)*mist))
                }
                ForEach(0..<5,id:\.self) { k in
                    Ridge(layer:k).fill(ink.opacity(0.18+Double(k)*0.155))
                }
                Path { path in
                    for i in 0..<4 {
                        let x = w*0.56+CGFloat(i*16)
                        let y = h*0.39-CGFloat(i%3*9)
                        path.move(to:CGPoint(x:x-6,y:y-2))
                        path.addQuadCurve(to:CGPoint(x:x,y:y+2),control:CGPoint(x:x-2,y:y-2))
                        path.addQuadCurve(to:CGPoint(x:x+6,y:y-2),control:CGPoint(x:x+2,y:y-3))
                    }
                }.stroke(ink.opacity(0.65),lineWidth:1.3)
                if rain > 0 {
                    Path { p in
                        for j in 0..<Int(min(140,30+rain*26)) {
                            let x = w*CGFloat((j*71)%191)/191
                            let y = (h*CGFloat((j*57)%157)/157+CGFloat(drift*4)).truncatingRemainder(dividingBy:h+1)
                            p.move(to:CGPoint(x:x,y:y))
                            p.addLine(to:CGPoint(x:x-4,y:y+CGFloat(8+rain)))
                        }
                    }.stroke(Color.white.opacity(0.48),lineWidth:1)
                }
                LinearGradient(colors:[ink.opacity(0),ink],startPoint:UnitPoint(x:0.5,y:0.68),endPoint:.bottom)
            }
        }.clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}
struct Ridge:Shape {
    var layer:Int
    func path(in rect:CGRect) -> Path {
        var p = Path()
        p.move(to:CGPoint(x:0,y:rect.height))
        for j in 0...56 {
            let x = Double(j)/56
            let l = Double(layer)
            let side = layer%2 == 0 ? 1-x : x
            let base = 0.51+0.068*l+0.18*side
            let ripple = sin(x*12+l*2.2)*0.043+cos(x*21+l)*0.014+sin(x*53-l)*0.009+cos(x*237+l)*0.004
            p.addLine(to:CGPoint(x:rect.width*x,y:rect.height*(base+ripple)))
        }
        p.addLine(to:CGPoint(x:rect.width,y:rect.height))
        p.closeSubpath()
        return p
    }
}
