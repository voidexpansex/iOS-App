#if os(iOS)
import Foundation
import CoreLocation

typealias Object = [String:Any]
extension Dictionary where Key==String, Value==Any {
    func mapAt(_ key:String)->Object {self[key] as? Object ?? [:]}
    func list(_ key:String)->[Object] {self[key] as? [Object] ?? []}
    func str(_ key:String)->String {self[key] as? String ?? ""}
    func number(_ key:String)->Double? {
        let d = (self[key] as? NSNumber)?.doubleValue ?? Double(str(key))
        guard let d, d.isFinite, d > -90, d < 1e7 else {return nil}
        return d
    }
}
enum Fault:String,Error {
    case blocked="未授權，請驗證金鑰", bad="格式或單位異常", missing="無適用資料", old="觀測過舊", network="網路連線失敗", timeout="連線逾時", limit="請求過多", credential="鑰匙圈無法寫入"
    static func reason(_ e:Error)->String {
        if let fault=e as? Fault {return fault.rawValue}
        if (e as? URLError)?.code == .timedOut {return timeout.rawValue}
        return network.rawValue
    }
}
struct Reading {
    var reports:[Report]=[]
    var gauge:Gauge?
    var air:Double?
    var message:String
}
enum Web {
    static var now:Int {Int(Date().timeIntervalSince1970/60)}
    static let session:URLSession = {
        let c=URLSessionConfiguration.ephemeral
        c.urlCache=nil
        c.httpShouldSetCookies=false
        c.timeoutIntervalForRequest=14
        c.timeoutIntervalForResource=28
        c.httpMaximumConnectionsPerHost=3
        return URLSession(configuration:c)
    }()
    static func get(_ path:String,_ params:[String:String]) async throws -> Data {
        guard var url=URLComponents(string:path),url.scheme=="https",
              ["opendata.cwa.gov.tw","data.moenv.gov.tw","api.open-meteo.com"].contains(url.host ?? "") else {throw Fault.bad}
        url.queryItems=params.map{URLQueryItem(name:$0.key,value:$0.value)}
        guard let link=url.url else {throw Fault.bad}
        let (data,response)=try await session.data(from:link)
        try Task.checkCancellation()
        guard let r=response as? HTTPURLResponse else {throw Fault.network}
        if r.statusCode==401 || r.statusCode==403 {throw Fault.blocked}
        if r.statusCode==429 {throw Fault.limit}
        guard r.statusCode==200,data.count<=18_000_000 else {throw Fault.network}
        return data
    }
    static func json(_ path:String,_ params:[String:String]) async throws -> Object {
        let d=try await get(path,params)
        guard let obj=try? JSONSerialization.jsonObject(with:d) as? Object else {throw Fault.bad}
        if obj.str("success")=="false" || obj["error"] != nil || obj.str("message").contains("api_key") {throw Fault.blocked}
        return obj
    }
    static func timestamp(_ v:String)->Int? {
        guard let date=ISO8601DateFormatter().date(from:v) else {return nil}
        return Int(date.timeIntervalSince1970/60)
    }
    static let columns="temperature_2m,apparent_temperature,precipitation,precipitation_probability,weather_code,uv_index,visibility,pressure_msl,relative_humidity_2m,dew_point_2m,wind_speed_10m,wind_direction_10m,wind_gusts_10m,cloud_cover,cloud_cover_low,cloud_cover_mid,cloud_cover_high"
    static func hourly(_ c:Place) async throws ->Weather {
        let obj=try await json("https://api.open-meteo.com/v1/forecast",["latitude":String(c.lat),"longitude":String(c.lon),"hourly":columns,"timezone":"Asia/Taipei","past_days":"1","forecast_days":"7","timeformat":"unixtime"])
        return try decode(obj,c,now)
    }
    static func decode(_ obj:Object,_ c:Place,_ stamp:Int)throws -> Weather {
        let unit=obj.mapAt("hourly_units")
        let units=["°C","°C","mm","%","wmo code","","m","hPa","%","°C","km/h","°","km/h","%","%","%","%"]
        let cols=columns.components(separatedBy:",")
        let table=obj.mapAt("hourly")
        guard obj.number("utc_offset_seconds")==28800,unit.str("time")=="unixtime",
              zip(cols,units).allSatisfy({ unit[$0.0] as? String == $0.1 }),
              let time=table["time"] as? [Int],!time.isEmpty, time.count<256 else {throw Fault.bad}
        var w=Weather(city:c,now:stamp,fetched:stamp,scenario:-1)
        w.elevation=obj.number("elevation")
        for (i,t) in time.enumerated() {
            guard t%3600==0,i==0 || t-time[i-1]==3600 else {throw Fault.bad}
            // Accumulation and probability end at the supplied timestamp.
            func v(_ col:Int)->Double? {
                let j = (col==2 || col==3) ? i+1:i
                guard let arr=table[cols[col]] as? [Any], j<arr.count,let x=arr[j] as? NSNumber,x.doubleValue.isFinite else {return nil}
                return x.doubleValue
            }
            let vector:[Double?]=[v(0),v(1),v(2),v(5),v(6).map{$0/1000},v(7),v(8),v(9),v(10),v(13),nil,Astro.altitude(t/60,c)]
            w.hours.append(Hour(start:t/60,values:vector,chance:v(3),gust:v(12),direction:v(11),low:v(14),middle:v(15),high:v(16),code:v(4).map{Int($0)}))
        }
        guard w.hour(stamp) != nil else {throw Fault.old}
        w.status=["Open-Meteo · Best Match 模式 · "+TW.time(stamp)+" 取得"]
        return w
    }
    static func cwa(_ product:String,_ key:String,town:String?=nil) async throws -> Object {
        var args=["Authorization":key,"format":"JSON"]
        args["LocationName"]=town
        let object=try await json("https://opendata.cwa.gov.tw/api/v1/rest/datastore/"+product,args)
        let records=object.mapAt("records")
        guard !records.isEmpty else {throw Fault.bad}
        return records
    }
    static func warning(_ city:Place,_ key:String) async throws ->Reading {
        let obj=try await cwa("W-C0033-001",key)
        guard !city.county.isEmpty,let location=obj.list("location").first(where:{$0.str("locationName")==city.county}) else {throw Fault.missing}
        let list=location.mapAt("hazardConditions").list("hazards")
        let reports=list.compactMap { evt ->Report? in
            let info=evt.mapAt("info"),valid=evt.mapAt("validTime")
            guard let a=timestamp(valid.str("startTime")),let b=timestamp(valid.str("endTime")),b>a,!info.str("phenomena").isEmpty else {return nil}
            return Report(source:"中央氣象署",label:"警特報",text:city.county+" "+info.str("phenomena")+info.str("significance"),start:a,end:b,issued:timestamp(valid.str("issueTime")),link:"https://www.cwa.gov.tw/V8/C/P/Warning.html")
        }
        guard !reports.isEmpty || list.isEmpty && location["hazardConditions"] != nil else {throw Fault.bad}
        return Reading(reports:reports,message:"氣象署警特報 · "+city.county+" · "+TW.time(now)+" 查詢，取得 \(reports.count) 筆")
    }
    static let counties="宜蘭縣 桃園市 新竹縣 苗栗縣 彰化縣 南投縣 雲林縣 嘉義縣 屏東縣 臺東縣 花蓮縣 澎湖縣 基隆市 新竹市 嘉義市 臺北市 高雄市 新北市 臺中市 臺南市 連江縣 金門縣".components(separatedBy:" ")
    static func town(_ city:Place,_ key:String,_ week:Bool) async throws ->Reading {
        guard let code=counties.firstIndex(of:city.county) else {throw Fault.missing}
        let id=String(format:"F-D0047-%03d",code*4+(week ? 3:1))
        let name=city.district.isEmpty ? city.name:city.district
        let obj=try await cwa(id,key,town:name)
        return try townForecast(obj,name,id)
    }
    static func townForecast(_ obj:Object,_ name:String,_ id:String) throws ->Reading {
        let towns=obj.list("Locations").flatMap{$0.list("Location")}
        guard let loc=towns.first(where:{$0.str("LocationName")==name}) else {throw Fault.missing}
        var reports=[Report]()
        for e in loc.list("WeatherElement") where e.str("ElementName").contains("降雨機率") {
            for item in e.list("Time") {
                guard let a=timestamp(item.str("StartTime")),let b=timestamp(item.str("EndTime")),[180,720].contains(b-a),
                      let pop=item.list("ElementValue").first?.number("ProbabilityOfPrecipitation"),(0...100).contains(pop) else {continue}
                reports.append(Report(source:"氣象署 "+id,label:"鄉鎮預報",text:name+" \( (b-a)/60 ) 小時降雨機率 "+num(pop)+"%",start:a,end:b,reading:pop))
            }
        }
        guard !reports.isEmpty else {throw Fault.missing}
        return Reading(reports:reports,message:id+" · "+name+" · \(reports.count) 個時段")
    }
    static func station(_ city:Place,_ key:String,_ rain:Bool) async throws ->Reading {
        let obj=try await cwa(rain ? "O-A0002-001":"O-A0003-001",key)
        let formatter=ISO8601DateFormatter()
        var closest:Reading?
        var km=rain ? 20.0:50.0
        for s in obj.list("Station") {
            let geo=s.mapAt("GeoInfo")
            guard let p=geo.list("Coordinates").first(where:{$0.str("CoordinateName")=="WGS84"}),
                  let lat=p.number("StationLatitude"),let lon=p.number("StationLongitude"),
                  let date=formatter.date(from:s.mapAt("ObsTime").str("DateTime")) else {continue}
            let t=Int(date.timeIntervalSince1970/60)
            let range=city.distance(lat,lon)
            let result=rain ? s.mapAt("RainfallElement").mapAt("Past10Min").number("Precipitation"):s.mapAt("WeatherElement").number("AirTemperature")
            guard range<km,let value=result,(rain ? 0...500 : -40...55).contains(value),t<=now,now-t<(rain ? 16:61) else {continue}
            km=range
            let station=Place(name:s.str("StationName"),county:city.county,lat:lat,lon:lon)
            let label="氣象署 "+station.name+" · "+num(km,precise:true)+" km"
            let reading=(rain ? "過去 10 分鐘 ":"觀測 ")+num(value,precise:true)+(rain ? " mm":"°C")
            let report=Report(source:label,label:rain ? "降雨":"氣溫",text:reading,start:t,end:t+(rain ? 16:61),coordinate:station)
            closest=Reading(reports:[report],gauge:rain ? Gauge(amount:value,km:km,elevation:geo.number("StationAltitude"),at:t):nil,message:label+" · "+TW.time(t)+" "+reading)
        }
        guard let closest else {throw Fault.missing}
        return closest
    }
    static func airJSON(_ key:String) async throws ->[Object] {
        let obj=try await json("https://data.moenv.gov.tw/api/v2/aqx_p_432",["api_key":key,"format":"json","limit":"1000"])
        let records=obj.list("records")
        guard !records.isEmpty else {throw Fault.blocked}
        return records
    }
    static func pollution(_ city:Place,_ key:String) async throws -> Reading {
        let records=try await airJSON(key)
        var out:Reading?, radius=40.0
        let df=DateFormatter()
        df.locale=Locale(identifier:"en_US_POSIX")
        df.timeZone=TimeZone(identifier:"Asia/Taipei")
        for s in records {
            guard let lat=s.number("latitude"),let lon=s.number("longitude"),let aqi=s.number("aqi"),aqi>=0 else {continue}
            let stamp=s.str("publishtime").replacingOccurrences(of:"-",with:"/")
            df.dateFormat=stamp.count==16 ? "yyyy/MM/dd HH:mm":"yyyy/MM/dd HH:mm:ss"
            guard let date=df.date(from:stamp) else {continue}
            let start=Int(date.timeIntervalSince1970/60)
            let d=city.distance(lat,lon)
            guard d<radius, now>=start,now-start<90 else {continue}
            radius=d
            let info="環境部 "+s.str("sitename")+" · "+num(d,precise:true)+" km"
            let units=["μg/m³","μg/m³","ppb","ppb","ppb","ppm"]
            let pollutants=zip(["pm2.5","pm10","o3","no2","so2","co"],units).map { name,u in
                let v=s.number(name).flatMap{$0>=0 ? String($0):nil}
                return name.uppercased()+" "+(v ?? "—")+" "+u
            }
            let caption="AQI "+num(aqi)+" · "+s.str("status")+" "+s.str("pollutant")+"\n"+pollutants.joined(separator:"　")
            let report=Report(source:info,label:"空氣品質",text:caption,start:start,end:start+90,coordinate:Place(name:s.str("sitename"),county:city.county,lat:lat,lon:lon),reading:aqi)
            out=Reading(reports:[report],air:aqi,message:info+" · "+TW.time(start)+" 觀測")
        }
        guard let out else {throw Fault.missing}
        return out
    }
}
extension Place {
    func distance(_ y:Double,_ x:Double)->Double {
        CLLocation(latitude:lat,longitude:lon).distance(from:CLLocation(latitude:y,longitude:x))/1000
    }
}
#endif
