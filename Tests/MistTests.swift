import XCTest
@testable import Mist

final class MistTests:XCTestCase {
    func testLocationAndCoverage() {
        let w=Weather.demo(3),c=Place.cities[3]
        XCTAssertEqual(TW.time(w.now),"23:30")
        XCTAssertEqual(TW.time(w.now+30),"00:00")
        XCTAssertNotEqual(TW.date(w.now),TW.date(w.now+30))
        XCTAssertEqual(w.next(w.now).count,24)
        XCTAssertEqual(Weather.demo(0,c).city,c)
        XCTAssertNotEqual(w.hour(w.now)?[.temp],Weather.demo(0,c).hour(w.now)?[.temp])
    }
    func testFallback() {
        let w=Weather.demo()
        var prefs=Preferences()
        prefs.intelligence=false
        let a=Advice(weather:w,time:w.now,prefs:prefs)
        let q=a.reply(Advice.prompts[0])
        XCTAssertTrue(q.contains("17:00"))
        XCTAssertTrue(q.contains("80%"))
        XCTAssertTrue(q.contains("帶傘"))
        XCTAssertTrue(a.outfit.contains("短袖"))
        XCTAssertNil(w.hour(w.now+180)?[.aqi])
        XCTAssertTrue(Weather.demo(6).rainTitle(w.now).contains("暫無"))
    }
    func testWindows() {
        let w=Weather.demo()
        XCTAssertNotNil(w.radar(w.now+120))
        XCTAssertNil(w.radar(w.now+121))
        XCTAssertNil(w.radar(w.now-1))
        XCTAssertNil(Weather.demo(7).radar(w.now))
        XCTAssertEqual(w.radar(w.now)?.events(from:w.now).count,1)
        var r=RainSeries(observed:0,base:0,rates:Array(repeating:0,count:61),spread:4,confidence:"")
        for t in [0,1,2,3,11,25,26,27,28,29,30] {r.rates[t]=1}
        XCTAssertEqual(r.events(from:0).map{$0.0},[0,25])
        XCTAssertEqual(r.events(from:0).compactMap{$0.1},[4,31])
        r.rates[10]=nil
        XCTAssertTrue(r.summary(0).contains("不足"))
    }
    func testObservationInterval() {
        let alert=Report(source:"模擬",label:"測試",text:"雨",start:0,end:180)
        XCTAssertTrue(alert.valid(179))
        XCTAssertFalse(alert.valid(180))
    }
    func testFixture() throws {
        let file=try XCTUnwrap(Bundle(for:Self.self).url(forResource:"OpenMeteo",withExtension:"json"))
        var input=try XCTUnwrap(JSONSerialization.jsonObject(with:Data(contentsOf:file)) as? Object)
        let city=Place.cities[0]
        let t=1798387200/60+1440
        let w=try Web.decode(input,city,t)
        XCTAssertEqual(w.hours.count,192)
        XCTAssertEqual(w.day(0).count,24)
        XCTAssertNotNil(w.hour(t)?[.pressure])
        XCTAssertNil(w.hour(t)?[.aqi])
        input["hourly_units"]=[:]
        XCTAssertThrowsError(try Web.decode(input,city,t))
    }
    func testModelWindow() throws {
        let bin=ModelGrid.Bin(start:100,end:280,rate:[1,0,0,nil])
        let m=ModelGrid(source:"ECMWF Open Data",unit:"mm/h",issue:100,nx:2,ny:2,west:120,south:23,step:0.25,frames:[bin])
        let data=try JSONEncoder().encode(m)
        XCTAssertTrue(try ModelGrid.read(data).contains(100))
        XCTAssertFalse(m.contains(280))
    }
    func testLocalPerformance() {
        measure {for i in 0..<8 {_=Weather.demo(i).next(Weather.initial.now)}}
    }
}
