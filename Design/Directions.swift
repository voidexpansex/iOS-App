import SwiftUI

// Three native composition studies. Tap a study to switch to its UV detail.
struct Study: View {
    let style: Int
    @State var detail = false
    var body: some View {
        Button {
            detail.toggle()
        } label: {
            VStack(alignment: .leading, spacing: 16) {
                Text(detail ? "彰化市   /   紫外線" : "彰化市     14:00").bold()
                if style == 0 {
                    ZStack {
                        LinearGradient(colors: [.cyan, .white], startPoint: .top, endPoint: .bottom)
                        Circle().fill(Color.orange).frame(width: 84, height: 84).offset(x: 78, y: -18)
                        HStack {
                            Text(detail ? "8" : "31°").font(.system(size: 76, weight: .light))
                            Spacer()
                        }.padding()
                    }.frame(height: 188)
                }
                if style == 2 {
                    ZStack {
                        Color.mint.opacity(0.3)
                        ForEach(1..<5, id: \.self) { j in
                            Circle().stroke(Color.teal).frame(width: CGFloat(j*52), height: CGFloat(j*52))
                        }
                        Text(detail ? "UV 8" : "31°").font(.largeTitle)
                    }.frame(height: 224)
                }
                Text(detail ? "12–15 時  ·  請避開直曬" : "約 20 分鐘後有雨，記得帶傘")
                if style == 1 || detail {
                    HStack(alignment: .bottom) {
                        ForEach(0..<12, id: \.self) { i in
                            Rectangle().fill(Color.teal).frame(height: CGFloat(120 - abs(i-5)*16))
                        }
                    }.frame(height: 140)
                    Text("08        11        14        17        20")
                }
                Text(detail ? "最高 10     13:00" : "14:00    31°       15:00    28°")
                Text(detail ? "明天  7      中午前出門" : "明天      多雲        24° — 32°")
            }.padding()
        }.buttonStyle(.plain)
    }
}
#if os(iOS)
#Preview("光影") { Study(style: 0) }
#Preview("曲線") { Study(style: 1) }
#Preview("地圖") { Study(style: 2) }
#endif
