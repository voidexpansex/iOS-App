#if os(iOS)
import Foundation

struct Gauge {
    var amount:Double,km:Double,elevation:Double?,at:Int
}
struct Frame {
    let header:GridInfo
    let grid:[Float]
    var time:Int {Int(header.valid)}
    static func read(_ xml:Data) throws -> Frame {
        var source=xml
        source.append(0)
        var g=GridInfo()
        var buffer=[Float](repeating:-999,count:1024*1024)
        let count=source.withUnsafeBytes { raw -> Int32 in
            mist_decode(raw.bindMemory(to:CChar.self).baseAddress,&g,&buffer,1024*1024)
        }
        guard count>0,g.issued<=Web.now else {throw Fault.bad}
        return Frame(header:g,grid:Array(buffer.prefix(Int(count))))
    }
}
struct Archive {
    var frames:[Frame]
    var analysis:Motion?
    var last:Frame {frames[frames.count-1]}
    func frame(_ t:Int)->Frame? {frames.last{$0.time<=t && t-$0.time<10}}
    static func disagreement(_ local:[Float],_ translated:[Float]?) -> Int {
        guard let translated else {return 30}
        let threshold:Float=0.3
        var count=0
        for i in 0..<min(61,min(local.count,translated.count)) {
            let a=local[i],b=translated[i]
            guard a>=0,b>=0 else {continue}
            if (a>=threshold) != (b>=threshold) {count+=1}
        }
        return count
    }
    func estimate(at c:Place,now:Int,gauge:Gauge?=nil,elevation:Double?=nil)->(RainSeries,Motion)? {
        var x=0.0,y=0.0
        let hdr=last.header
        let group=frames.suffix(12)
        guard group.count>=6,mist_xy(hdr,c.lon,c.lat,&x,&y)==1 else {return nil}
        let samples=group.flatMap{$0.grid}, times=group.map{$0.header.valid}
        let dz=(gauge?.elevation).flatMap {station in elevation.map{station-$0}} ?? 10000
        func series(_ mode:Int32)->([Float],Motion)? {
            var motion=Motion()
            var rate=[Float](repeating:-1,count:121)
            let age=Int32(now-(gauge?.at ?? now))
            let err=mist_predict(samples,hdr.width,hdr.height,times,Int32(times.count),Int64(now),x,y,mode,
                                 gauge?.amount ?? -1,gauge?.km ?? -1,dz,age,&motion,&rate,121)
            return err==0 ? (rate,motion):nil
        }
        guard let (v,m)=series(2),v[0]>=0 else {return nil}
        let translated=series(1)?.0
        let difference=Self.disagreement(v,translated)
        let weak=difference>=12 || m.scatter>0.15
        let spread=min(24,5+Int(m.scatter*30)+difference/3)
        let confidence=(weak ? "分歧大，僅供參考":"走向較一致，尚未校準")+" · 延遲 \(now-last.time) 分"
        let rates:[Double?]=v.enumerated().map {i,x in (weak && i>60) || x<0 ? nil:Double(x)}
        return (RainSeries(observed:last.time,base:now,rates:rates,spread:spread,confidence:confidence),m)
    }
}
actor RadarStore {
    static let shared=RadarStore()
    private var cache=[Int:Frame]()
    private let host="https://opendata.cwa.gov.tw"
    func clear() { cache.removeAll() }
    func optional(_ key:String) async -> (Archive?,String) {
        if key.isEmpty {return (nil,"缺少金鑰")}
        do { return (try await fetch(key),"") }
        catch {return (nil,Fault.reason(error))}
    }
    func fetch(_ key:String) async throws -> Archive {
        let json=try await Web.json(host+"/historyapi/v1/getMetadata/O-A0059-001",["Authorization":key])
        let list=json.mapAt("dataset").mapAt("resources").mapAt("resource").mapAt("data").list("time")
        let df=ISO8601DateFormatter()
        var paths=[Int:String]()
        let now=Web.now
        for item in list {
            guard let date=df.date(from:item.str("DateTime")),let u=URLComponents(string:item.str("ProductURL")),
                  u.scheme=="https",u.host=="opendata.cwa.gov.tw",u.path.hasPrefix("/historyapi/v1/getData/O-A0059-001/"),
                  u.path.dropFirst("/historyapi/v1/getData/O-A0059-001/".count).allSatisfy({$0.isNumber || $0=="/"}) else {continue}
            let t=Int(date.timeIntervalSince1970/60)
            if now>=t, now-t<=144 {paths[t]=u.path}
        }
        guard let newest=paths.keys.max() else {throw Fault.missing}
        guard now-newest<=20 else {throw Fault.old}
        cache=cache.filter{now-$0.key<155}
        var frames=[Frame]()
        for t in paths.keys.sorted(by:>).prefix(13) {
            try Task.checkCancellation()
            if let f=cache[t] {frames.append(f);continue}
            guard let path=paths[t] else {continue}
            do {
                let raw=try await Web.get(host+path,["Authorization":key])
                let f=try Frame.read(raw)
                guard f.time==t else {continue}
                frames.append(f)
                cache[t]=f
            } catch Fault.blocked {throw Fault.blocked}
              catch {if t==newest { throw error }}
        }
        guard frames.count>=6,let hdr=frames.first?.header,frames.allSatisfy({
            let h=$0.header
            return h.width==hdr.width && h.height==hdr.height && h.step==hdr.step && h.lat==hdr.lat && h.lon==hdr.lon
        }) else {throw Fault.missing}
        return Archive(frames:frames.reversed())
    }
}
struct ModelGrid:Codable {
    struct Bin:Codable {
        let start:Int,end:Int
        let rate:[Float?]
    }
    let source:String,unit:String
    let issue:Int,nx:Int,ny:Int
    let west:Double,south:Double,step:Double
    let frames:[Bin]
    func contains(_ t:Int)->Bool {frame(t) != nil}
    func frame(_ t:Int)->Bin? {frames.first{$0.start<=t && t<$0.end}}
    static func read(_ data:Data) throws ->ModelGrid {
        guard data.count<=12_000_000 else {throw Fault.bad}
        let m=try JSONDecoder().decode(ModelGrid.self,from:data)
        guard m.source=="ECMWF Open Data",m.unit=="mm/h",m.issue>0,m.issue<=Web.now,
              (2...512).contains(m.nx),(2...512).contains(m.ny),m.step>0,m.step<=1,
              (90...125).contains(m.west),(0...30).contains(m.south),m.frames.count<=84,!m.frames.isEmpty else {throw Fault.bad}
        var end=m.issue
        for b in m.frames {
            guard b.start>=end,b.end>b.start,b.end<=m.issue+5040,b.rate.count==m.nx*m.ny,
                  b.rate.allSatisfy({$0.map{$0>=0 && $0<=600} ?? true}) else {throw Fault.bad}
            end=b.end
        }
        return m
    }
}
#endif
