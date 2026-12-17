import SwiftUI
@main struct Check {
    @MainActor static func main() async throws {
        let model = Controller()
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
