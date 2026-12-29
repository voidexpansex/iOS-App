#if os(iOS)
import SwiftUI
import UserNotifications
import ActivityKit

actor Signals {
    static let shared=Signals()
    private let center=UNUserNotificationCenter.current()
    private let ids=["rain.start","rain.strong","rain.end"]
    private var sent=[String:Int]()
    func reset() async {
        center.removePendingNotificationRequests(withIdentifiers:ids)
        for activity in Activity<RainActivity>.activities {
            await activity.end(nil,dismissalPolicy:.immediate)
        }
    }
    func update(_ w:Weather,_ prefs:Preferences) async {
        if Task.isCancelled {return}
        let stamp=Web.now
        guard w.scenario<0,prefs.watch==w.city,let rain=w.radar(stamp),stamp-rain.observed<=20,
              (0...60).allSatisfy({rain.rate(stamp+$0) != nil}) else {await reset();return}
        let events=rain.events(from:stamp,threshold:prefs.threshold)
        guard let (start,stop)=events.first else {
            center.removePendingNotificationRequests(withIdentifiers:ids)
            for activity in Activity<RainActivity>.activities {
                var state=activity.content.state
                state.title="雨勢已減弱";state.detail="目前低於設定門檻";state.eta=nil
                state.rate=num(rain.rate(stamp),precise:true);state.bars=Array(repeating:0,count:20)
                await activity.end(ActivityContent(state:state,staleDate:nil),dismissalPolicy:.after(Date().addingTimeInterval(90)))
            }
            return
        }
        let rates=(0...60).map{rain.rate(stamp+$0) ?? 0}
        let strong=rates.firstIndex(where:{$0>=max(5,prefs.threshold*2)})
        var title=start>0 ? "即將下雨":"正在下雨"
        if strong==0 {title="雨勢增強"}
        if let stop,stop<=10 {title="即將停雨"}
        let last=rain.observed+20
        let stale=Date(timeIntervalSince1970:Double(last*60))
        var detail=start==0 ? "降雨中":"約 \(max(1,start-rain.spread))–\(start+rain.spread) 分後可能下雨"
        if let stop {detail+="，約 "+TW.time(stamp+stop,prefs.twelve)+" 前後減弱"}
        else {detail+="，至少持續到 "+TW.time(stamp+60,prefs.twelve)}
        let bars=stride(from:0,to:60,by:3).map{rates[$0...($0+2)].max() ?? 0}
        let eta=start>0 ? Date(timeIntervalSince1970:Double((stamp+start)*60)):nil
        let state=RainActivity.ContentState(title:title,detail:detail,rate:num(rates[0],precise:true),bars:bars,observed:TW.time(rain.observed,prefs.twelve),stale:stale,eta:eta,raining:start==0)
        guard !Task.isCancelled else {return}
        let content=ActivityContent(state:state,staleDate:stale)
        let live=prefs.activity && ActivityAuthorizationInfo().areActivitiesEnabled
        for activity in Activity<RainActivity>.activities {
            if !live || activity.attributes.id != w.city.id {await activity.end(nil,dismissalPolicy:.immediate)}
            else {await activity.update(content)}
        }
        if live && Activity<RainActivity>.activities.isEmpty && !Task.isCancelled {
            do {
                _=try Activity.request(attributes:RainActivity(location:w.city.name,id:w.city.id),content:content,pushType:nil)
            } catch { UserDefaults.standard.set("即時動態未能啟動，請確認系統權限。",forKey:"activityError") }
        }
        center.removePendingNotificationRequests(withIdentifiers:ids)
        guard prefs.notify,!Task.isCancelled else {return}
        if prefs.notifyStart {await plan(0,start-prefs.lead,stamp,last,w.city,detail,prefs)}
        if prefs.notifyStrong,let strong {await plan(1,strong-prefs.lead,stamp,last,w.city,"預估 "+TW.time(stamp+strong,prefs.twelve)+" 雨勢轉強",prefs)}
        if prefs.notifyEnd,let stop {await plan(2,stop-prefs.lead,stamp,last,w.city,"雨勢可能在 "+TW.time(stamp+stop,prefs.twelve)+" 減弱",prefs)}
    }
    private func plan(_ kind:Int,_ after:Int,_ stamp:Int,_ last:Int,_ city:Place,_ body:String,_ prefs:Preferences) async {
        let delivery=stamp+max(0,after)
        let key=city.id+ids[kind]
        let hh=TW.hour(delivery),a=prefs.quietStart,b=prefs.quietEnd
        let quiet=a<b ? (a..<b).contains(hh):a != b && (hh>=a || hh<b)
        guard delivery<last,!quiet,!Task.isCancelled,stamp-(sent[key] ?? 0)>=30 else {return}
        let content=UNMutableNotificationContent()
        content.title=city.name+" · 晴隙";content.body=body+"（雷達推估）";content.sound = .default
        let delay=max(2,Double(delivery*60)-Date().timeIntervalSince1970)
        let trigger=UNTimeIntervalNotificationTrigger(timeInterval:delay,repeats:false)
        do {
            try await center.add(UNNotificationRequest(identifier:ids[kind],content:content,trigger:trigger))
            if after<=0 {sent[key]=stamp}
        } catch {return}
    }
}
extension MistView {
    func openActivity(_ url:URL) {
        guard url.scheme=="mist",url.host=="rain" else {return}
        if data.scenario>=0 || data.city != prefs.watch {change(-1,prefs.watch)}
        offset=0;detail(.rain)
    }
    var alertOptions:some View {
        VStack(alignment:.leading,spacing:14) {
            Text("降雨提醒").font(.headline)
            Text("追蹤地點  "+prefs.watch.name)
            Button("改為 "+data.city.name) {prefs.watch=data.city}
            Toggle("鎖定畫面與動態島",isOn:$prefs.activity)
            Toggle("通知",isOn:Binding(get:{prefs.notify},set:{ value in
                if !value {prefs.notify=false;return}
                Task {
                    prefs.notify=(try? await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound])) ?? false
                    if !prefs.notify {feedback="通知未授權，請到系統設定開啟。"}
                }
            }))
            Toggle("開始下雨",isOn:$prefs.notifyStart)
            Toggle("轉強",isOn:$prefs.notifyStrong)
            Toggle("雨勢結束",isOn:$prefs.notifyEnd)
            Stepper("提前 \(prefs.lead) 分",value:$prefs.lead,in:0...40,step:5)
            Stepper("門檻 "+num(prefs.threshold,precise:true)+" mm/h",value:$prefs.threshold,in:0.5...15,step:0.5)
            Stepper("安靜開始 \(prefs.quietStart) 時",value:$prefs.quietStart,in:0...23)
            Stepper("安靜結束 \(prefs.quietEnd) 時",value:$prefs.quietEnd,in:0...23)
            Text("僅當即時模式正在查看追蹤地點且雷達有效時排程。背景不會持續重算，模擬模式不推播。").font(.footnote)
        }
    }
}
#endif
