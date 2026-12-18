import Foundation
@main struct Inspect {
    @MainActor static func main() async {
        let tv = LocalRemote(host:CommandLine.arguments[1])
        defer { tv.close() }
        do { print(try await tv.inspect()) }
        catch { print("TV check:",error.localizedDescription,"TLS identity obtained:",!tv.trust.pin.isEmpty) }
    }
}
