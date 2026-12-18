import SwiftUI

let edge = Color.white.opacity(0.14)
let graphite = LinearGradient(colors:[Color(white:0.235),Color(white:0.125)], startPoint:.top,endPoint:.bottom)
struct Touch: ButtonStyle {
    @State private var over = false
    func makeBody(configuration c:Configuration) -> some View {
        c.label.brightness(c.isPressed ? -0.1 : over ? 0.12 : 0)
            .scaleEffect(c.isPressed ? 0.93 : 1)
            .onHover { over = $0 }
    }
}
struct Sector: Shape {
    func path(in rect:CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x:rect.midX,y:rect.midY)
        p.addArc(center:c,radius:60,startAngle:.degrees(-135),endAngle:.degrees(-45),clockwise:false)
        p.addArc(center:c,radius:32,startAngle:.degrees(-45),endAngle:.degrees(-135),clockwise:true)
        p.closeSubpath()
        return p
    }
}
private struct Wordmark: Shape {
    func path(in rect: CGRect) -> Path {
        // Letter outlines on a 100-unit cap height grid.
        let s = "77 30 m 49 30 l 49 22 47 17 39 17 c 32 17 29 21 30 27 c 32 38 76 43 78 68 c 80 91 65 100 39 100 c 12 100 0 91 0 68 c 28 68 l 28 79 31 83 39 83 c 47 83 50 78 49 72 c 47 60 3 55 1 31 c -1 11 12 0 39 0 c 65 0 78 9 77 30 c h"
        let letters: [(CGFloat,String)] = [
            (0,s),
            (89,"0 97 m 18 3 l 66 3 l 84 97 l 55 97 l 42 17 l 29 97 l h"),
            (186,"0 97 m 3 3 l 46 3 l 55 70 l 65 3 l 107 3 l 110 97 l 84 97 l 83 20 l 69 97 l 41 97 l 27 20 l 26 97 l h"),
            (312,s),
            (406,"0 3 m 29 3 l 29 71 l 29 84 50 84 50 71 c 50 3 l 79 3 l 79 71 l 79 91 65 100 39 100 c 13 100 0 91 0 71 c h"),
            (504,"0 97 m 0 3 l 40 3 l 62 77 l 60 3 l 86 3 l 86 97 l 47 97 l 23 21 l 26 97 l h"),
            (608,"81 34 m 53 34 l 53 25 l 53 14 29 14 29 26 c 29 73 l 29 85 54 85 54 73 c 54 60 l 42 60 l 42 43 l 81 43 l 81 71 l 81 90 68 100 41 100 c 14 100 0 91 0 71 c 0 29 l 0 10 14 0 41 0 c 67 0 81 9 81 28 c h")
        ]
        var mark = Path()
        for (x, outline) in letters {
            if let glyph = Path(outline) { mark.addPath(glyph,transform:.init(translationX:x,y:0)) }
        }
        return mark.applying(.init(scaleX:rect.width/689,y:rect.height/100))
    }
}
private struct WindowSetup: NSViewRepresentable {
    final class Surface: NSView {
        override func hitTest(_ point:NSPoint) -> NSView? { nil }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            for type in [NSWindow.ButtonType.closeButton,.miniaturizeButton,.zoomButton] {
                window.standardWindowButton(type)?.isHidden = true
            }
        }
    }
    func makeNSView(context:Context) -> Surface { Surface() }
    func updateNSView(_ view:Surface,context:Context) {}
}
struct Remote: View {
    @Environment(\.openURL) private var openURL
    @ObservedObject var model:Controller
    @State private var secret = ""
    @State private var power = false
    @State private var waking = false
    @State private var setupWake = false
    func key(_ action:String,_ icon:String,_ hint:String,_ hot:KeyEquivalent,_ size:CGFloat = 43,_ raised:Bool = true) -> some View {
        Button { model.press(action) } label: {
            Image(systemName:icon).font(.system(size:15,weight:.regular))
                .foregroundStyle(action == "off" ? Color(red:1,green:0.36,blue:0.32) : Color.white)
                .frame(width:size,height:size)
                .background { if raised { Circle().fill(graphite).overlay(Circle().stroke(edge)).shadow(color:.black.opacity(0.65),radius:2,y:3) } }
                .frame(width:raised ? size : 60,alignment:action.hasPrefix("volume") ? .leading : .trailing)
                .contentShape(raised ? AnyShape(Circle()) : AnyShape(Rectangle()))
        }.keyboardShortcut(hot,modifiers:[]).help(hint).accessibilityLabel(hint)
    }
    @ViewBuilder func logo(_ name:String) -> some View {
        switch name {
        case "NETFLIX":
            Text("NETFLIX").font(.system(size:11,weight:.black)).fixedSize()
                .scaleEffect(x:0.59,y:1)
        case "prime video":
            VStack(spacing:-2) {
                Text("prime")
                Text("video")
                Path { p in
                    p.move(to:CGPoint(x:0,y:1))
                    p.addQuadCurve(to:CGPoint(x:18,y:1),control:CGPoint(x:9,y:7))
                    p.move(to:CGPoint(x:15,y:1))
                    p.addLine(to:CGPoint(x:18,y:1))
                    p.addLine(to:CGPoint(x:17,y:4))
                }.stroke(lineWidth:1).frame(width:18,height:5).padding(.top,2)
            }.font(.system(size:9,weight:.bold,design:.rounded)).tracking(-0.35)
        case "Disney+":
            ZStack {
                Path { p in
                    p.move(to:CGPoint(x:3,y:8))
                    p.addQuadCurve(to:CGPoint(x:27,y:8),control:CGPoint(x:16,y:-5))
                }.stroke(lineWidth:0.85).frame(width:30,height:19)
                Text("Disney+").font(.custom("Noteworthy-Bold",size:10)).fixedSize()
                    .scaleEffect(x:0.86,y:1).offset(y:2)
            }
        default:
            VStack(spacing:-1) {
                Text("Samsung").font(.system(size:6.5,weight:.bold))
                Text("TV Plus").font(.system(size:8,weight:.heavy))
            }.tracking(-0.25)
        }
    }
    func appKey(_ name:String,_ hot:KeyEquivalent) -> some View {
        Button { model.press(name) } label: {
            logo(name).frame(width:37,height:37).contentShape(Circle())
                .background(face,in:Circle()).overlay(Circle().stroke(.black.opacity(0.65)))
                .shadow(color:.black.opacity(0.7),radius:1,y:1)
        }.help("Open "+name).keyboardShortcut(hot,modifiers:[])
    }
    var face:LinearGradient { LinearGradient(colors:[Color(white:0.15),Color(white:0.10)],startPoint:.topLeading,endPoint:.bottomTrailing) }
    var dial:some View {
        ZStack {
            Circle().fill(RadialGradient(colors:[Color(white:0.095),Color(white:0.19),Color(white:0.13)],center:.center,startRadius:27,endRadius:60))
                .overlay(Circle().stroke(.black)).shadow(color:.black,radius:1,y:1)
            ForEach(0..<4,id:\.self) { i in
                let keys = ["UP","RIGHT","DOWN","LEFT"]
                let shortcuts:[KeyEquivalent] = [.upArrow,.rightArrow,.downArrow,.leftArrow]
                Button { model.press(keys[i]) } label: {
                    Sector().fill(Color.white.opacity(0.012)).contentShape(Sector())
                }.rotationEffect(.degrees(Double(i)*90)).help(keys[i]).accessibilityLabel(keys[i])
                    .keyboardShortcut(shortcuts[i],modifiers:[])
            }
            Button { model.press("OK") } label: {
                Circle().fill(face).frame(width:62,height:62).overlay(Circle().stroke(.black)).shadow(color:edge,radius:1,y:1)
            }.keyboardShortcut(.return,modifiers:[]).help("Select").accessibilityLabel("Select")
        }.frame(width:120,height:120)
    }
    var top:some View {
        ZStack {
            Button { power = true } label: {
                Image(systemName:"power").foregroundStyle(.red).frame(width:36,height:21).background(face,in:Capsule()).overlay(Capsule().stroke(.black))
            }.popover(isPresented:$power) {
                VStack {
                    Button("Wake TV (WoL)…") { power = false; waking = true }
                    Button("Power on via Orbit") { power = false; model.press("on") }
                    Button("Power off") { power = false; model.press("off") }
                }.buttonStyle(.bordered).padding()
            }.offset(x:-44,y:-34).help("Power").accessibilityLabel("Power")
            Group {
                if model.lamp == .limited {
                    TimelineView(.animation(minimumInterval:1/30)) { tick in
                        let phase = tick.date.timeIntervalSinceReferenceDate * .pi / 1.5
                        Circle().fill(.orange).shadow(color:.orange,radius:3)
                            .opacity(0.55 + 0.45 * cos(phase))
                    }
                } else {
                    let tint:Color = model.sending || model.busy ? .cyan : model.lamp == .success ? .green : model.lamp == .error ? .red : .black
                    Circle().fill(tint).shadow(color:tint,radius:2)
                }
            }.frame(width:6,height:6).offset(y:-34).help(model.message)
            key("MUTE","mic","Mute / unmute (M)","m",35).offset(y:10)
            Button { model.press("MENU") } label: {
                VStack(spacing:0) {
                    Image(systemName:"gearshape").font(.system(size:10))
                    Text("123").font(.system(size:10,weight:.semibold))
                    HStack(spacing:2) {
                        ForEach([Color.red,.green,.yellow,.blue],id:\.self) { c in Circle().fill(c).frame(width:3,height:3) }
                    }
                }.frame(width:35,height:35).background(face,in:Circle()).overlay(Circle().stroke(.black))
            }.keyboardShortcut("g",modifiers:[]).offset(x:-44,y:26).help("TV menu (G)")
            key("SOURCE","plus.rectangle.on.rectangle","Source (S)","s",35).offset(x:44,y:26)
        }.frame(width:126,height:90)
    }
    var rockers:some View {
        ZStack {
            Capsule().fill(.black).frame(width:123,height:13)
            HStack(spacing:1) {
                ForEach(0..<2,id:\.self) { _ in
                    RoundedRectangle(cornerRadius:4).fill(LinearGradient(colors:[Color(white:0.26),Color(white:0.12),Color(white:0.17)],startPoint:.leading,endPoint:.trailing)).frame(width:59,height:10)
                }
            }.shadow(color:.black,radius:2,y:3)
            HStack(spacing:0) {
                VStack(spacing:0) {
                    key("volumeUp","plus","Volume up (+)","+",32,false)
                    key("volumeDown","minus","Volume down (−)","-",32,false)
                }.frame(width:60,alignment:.leading)
                VStack(spacing:0) {
                    key("channelUp","chevron.up","Channel up (])","]",32,false)
                    key("channelDown","chevron.down","Channel down ([)","[",32,false)
                }.frame(width:60,alignment:.trailing)
            }
        }
    }
    var body:some View {
        VStack(spacing:0) {
            top.padding(.top,12)
            dial.padding(.top,3)
            HStack(spacing:10) {
                key("BACK","arrow.uturn.backward","Back (Esc)",.escape,35)
                key("HOME","house","Home (H)","h",35).offset(y:14)
                key("PLAY_BACK","playpause","Playback (Space)",.space,35)
            }.padding(.top,5)
            rockers.padding(.top,6)
            ZStack {
                appKey("Samsung TV Plus","t").offset(y:-23)
                appKey("NETFLIX","n").offset(x:-45,y:-4)
                appKey("prime video","v").offset(x:45,y:-4)
                appKey("Disney+","d").offset(y:22)
            }.frame(height:82)
            Spacer().frame(width:150)
            Button { model.setup = true } label: {
                Wordmark().fill(LinearGradient(colors:[Color(white:0.61),Color(white:0.44)],startPoint:.top,endPoint:.bottom))
                    .frame(width:76,height:11).shadow(color:.black,radius:0.5,y:1)
                    .frame(width:94,height:32).contentShape(Rectangle())
                    .padding(.vertical,22)
            }.accessibilityLabel("Samsung TV settings").help("SmartThings settings").disabled(model.sending || model.busy).padding(.bottom,15)
        }.frame(width:150,height:674)
        .background {
            Color.clear.contentShape(Rectangle()).gesture(WindowDragGesture())
                #if !CHECK
                .background(WindowSetup())
                #endif
        }
        .background(LinearGradient(stops:[.init(color:.black,location:0),.init(color:Color(white:0.26),location:0.033),.init(color:Color(white:0.115),location:0.095),.init(color:Color(white:0.09),location:0.89),.init(color:Color(white:0.24),location:0.965),.init(color:.black,location:1)],startPoint:.leading,endPoint:.trailing),in:RoundedRectangle(cornerRadius:7))
        .buttonStyle(Touch()).foregroundStyle(.white).preferredColorScheme(.dark)
        .contextMenu {
            ForEach(["PLAY","PAUSE","REWIND","FF","EXIT","MUTE"],id:\.self) { k in Button(k) { model.press(k) } }
            Button("SmartThings…") { model.setup = true }.disabled(model.sending || model.busy)
        }
        .sheet(isPresented:$waking) { WakePanel() }
        .sheet(isPresented:$model.setup,onDismiss:{ secret = ""; model.cancelPair() }) {
            VStack(alignment:.leading,spacing:14) {
                if model.pairing {
                    Text("Pair \(model.tv?.title ?? "TV")").font(.title2.bold())
                    if model.verifying { ProgressView().controlSize(.small) }
                    else {
                        Text("Use these SmartThings buttons only while the Orbit request is visible on your TV.")
                        HStack {
                            ForEach(["LEFT","UP","OK","DOWN","RIGHT"],id:\.self) { key in
                                Button { model.press(key,approval:true) } label: {
                                    if key == "OK" { Text("OK") }
                                    else { Image(systemName:"arrow."+key.lowercased()) }
                                }.accessibilityLabel(key)
                            }
                        }.disabled(model.sending || !model.hasCloud)
                    }
                    Button("Cancel pairing") { model.cancelPair(); model.message = "Cancelled" }
                } else {
                Text("SmartThings").font(.title2.bold())
                Button("Wake TV without a token…") { setupWake = true }
                    .sheet(isPresented:$setupWake) { WakePanel() }
                VStack(alignment:.leading,spacing:6) {
                    Link("Create a SmartThings token ↗",destination:URL(string:"https://account.smartthings.com/tokens")!)
                    Text("Use the Samsung account that controls your TV. Under **Authorized Scopes → Devices**, select only these three permissions.")
                    ForEach(["List all devices", "See all devices", "Control all devices"], id:\.self) { scope in
                        Label(scope,systemImage:"checkmark").fontWeight(.medium)
                    }
                    Text("Click **Generate Token**, then paste it below.")
                }.fixedSize(horizontal:false,vertical:true)
                SecureField("Personal access token",text:$secret)
                Text("Cloud tokens stay in memory until you disconnect or quit. Pair locally to reconnect without one. Orbit saves the TV pairing in Application Support.").font(.callout).foregroundStyle(.secondary)
                if !model.devices.isEmpty {
                    Picker("TV",selection:$model.chosen) {
                        Text("Choose a TV").tag("")
                        ForEach(model.devices) { Text($0.title).tag($0.id) }
                    }.onChange(of:model.chosen) { _,id in if !id.isEmpty { model.select() } }
                }
                if model.tv != nil {
                    Divider()
                    Text("Local Wi-Fi").font(.headline)
                    if model.hasLocal {
                        Toggle("Use SmartThings instead",isOn:$model.cloudOnly).disabled(!model.hasCloud)
                        Button("Remove local pairing",role:.destructive) { model.forgetLocal() }
                    }
                    Text("Enter this TV’s IP address on your trusted home network. Turn on the TV first.")
                    HStack {
                        TextField("TV IP address",text:$model.address)
                        Button(model.hasLocal ? "Pair again" : "Pair locally") { model.pair() }
                            .disabled(model.address.isEmpty)
                    }
                }
                HStack {
                    Button("Disconnect cloud",role:.destructive) { model.forget(); secret = "" }
                    Spacer()
                    Button("Close") { model.setup = false }.keyboardShortcut(.cancelAction)
                    Button("Connect") { Task { await model.connect(secret); secret = "" } }
                        .keyboardShortcut(.defaultAction).disabled(secret.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                }
                }
                Text(model.message).foregroundStyle(model.failed ? Color.orange : Color.secondary).fixedSize(horizontal:false,vertical:true)
            }.frame(width:340).padding(24).disabled(model.busy || model.sending).interactiveDismissDisabled(model.busy || model.pairing)
            .alert("Local pairing verified", isPresented:$model.showTokenReminder) {
                Button("Manage tokens on SmartThings") {
                    openURL(URL(string:"https://account.smartthings.com/tokens")!)
                }
                Button("Let it expire", role:.cancel) {}
            } message: {
                Text("Local control no longer needs your SmartThings token. Anyone with a copy could control your TV and other authorised devices while it’s valid.\n\nIf you’ve finished pairing your TVs, delete the Orbit token on SmartThings or let it expire. New tokens expire 24 hours after creation. Cloud controls need a valid token.")
            }
        }
    }
}
#if !CHECK
@main struct Orbit: App {
    @StateObject private var model = Controller()
    var body: some Scene {
        Window("Orbit",id:"remote") {
            Remote(model:model).containerBackground(.clear,for:.window)
                .task { model.start() }
        }.windowResizability(.contentSize).windowStyle(.plain)
    }
}
#endif
