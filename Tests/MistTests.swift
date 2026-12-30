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
    func testQuestionTimeAndDate() {
        let w=Weather.demo()
        let guide=Advice(weather:w,time:w.now+1440,prefs:Preferences())
        XCTAssertEqual(guide.requestedTime("今天上午五點要帶傘嗎？"),w.today+300)
        XCTAssertEqual(guide.requestedTime("今天15點下雨嗎"),w.today+900)
        XCTAssertEqual(guide.requestedTime("下午五點半"),w.today+1440+1050)
        XCTAssertEqual(guide.requestedTime("明天 17：30 有雨嗎"),w.today+1440+1050)
        XCTAssertEqual(guide.requestedTime("後天二十三時會下雨嗎"),w.today+2880+1380)
        XCTAssertEqual(guide.requestedTime("今天凌晨十二點"),w.today)
        XCTAssertEqual(guide.requestedTime("現在下雨嗎"),w.now)
        XCTAssertNil(guide.requestedTime("明天 17:90 下雨嗎"))
        XCTAssertNil(guide.requestedTime("8點和12點會下雨嗎"))
        XCTAssertTrue(guide.reply("今天15點會下雨嗎").contains("15:00–16:00"))
        XCTAssertTrue(guide.reply("下午五點會下雨嗎").contains("6/16 17:00"))
        XCTAssertTrue(guide.reply("為什麼現在這麼悶？").contains("6/15 14:00"))
    }
    func testTownPriorityAndFallback() throws {
        var w=Weather.demo()
        w.scenario = -1
        w.rain=nil
        let value:Object=["ProbabilityOfPrecipitation":"70"]
        let item:Object=["StartTime":"2026-06-15T15:00:00+08:00","EndTime":"2026-06-15T18:00:00+08:00","ElementValue":[value]]
        let element:Object=["ElementName":"3小時降雨機率","Time":[item]]
        let town:Object=["LocationName":"彰化市","WeatherElement":[element]]
        let payload:Object=["Locations":[["Location":[town]]]]
        XCTAssertThrowsError(try Web.townForecast(payload,"員林市","測試"))
        let report=try XCTUnwrap(Web.townForecast(payload,"彰化市","測試").reports.first)
        let long=Report(source:"氣象署",label:"鄉鎮預報",text:"12 小時",start:w.today+720,end:w.today+1440,reading:30)
        w.reports=[long,report]
        XCTAssertEqual(w.rainReport(w.today+900)?.reading,70)
        XCTAssertEqual(w.rainReport(w.today+1080)?.reading,30)
        XCTAssertNil(w.rainReport(w.today+1440))
        XCTAssertEqual(w.hour(w.today+900)?.chance,80)
        XCTAssertTrue(w.rainTitle(w.today+900).contains("70%"))
        let answer=Advice(weather:w,time:w.now,prefs:Preferences()).reply("下午五點要帶傘嗎？")
        XCTAssertTrue(answer.contains("15:00–6/15 18:00"))
        XCTAssertTrue(answer.contains("70%"))
        XCTAssertFalse(answer.contains("80%"))
        w.reports=[]
        XCTAssertTrue(w.rainTitle(w.today+900).contains("80%"))
    }
    func testCacheAgeAndAQIHistory() throws {
        var w=Weather.demo()
        w.scenario = -1
        let start=w.now
        let old=Report(source:"觀測",label:"空氣品質",text:"前次",start:start+30,end:start+120,reading:80)
        let newer=Report(source:"觀測",label:"空氣品質",text:"本次",start:start+90,end:start+180,reading:65)
        w.now=start+100
        var cached=w
        cached.reports=[old]
        w.reports=[newer]
        w.installAirReadings(from:cached)
        XCTAssertNil(w.hour(start)?[.aqi])
        XCTAssertNil(w.hours.first(where:{$0.start==start})?[.aqi])
        XCTAssertEqual(w.hour(start+30)?[.aqi],80)
        XCTAssertEqual(w.hour(start+90)?[.aqi],65)
        XCTAssertNil(w.hour(start+101)?[.aqi])
        XCTAssertNil(w.hours.first(where:{$0.start==start+120})?[.aqi])
        XCTAssertEqual(w.visibleReports(w.now).filter{$0.label=="空氣品質"}.count,1)
        XCTAssertTrue(cached.usableCache(for:w.city,at:cached.fetched+1439))
        XCTAssertFalse(cached.usableCache(for:w.city,at:cached.fetched+1440))
        XCTAssertFalse(cached.usableCache(for:w.city,at:cached.fetched-1))
        cached.city=Place.cities[1]
        w.reports=[]
        w.installAirReadings(from:cached)
        XCTAssertNil(w.hour(start+30)?[.aqi])
    }
    func testRadarDisagreement() {
        XCTAssertEqual(Archive.disagreement([0,0.3,1,-1,0.4],[0.3,0,1,1,-1]),2)
        XCTAssertEqual(Archive.disagreement([1],nil),30)
        XCTAssertEqual(Archive.disagreement(Array(repeating:1,count:121),Array(repeating:0,count:121)),61)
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
