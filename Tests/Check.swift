import SwiftUI
@main struct Check {
    @MainActor static func main() async throws {
        let model = Controller()
        let wake = WakeTarget(model:"Test",host:"",mac:"02-ab-cd-00-01-ef")
        let bytes = try wake.packet()
        precondition(bytes.count == 102 && bytes.prefix(6).allSatisfy{$0 == 255})
        for offset in stride(from:6,to:102,by:6) {
            precondition(Array(bytes[offset..<(offset+6)]) == [2,171,205,0,1,239])
        }
        for bad in ["FF:FF:FF:FF:FF:FF","00:00:00:00:00:00","01:00:00:00:00:01","invalid","00:00:00:00:00"] {
            precondition(WakeTarget.normalize(bad) == nil)
        }
        print("Wake packet and MAC validation passed")
        precondition(Pairing.valid("192.168.1.12") && Pairing.valid("172.16.10.8"))
        for bad in ["172.32.0.1","127.0.0.1","10.1.2.3@other","8.8.8.8","10.2.3.256","localhost"] {
            precondition(!Pairing.valid(bad))
        }
        let first = try LocalRemote.connected(Data(#"{"event":"ms.channel.connect","data":{"token":"sample"}}"#.utf8),saved:"")
        let next = try LocalRemote.connected(Data(#"{"event":"ms.channel.connect","data":{}}"#.utf8),saved:"sample")
        precondition(first == "sample" && next == first)
        let unrelated = try LocalRemote.connected(Data(#"{"event":"ms.channel.ready"}"#.utf8),saved:"sample")
        precondition(unrelated == nil)
        for event in ["ms.channel.unauthorized","ms.channel.timeOut","ms.channel.connect","ms.error"] {
            do {
                _ = try LocalRemote.connected(JSONEncoder().encode(["event":event]),saved:"")
                fatalError("Unexpected authorization")
            } catch is Failure {}
        }
        for (key,expected) in ["OK":"ENTER","BACK":"RETURN","volumeUp":"VOLUP","volumeDown":"VOLDOWN","channelUp":"CHUP","channelDown":"CHDOWN","UP":"UP","LEFT":"LEFT","RIGHT":"RIGHT","DOWN":"DOWN","HOME":"HOME","MUTE":"MUTE"] {
            let data = Data(try LocalRemote.packet(key).utf8)
            let body = try JSONSerialization.jsonObject(with:data) as! [String:Any]
            let params = body["params"] as! [String:String]
            precondition(params["DataOfCmd"] == "KEY_"+expected && params["Cmd"] == "Click")
        }
        print("Local pairing parser, endpoint and key checks passed")
        precondition(model.lamp == .idle)
        model.light(.success)
        try await Task.sleep(for:.seconds(1))
        model.light(.success)
        try await Task.sleep(for:.seconds(1.8))
        precondition(model.lamp == .success)
        try await Task.sleep(for:.seconds(0.4))
        precondition(model.lamp == .idle)
        model.report(Throttle(delay:1))
        precondition(model.lamp == .limited)
        try await Task.sleep(for:.seconds(1.15))
        precondition(model.lamp == .idle)
        print("Light timing and reset passed")
        let page = try JSONDecoder().decode(Page.self,from:Data(#"{"items":[{"name":"TV","deviceId":"test","components":[{"id":"main","capabilities":[{"id":"samsungvd.remoteControl"}]}]}]}"#.utf8))
        precondition(page.items[0].caps.contains("samsungvd.remoteControl"))
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at:dir) }
        let store = PairingStore(directory:dir)
        let tv = page.items[0]
        for value in ["first","replacement"] {
            try store.save(Pairing(host:"192.168.1.12",pin:"test",token:value,device:tv))
            let saved = try store.load(tv.id)
            precondition(saved?.token == value)
        }
        let files = try fm.contentsOfDirectory(at:dir,includingPropertiesForKeys:nil)
        precondition(files.count == 1)
        for (url,mode) in [(dir,0o700),(files[0],0o600)] {
            let attrs = try fm.attributesOfItem(atPath:url.path)
            precondition(attrs[.posixPermissions] as? Int == mode)
        }
        let restored = Controller(store:store)
        restored.paired = [tv.id]
        restored.chosen = tv.id
        restored.start()
        precondition(restored.tv?.id == tv.id && restored.hasLocal && !restored.hasCloud && !restored.cloudOnly)
        try store.remove(tv.id)
        try store.remove(tv.id)
        let missing = Controller(store:store)
        missing.chosen = tv.id
        missing.paired = [tv.id]
        missing.start()
        precondition(!missing.hasLocal && missing.tv == nil)
        print("Paired startup without SmartThings credentials passed")
        for key in ["UP","DOWN","LEFT","RIGHT","OK","BACK","HOME","SOURCE","MUTE","PLAY","PAUSE","FF","REWIND","PLAY_BACK","EXIT","MENU"] {
            let cmd = Command.make(key)
            precondition(cmd.arguments == [key,"PRESS_AND_RELEASED"] && cmd.command == "send")
        }
        for key in ["on","off","volumeUp","volumeDown","channelUp","channelDown"] {
            precondition(Command.make(key).command == key && Command.make(key).arguments.isEmpty)
        }
        print("22 commands passed")
        _ = NSApplication.shared
        let renderer = ImageRenderer(content:Remote(model:Controller()))
        let png = NSBitmapImageRep(cgImage:renderer.cgImage!).representation(using:.png,properties:[:])!
        try png.write(to:URL(fileURLWithPath:".build/check.png"))
    }
}
