import SwiftUI

extension MistView {
    var guide:Advice { Advice(weather:data,time:time,prefs:prefs) }
    var modelStatus:String {
#if os(iOS)
        return prefs.intelligence ? Intelligence.status : "已停用 · 使用資料摘要"
#else
        return "雲端展示 · 使用資料摘要"
#endif
    }
    var guidance:some View {
        VStack(alignment:.leading,spacing:14) {
            calendar
            Text("今日穿搭").font(.title2).bold()
            Text(guide.overview)
            Text(guide.outfit).bold()
            if !generated.isEmpty {Text(generated)}
            line("外套",guide.coat)
            line("鞋子",guide.needsUmbrella ? "防滑、易乾的鞋":"透氣步鞋")
            line("雨具與防曬",guide.carry)
            if guide.commute.contains(where:{ ($0[.uv] ?? 0)>=3 }) {Text("紫外線偏高，塗防曬並帶帽子。")}
            Divider()
            Text("早午晚體感").font(.headline)
            ForEach([prefs.depart,12,prefs.returnAt],id:\.self) { v in
                let t = TW.midnight(time)+v*60
                let a = data.hour(t)
                line(clock(t),prefs.value(a?[.feel],.feel)+"   "+(a?.sky ?? "未發布"))
            }
            Text(guide.reply("運動"))
            Text(guide.reply("開窗"))
            Text(guide.needsUmbrella ? "通勤帶傘，衣物改在室內晾。" : "晾衣前查看逐時降雨機率。")
            Text(guide.reply("明天冷嗎"))
            Text(modelStatus).font(.caption)
        }.padding(20)
    }
    var ask:some View {
        VStack(alignment:.leading,spacing:16) {
            calendar
            HStack {
                Button("‹ 1 小時") {select(time-60)}
                Spacer()
                Button(data.city.name+" ﹀") {page=1}
                Spacer()
                Button("1 小時 ›") {select(time+60)}
            }.frame(height:44)
            Text("想知道什麼？").font(.title2).bold()
            TextField("例如，下午五點要帶傘嗎？",text:$query).padding().background(field)
            Button("查詢天氣") {answer=query}.padding().foregroundColor(onTint).background(tide)
            if !answer.isEmpty {
                Text(guide.reply(answer)).font(.headline)
                if !generated.isEmpty {Text(generated)}
                Text(data.source+"  ·  "+clock(data.fetched)+" 更新").font(.caption)
            }
            ForEach(Advice.prompts,id:\.self) { prompt in
                Button {answer=prompt;query=prompt} label:{
                    HStack { Text(prompt);Spacer();Text("›") }.frame(minHeight:42)
                }
                Divider()
            }
            Text(modelStatus).font(.caption)
        }.padding(20)
    }
    func favorite(_ c:Place) {
        if prefs.favorites.contains(c) { prefs.favorites.removeAll{$0==c} }
        else { prefs.favorites.append(c) }
    }
    var places:some View {
        VStack(alignment:.leading,spacing:14) {
            TextField("搜尋縣市、鄉鎮",text:$search).padding().background(field)
#if os(iOS)
            HStack {
                Button("搜尋全台") { searchTaiwan() }
                Spacer()
                Button("使用目前位置") { locate() }
            }.frame(height:44)
            Text(locationStatus).font(.caption)
#else
            Text("模擬地點 · 定位與全台搜尋需使用原生版").font(.caption)
#endif
            Text("常用地點").font(.headline)
            ForEach(prefs.favorites,id:\.id) { c in
                HStack {
                    Button(c.name) {change(data.scenario,c)}
                    Spacer()
                    Button("置頂") {favorite(c);prefs.favorites.insert(c,at:0)}
                    Button("移除") {favorite(c)}
                }.frame(minHeight:44)
            }
            Divider()
            ForEach((found+Place.cities).filter { c in
                search.isEmpty || (c.name+c.county).contains(search) || found.contains(c)
            },id:\.id) { c in
                HStack {
                    Button(c.county==c.name ? c.name:c.county+"　"+c.name) {change(data.scenario,c)}
                    Spacer()
                    Button(prefs.favorites.contains(c) ? "已收藏":"收藏") {favorite(c)}
                }.frame(minHeight:44)
            }
        }.padding(20)
    }
    var settings:some View {
        VStack(alignment:.leading,spacing:14) {
#if os(iOS)
            liveControls
            DisclosureGroup("API 金鑰與來源") {keyFields}
#else
            Button {keyHelp.toggle()} label:{line("API 金鑰與來源",keyHelp ? "收合":"查看  ›")}
            if keyHelp {
                Text("氣象署與環境部金鑰可在 iOS 版這裡輸入，驗證後存入鑰匙圈。雲端模擬不收取金鑰。").font(.footnote)
            }
#endif
            Text("離線展示").font(.headline)
            ForEach(0..<8,id:\.self) { i in
                Button { change(i,data.city) } label:{
                    HStack {
                        Text(Weather.scenes[i])
                        Spacer()
                        Text(data.scenario==i ? "使用中":"›")
                    }.frame(minHeight:42)
                }
            }
            Divider()
            Text("穿搭與作息").font(.headline)
            Button {prefs.warmth=(prefs.warmth+1)%3} label:{line("體感偏好",["怕冷","一般","怕熱"][prefs.warmth])}
            Button {prefs.depart=(prefs.depart+1)%12} label:{line("出門",TW.two(prefs.depart)+":00")}
            Button {prefs.returnAt=13+(prefs.returnAt-12)%11} label:{line("返家",TW.two(prefs.returnAt)+":00")}
            Toggle("華氏溫度",isOn:$prefs.fahrenheit)
            Toggle("12 小時制",isOn:$prefs.twelve)
            Toggle("動態天空",isOn:$prefs.motion)
            Toggle("裝置端智慧摘要",isOn:$prefs.intelligence)
            Text(modelStatus).font(.caption)
            Divider()
            Text("資料狀態").font(.headline)
            ForEach(data.status,id:\.self) { s in Text(s).font(.subheadline) }
#if os(iOS)
            sourceControls
#endif
        }.padding(20)
    }
    var extendedHome:some View {
        VStack(alignment:.leading,spacing:16) {
            Button {page=2} label:{
                VStack(alignment:.leading,spacing:9) {
                    HStack {Text("雨帶動向").bold();Spacer();Text(layer+"  ›").font(.caption)}
#if os(iOS)
                    NativeMap(weather:data,selected:time,favorites:prefs.favorites,radar:archive,compare:.constant(false),arrows:false,model:imported,selectedPoint:.constant(nil)).frame(height:132).allowsHitTesting(false)
#else
                    EchoMap(data:data,time:time).frame(height:130).allowsHitTesting(false)
#endif
                }
            }
            indicators
            Text("警特報").font(.headline)
            if data.scenario>=0 { Text("模擬情境未發布警特報") }
            else { Text(data.status.first(where:{$0.contains("警特報")}) ?? "尚未取得官方資訊") }
            ForEach(data.reports.filter{$0.valid(time) && $0.label != "警特報" && (time<=data.now || $0.label=="鄉鎮預報")},id:\.text) { r in
                Text(r.source+" · "+r.label+"  "+clock(r.start)+"–"+clock(r.end)+"\n"+r.text).font(.subheadline)
            }
            Text(data.source+" · 台灣時間").font(.caption)
        }
    }
}
