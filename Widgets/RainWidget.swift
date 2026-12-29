import SwiftUI
import ActivityKit
import WidgetKit

private struct Bars:View {
    var values:[Double]
    var body:some View {
        GeometryReader { g in
            let unit=g.size.width/CGFloat(max(1,values.count))
            let peak=max(1,values.max() ?? 0)
            Path { p in
                for (i,v) in values.enumerated() {
                    let h=max(2,g.size.height*v/peak)
                    p.addRect(CGRect(x:CGFloat(i)*unit,y:g.size.height-h,width:max(1,unit-1.6),height:h))
                }
            }.fill(.mint)
        }.accessibilityLabel("一小時雨勢，最高 \(values.max() ?? 0,specifier:"%.1f") 毫米每小時")
    }
}
private struct Readout:View {
    let state:RainActivity.ContentState
    let stale:Bool
    var body:some View {
        if stale {Text("資料過期")}
        else {
            VStack(alignment:.leading,spacing:4) {
                Text(state.title+" · "+state.rate+" mm/h").font(.headline)
                Bars(values:state.bars).frame(height:32)
                HStack {Text("現在");Spacer();Text("+30");Spacer();Text("+60 分")}.font(.caption2)
                Text(state.detail+"　雷達 "+state.observed).font(.caption)
            }
        }
    }
}
@main struct RainWidget:Widget {
    var body:some WidgetConfiguration {
        ActivityConfiguration(for:RainActivity.self) { c in
            VStack(alignment:.leading) {
                Label(c.attributes.location,systemImage:"cloud.rain.fill")
                Readout(state:c.state,stale:c.isStale)
            }.padding().foregroundStyle(.white).activityBackgroundTint(.black.opacity(0.88))
                .widgetURL(URL(string:"mist://rain"))
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {Label(c.attributes.location,systemImage:"cloud.rain.fill")}
                DynamicIslandExpandedRegion(.trailing) {
                    if !c.isStale,let eta=c.state.eta,eta>Date.now {Text(timerInterval:Date.now...max(Date.now,eta),countsDown:true).monospacedDigit()}
                }
                DynamicIslandExpandedRegion(.bottom) { Readout(state:c.state,stale:c.isStale) }
            } compactLeading: {
                Image(systemName:c.isStale ? "clock.badge.exclamationmark":"cloud.rain.fill")
            } compactTrailing: {
                if c.isStale {Text("過期")}
                else {Bars(values:c.state.bars).frame(width:42,height:15)}
            } minimal: {
                Image(systemName:c.isStale ? "clock":"drop.fill")
            }.widgetURL(URL(string:"mist://rain")).keylineTint(.mint)
        }
    }
}
