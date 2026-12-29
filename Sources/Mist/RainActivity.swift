#if os(iOS)
import ActivityKit
import Foundation

struct RainActivity:ActivityAttributes {
    let location:String
    let id:String
    struct ContentState:Codable,Hashable {
        var title:String
        var detail:String
        var rate:String
        var bars:[Double]
        var observed:String
        var stale:Date
        var eta:Date?
        var raining:Bool
    }
}
#endif
