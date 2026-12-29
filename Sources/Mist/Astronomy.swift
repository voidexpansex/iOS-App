import Foundation

enum Astro {
    static let rad = Double.pi/180
    static func altitude(_ t:Int,_ p:Place, moon:Bool = false) -> Double {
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
        return asin(sin(p.lat*rad)*sin(dec)+cos(p.lat*rad)*cos(dec)*cos(h))/rad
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
