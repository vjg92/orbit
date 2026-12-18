import Foundation
@main struct WakeCheck {
    @MainActor static func main() async throws {
        let hosts = await Task.detached { WakeTarget.discover() }.value
        let host = CommandLine.arguments[1]
        print("Discovered target:",hosts.contains(host))
        let (tv,state) = try await WakeTarget.read(host)
        print(tv.model,state)
        guard CommandLine.arguments.count == 4, tv.model == CommandLine.arguments[2],
              tv.mac == CommandLine.arguments[3], state == "standby" else { return }
        try await tv.send()
        print("Packets sent. Wake confirmed:",try await tv.confirmed())
        print("Final state:",try await WakeTarget.read(host).1)
    }
}
