import SwiftUI

@main struct MistApp: App {
    var body: some Scene { WindowGroup { MistView() } }
}
#if os(iOS)
#Preview("彰化市 · 雨帶靠近") { MistView() }
#endif
