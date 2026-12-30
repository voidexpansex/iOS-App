import Foundation

enum Astro {
    static let rad = Double.pi/180
    struct Position {
        let altitude:Double
        let west:Double
    }
    static func altitude(_ t:Int,_ p:Place, moon:Bool = false) -> Double {
        position(t,p,moon:moon).altitude
    }
    static func position(_ t:Int,_ p:Place, moon:Bool = false) -> Position {
        let d = Double(t)/1440 - 10957.5
        let e = 23.439*rad
        let g = (357.529+0.98560028*d)*rad
        var l = (280.459+0.98564736*d+1.915*sin(g)+0.020*sin(2*g))*rad
        var b = 0.0
        if moon {
            l = (218.316+13.176396*d+6.289*sin((134.963+13.064993*d)*rad))*rad
            b = 5.128*rad*sin((93.272+13.229350*d)*rad)
        }
        let ra = atan2(sin(l)*cos(e)-tan(b)*sin(e),cos(l))
        let dec = asin(sin(b)*cos(e)+cos(b)*sin(e)*sin(l))
        let h = (280.46061837+360.98564736629*d+p.lon)*rad-ra
        let height=sin(p.lat*rad)*sin(dec)+cos(p.lat*rad)*cos(dec)*cos(h)
        return Position(altitude:asin(max(-1,min(1,height)))/rad,west:cos(dec)*sin(h))
    }
    static func crossings(_ t:Int,_ p:Place,_ moon:Bool) -> (Int?,Int?) {
        let start = TW.midnight(t)
        var rise:Int?, set:Int?
        func up(_ v:Int) -> Bool { altitude(v,p,moon:moon) > (moon ? 0.125 : -0.833) }
        for j in 0..<24 {
            var a = start+60*j, b = a+60
            let wasUp = up(a)
            if wasUp == up(b) { continue }
            while b-a>1 { let mid = (a+b)/2; if up(mid) == wasUp { a = mid } else { b = mid } }
            if wasUp { set = b } else { rise = b }
        }
        return (rise,set)
    }
    static func phase(_ t:Int) -> Double {
        ((Double(t)/1440-10962.76)/29.530588).truncatingRemainder(dividingBy:1)
    }
}


// Compress the apparent arc into the sky to the right of the temperature readout.
struct SkyPosition {
    let x:Double
    let y:Double
    let opacity:Double
    let crosswind:Double
    init(_ t:Int,_ city:Place,_ row:Hour?) {
        let sun=Astro.position(t,city)
        let night = sun.altitude < -4
        let body = night ? Astro.position(t,city,moon:true):sun
        x=0.735+0.132*body.west
        y=0.485-0.27*sin(max(0,body.altitude)*Astro.rad)
        opacity=min(1,max(0,(body.altitude+(night ? 0.0:0.83))/2))
        if let direction=row?.direction,let speed=row?[.wind] {
            crosswind = -sin(direction*Astro.rad)*max(0,speed)
        } else {crosswind=0}
    }
}
