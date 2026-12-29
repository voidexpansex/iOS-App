#if os(iOS)
import Foundation
import SwiftUI
import CoreLocation
import Security
import MapKit
import Observation
import UniformTypeIdentifiers

enum Keys {
    private static func spec(_ id:String)->[String:Any] {
        [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"tw.mist.forecast",kSecAttrAccount as String:id]
    }
    static func read(_ id:String)->String {
        var q=spec(id)
        q[kSecReturnData as String]=true
        var result:CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary,&result)==errSecSuccess,let data=result as? Data else {return ""}
        return String(data:data,encoding:.utf8) ?? ""
    }
    static func write(_ value:String,_ id:String) throws {
        var q=spec(id)
        if value.isEmpty {
            let status=SecItemDelete(q as CFDictionary)
            guard status==errSecSuccess || status==errSecItemNotFound else {throw Fault.credential}
            return
        }
        let attrs=[kSecValueData as String:Data(value.utf8),kSecAttrAccessible as String:kSecAttrAccessibleWhenUnlockedThisDeviceOnly] as [String:Any]
        let status=SecItemUpdate(q as CFDictionary,attrs as CFDictionary)
        if status==errSecItemNotFound {
            q.merge(attrs){_,new in new}
            guard SecItemAdd(q as CFDictionary,nil)==errSecSuccess else {throw Fault.credential}
        } else if status != errSecSuccess {throw Fault.credential}
    }
}
@MainActor @Observable final class Device:NSObject, @MainActor CLLocationManagerDelegate {
    var archive:Archive?
    var model:ModelGrid?
    var locationMessage="可直接搜尋，只有點選定位才會請求權限。"
    var updates:Task<Void,Never>?
    var searchTask:Task<Void,Never>?
    var alerts:Task<Void,Never>?
    var received:((CLLocation)->Void)?
    var manager:CLLocationManager?
    var didRestore=false
    var answers=[String:String]()
    var checking=false
    var lastAttempt=0
    func locate(_ reply:@escaping (CLLocation)->Void) {
        let service=CLLocationManager()
        manager=service
        received=reply
        service.delegate=self
        service.desiredAccuracy=kCLLocationAccuracyHundredMeters
        locationMessage="正在定位…"
        if service.authorizationStatus == .notDetermined {service.requestWhenInUseAuthorization()}
        else {locationManagerDidChangeAuthorization(service)}
    }
    func locationManagerDidChangeAuthorization(_ service:CLLocationManager) {
        guard received != nil,service===manager else {return}
        switch service.authorizationStatus {
        case .authorizedAlways,.authorizedWhenInUse: service.requestLocation()
        case .denied,.restricted: locationMessage="定位未授權，可改用搜尋。";received=nil
        default:break
        }
    }
    func locationManager(_ manager:CLLocationManager,didUpdateLocations locations:[CLLocation]) {
        guard let p=locations.last,manager===self.manager else {return}
        let callback=received
        received=nil
        callback?(p)
    }
    func locationManager(_ manager:CLLocationManager,didFailWithError error:Error) {
        locationMessage="無法定位，請改用搜尋。";received=nil
    }
}
extension MistView {
    func restore() {
        guard !device.didRestore else {return}
        device.didRestore=true
        if ProcessInfo.processInfo.arguments.contains("-mist-demo") {return}
        if let d=UserDefaults.standard.data(forKey:"prefs"),let p=try? JSONDecoder().decode(Preferences.self,from:d) {prefs=p}
        if let d=UserDefaults.standard.data(forKey:"online"),let city=try? JSONDecoder().decode(Place.self,from:d) {refresh(city)}
    }
    func savePreferences() {
        UserDefaults.standard.set(try? JSONEncoder().encode(prefs),forKey:"prefs")
        if data.scenario<0 {publish()}
    }
    func locate() {
        device.locate { fix in
            let c=fix.coordinate
            guard (21...27).contains(c.latitude),(117...123).contains(c.longitude) else { device.locationMessage="座標在台灣服務範圍外";return }
            device.searchTask=Task {
                let mark=try? await CLGeocoder().reverseGeocodeLocation(fix,preferredLocale:Locale(identifier:"zh_TW")).first
                guard !Task.isCancelled else {return}
                let p=place(mark,c)
                device.locationMessage="已使用一次定位"
                change(data.scenario,p)
            }
        }
    }
    func place(_ mark:CLPlacemark?,_ point:CLLocationCoordinate2D)->Place {
        let areas=[mark?.administrativeArea,mark?.locality,mark?.subLocality,mark?.subAdministrativeArea].compactMap{$0?.replacingOccurrences(of:"台",with:"臺")}
        let county=areas.first{Web.counties.contains($0)} ?? ""
        let district=areas.first {name in name != county && ["區","鄉","鎮","市"].contains(where:{name.hasSuffix($0)})} ?? ""
        return Place(name:district.isEmpty ? (county.isEmpty ? "我的位置":county):district,county:county,lat:point.latitude,lon:point.longitude,district:district)
    }
    func searchTaiwan() {
        device.searchTask?.cancel()
        guard !search.isEmpty else {found=[];return}
        let input=search
        device.searchTask=Task {
            let req=MKLocalSearch.Request()
            req.region=MKCoordinateRegion(center:CLLocationCoordinate2D(latitude:23.8,longitude:120.9),latitudinalMeters:550000,longitudinalMeters:530000)
            req.naturalLanguageQuery="台灣 "+input
            let response=try? await MKLocalSearch(request:req).start()
            guard !Task.isCancelled,search==input else {return}
            var seen=Set(Place.cities.map(\.id))
            found=(response?.mapItems ?? []).compactMap { item in
                let mark=item.placemark
                guard mark.isoCountryCode=="TW" else {return nil}
                var p=place(mark,mark.coordinate)
                p.name=item.name ?? p.name
                return seen.insert(p.id).inserted ? p:nil
            }
            device.locationMessage=found.isEmpty ? "查無其他結果，請加上縣市。":"找到 \(found.count) 筆"
        }
    }
    func cancelLive() {
        device.updates?.cancel();device.searchTask?.cancel();device.received=nil
        device.archive=nil;device.checking=false
        device.answers.removeAll()
        device.alerts?.cancel()
        UserDefaults.standard.removeObject(forKey:"online")
        device.alerts=Task {await Signals.shared.reset()}
    }
    func tick() async {
        guard phase == .active else {playing=false;return}
        while !Task.isCancelled {
            if data.scenario<0 {
                let oldTime=time
                data.now=Web.now
                if offset != 0 {offset=oldTime-data.now}
                if !device.checking && data.now-device.lastAttempt>=10 {refresh(data.city,preserve:true)}
            }
            do {try await Task.sleep(for:.seconds(55))} catch {return}
        }
    }
    func publish() {
        device.alerts?.cancel()
        let snapshot=data,settings=prefs
        device.alerts=Task {await Signals.shared.update(snapshot,settings)}
    }
    func displayUpdate(_ snapshot:Weather) {
        let selected = offset == 0 ? nil:time
        var next=snapshot
        next.now=Web.now
        if next.fetched>0 && !next.usableCache(for:next.city,at:next.now) {
            next.hours=[]
            next.fetched=0
            next.status.insert("逐時快取已過期，請重新整理。",at:0)
        }
        data=next
        if let selected {offset=selected-next.now}
    }
    func refresh(_ city:Place,preserve:Bool=false) {
        device.updates?.cancel()
        device.checking=true
        let stamp=Web.now
        device.lastAttempt=stamp
        let cached=UserDefaults.standard.data(forKey:"last").flatMap{try? JSONDecoder().decode(Weather.self,from:$0)}
        if !preserve {
            if var old=cached,old.usableCache(for:city,at:stamp) {
                old.now=stamp;old.rain=nil;old.status=["離線快取 · 重新確認中"];displayUpdate(old)
            } else {displayUpdate(Weather(city:city,now:stamp,fetched:0,scenario:-1,status:["正在取得預報…"]))}
        }
        UserDefaults.standard.set(try? JSONEncoder().encode(city),forKey:"online")
        let cwa=Keys.read("CWA"),air=Keys.read("AQX")
        device.updates=Task {
            var weather=Weather(city:city,now:stamp,fetched:0,scenario:-1)
            if cwa.isEmpty {weather.status.append("氣象署 · 缺少金鑰，警特報與雷達未取得")}
            if air.isEmpty {weather.status.append("環境部 · 缺少金鑰")}
            async let archiveFetch=RadarStore.shared.optional(cwa)
            var gauge:Gauge?
            let services=[0]+(cwa.isEmpty ? []:[1,2,3,4,5])+(air.isEmpty ? []:[6])
            await withTaskGroup(of:FetchEvent.self) { group in
                for i in services { group.addTask {await FetchEvent.fetch(i,city,cwa,air)} }
                for await result in group {
                    guard !Task.isCancelled else {group.cancelAll();return}
                    if let model=result.model {
                        weather.hours=model.hours;weather.elevation=model.elevation;weather.fetched=model.fetched
                    } else if result.hourly,let cached,cached.usableCache(for:city,at:stamp) {
                        weather.hours=cached.hours;weather.elevation=cached.elevation;weather.fetched=cached.fetched
                        weather.status.append("逐時為快取 · "+TW.date(cached.fetched)+" "+TW.time(cached.fetched))
                    }
                    if let g=result.value.gauge {gauge=g}
                    weather.status.append(result.value.message)
                    weather.reports+=result.value.reports
                    if result.hourly || !weather.hours.isEmpty || !result.value.reports.isEmpty {
                        var interim=weather
                        interim.installAirReadings(from:cached)
                        displayUpdate(interim)
                    }
                }
            }
            guard !Task.isCancelled else {return}
            weather.installAirReadings(from:cached)
            displayUpdate(weather)
            let radarResponse=await archiveFetch
            guard !Task.isCancelled else {return}
            if let a=radarResponse.0 {
                let elevation=weather.elevation,obs=gauge
                let prediction=await Task.detached(priority:.userInitiated) {
                    a.estimate(at:city,now:Web.now,gauge:obs,elevation:elevation)
                }.value
                guard !Task.isCancelled else {return}
                var archive=a
                archive.analysis=prediction?.1
                device.archive=archive
                weather.rain=prediction?.0
                weather.status.append("QPESUMS · \(a.frames.count) 幀 · "+TW.time(a.last.time)+(prediction==nil ? " · 無可靠推估":""))
            } else if !cwa.isEmpty {
                weather.status.append("QPESUMS · "+radarResponse.1+"，請查歷史資料權限或時效")
                device.archive=nil
            }
            guard !Task.isCancelled else {return}
            weather.now=Web.now
            displayUpdate(weather)
            if weather.usableCache(for:city,at:weather.now) {UserDefaults.standard.set(try? JSONEncoder().encode(weather),forKey:"last")}
            device.checking=false
            publish()
        }
    }
    var pointID:String { "\(mapPoint?.id ?? "") \(data.city.id) \(time) \(archive?.last.time ?? 0)" }
    func probe() async {
        guard let p=mapPoint,let archive, data.scenario<0, time>=data.now else {pointResult="此時無該點的即時外推。";return}
        let stamp=data.now
        pointResult="計算中…"
        let result=await Task.detached {archive.estimate(at:p,now:stamp)}.value
        guard !Task.isCancelled else {return}
        pointResult=result?.0.summary(time) ?? "回波不足或過期。"
    }
    var liveControls:some View {
        VStack(alignment:.leading,spacing:12) {
            Button(device.checking ? "更新中…":(data.scenario<0 ? "重新整理":"切換即時資料")) { change(-1,data.city) }
                .buttonStyle(.glassProminent).disabled(device.checking && data.scenario<0)
            Text("即時模式會將所選座標傳給 Open-Meteo，鄉鎮傳給氣象署。配合下方金鑰可取得觀測與警特報。").font(.footnote)
        }
    }
    func validate(_ name:String,_ input:String) {
        let value=input.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !value.isEmpty else {return}
        Task {
            do {
                if name=="CWA" { _=try await Web.cwa("O-A0003-001",value) }
                else { _=try await Web.airJSON(value) }
                try Keys.write(value,name)
                cwaKey="";airKey=""
                feedback=name+" 已驗證並儲存"
                if data.scenario<0 {refresh(data.city)}
            } catch {feedback=name+" · "+Fault.reason(error)}
        }
    }
    var keyFields:some View {
        VStack(alignment:.leading,spacing:13) {
            SecureField("氣象署金鑰",text:$cwaKey).textInputAutocapitalization(.never).autocorrectionDisabled().textFieldStyle(.roundedBorder)
            Button("驗證並儲存氣象署金鑰") {validate("CWA",cwaKey)}
            SecureField("環境部金鑰",text:$airKey).textInputAutocapitalization(.never).autocorrectionDisabled().textFieldStyle(.roundedBorder)
            Button("驗證並儲存環境部金鑰") {validate("AQX",airKey)}
            Text(feedback).font(.footnote)
            Button("移除兩組金鑰",role:.destructive) {
                cwaKey="";airKey=""
                let removed=["CWA","AQX"].filter { id in
                    do {try Keys.write("",id);return true} catch {return false}
                }
                feedback=removed.count==2 ? "已移除":"部分金鑰未能移除，請解鎖後重試。"
                if data.scenario<0 {change(-1,data.city)}
            }
        }.buttonStyle(.bordered)
    }
    var sourceControls:some View {
        VStack(alignment:.leading,spacing:13) {
            Button("清除資料快取") {
                device.updates?.cancel();device.checking=false
                UserDefaults.standard.removeObject(forKey:"last")
                device.archive=nil;device.model=nil;device.answers.removeAll()
                if data.scenario<0 {data.rain=nil;publish()}
                Task {await RadarStore.shared.clear()}
                feedback="已清除快取，本次畫面保留已載入的逐時預報。"
            }
            Button("匯入 ECMWF 區域格網") {importing=true}
                .fileImporter(isPresented:$importing,allowedContentTypes:[.json]) { result in
                    do {
                        let url=try result.get()
                        let scoped=url.startAccessingSecurityScopedResource()
                        defer {if scoped {url.stopAccessingSecurityScopedResource()}}
                        let raw=try Data(contentsOf:url,options:.mappedIfSafe)
                        device.model=try ModelGrid.read(raw)
                        feedback="已載入 ECMWF 格網"
                    } catch {feedback="無法載入，請確認格網範圍與單位。"}
                }
            alertOptions
            Text("資料經整理與推估 · 中央氣象署、環境部（政府資料開放授權條款第 1 版）· Open-Meteo、ECMWF Open Data（CC BY 4.0）").font(.caption)
            Link("Open-Meteo",destination:URL(string:"https://open-meteo.com/")!)
            Link("CC BY 4.0",destination:URL(string:"https://creativecommons.org/licenses/by/4.0/")!)
        }.buttonStyle(.bordered)
    }
}
struct FetchEvent {
    var value:Reading
    var model:Weather?
    var hourly=false
    static func fetch(_ kind:Int,_ city:Place,_ cwa:String,_ air:String) async ->FetchEvent {
        do {
            let reading:Reading
            switch kind {
            case 0:
                let w=try await Web.hourly(city)
                return FetchEvent(value:Reading(message:w.status[0]),model:w,hourly:true)
            case 1: reading=try await Web.warning(city,cwa)
            case 2,3: reading=try await Web.town(city,cwa,kind==3)
            case 4,5: reading=try await Web.station(city,cwa,kind==5)
            default: reading=try await Web.pollution(city,air)
            }
            return FetchEvent(value:reading)
        } catch {
            let name=["Open-Meteo","氣象署警特報","三日","七日","觀測站","雨量站","環境部"][kind]
            return FetchEvent(value:Reading(message:name+" · "+Fault.reason(error)),hourly:kind==0)
        }
    }
}
#endif
