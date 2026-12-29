import SwiftUI

@main struct MistApp: App {
    var body: some Scene { WindowGroup { Launch() } }
}
private struct Launch:View {
    @State private var ready = false
    var body:some View {
#if os(iOS)
        MistView()
#else
        if ready {
            MistView()
        } else {
            ZStack {
                deep.ignoresSafeArea()
                VStack(spacing:16) {
                    Image(systemName:"cloud.sun.fill").font(.largeTitle).foregroundColor(foam)
                    Text("晴隙").font(.title).bold().foregroundColor(.white)
                    Text("正在準備彰化市的模擬預報").font(.caption).foregroundColor(foam)
                }
            }.task {
                try? await Task.sleep(nanoseconds:400_000_000)
                ready=true
            }
        }
#endif
    }
}
#if os(iOS)
#Preview("彰化市 · 雨帶靠近") { MistView() }
#endif
