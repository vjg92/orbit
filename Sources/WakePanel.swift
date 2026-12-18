import SwiftUI

struct WakePanel: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("orbit.wake.targets") private var archive = Data()
    @State private var entries = [WakeTarget]()
    @State private var selected = ""
    @State private var ip = ""
    @State private var mac = ""
    @State private var status = "No SmartThings token or TV pairing required."
    @State private var working = false
    var target: WakeTarget? { entries.first{ $0.id == selected } }

    func remember(_ tv:WakeTarget) {
        entries.removeAll { $0.id == tv.id }
        entries.insert(tv,at:0)
        selected = tv.id
        archive = (try? JSONEncoder().encode(entries)) ?? Data()
    }
    func scan() async {
        working = true
        defer { working = false }
        status = "Looking for Samsung TVs…"
        let hosts = await Task.detached { WakeTarget.discover() }.value
        var count = 0
        for host in hosts.sorted() {
            if let (tv,_) = try? await WakeTarget.read(host) {
                remember(tv)
                count += 1
            }
        }
        status = count == 0 ? "No TVs discovered. Use a saved TV or enter its address below." : "Check the selected TV before waking it."
    }
    func wake() async {
        working = true
        defer { working = false }
        do {
            let address = ip.trimmingCharacters(in:.whitespacesAndNewlines)
            let tv:WakeTarget
            if !mac.isEmpty {
                guard let value = WakeTarget.normalize(mac) else { throw Failure("Use six pairs of hex digits separated by colons.") }
                tv = WakeTarget(model:"Manual TV",host:address,mac:value)
            } else if !address.isEmpty {
                status = "Looking up the TV’s MAC address…"
                tv = try await WakeTarget.read(address).0
            } else if let target { tv = target }
            else { throw Failure("Select a TV or enter its address.") }
            status = "Sending wake packets…"
            try await tv.send()
            remember(tv)
            ip = ""
            mac = ""
            if tv.host.isEmpty {
                status = "Wake packets sent. Without an IP address, check the TV screen for confirmation."
                return
            }
            status = "Packets sent. Checking TV power…"
            status = try await tv.confirmed() ? "TV confirmed on." : "Wake not confirmed. Check the TV screen, network and Power On with Mobile setting."
        } catch { status = error.localizedDescription }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Wake over Wi-Fi").font(.title2.bold())
            Text("Keep your Mac and TV on the same local network. The TV must support network wake in standby.")
            if !entries.isEmpty {
                Picker("TV",selection:$selected) {
                    ForEach(entries) { tv in Text(tv.label).tag(tv.id) }
                }.disabled(!mac.isEmpty || !ip.isEmpty)
                if let target {
                    HStack {
                        Text(target.mac).font(.system(.caption,design:.monospaced))
                        Spacer()
                        Button("Forget address") {
                            entries.removeAll { $0.id == selected }
                            selected = entries.first?.id ?? ""
                            archive = (try? JSONEncoder().encode(entries)) ?? Data()
                        }
                    }
                }
            }
            Button("Find TVs") { Task { await scan() } }
            Divider()
            Text("Manual address").font(.headline)
            Text("Enter the TV’s IP to look it up, or use its active MAC address from your router if the TV is asleep. Manual entries override the picker.").font(.callout)
            TextField("TV IP address (optional)",text:$ip)
            TextField("TV MAC address (optional)",text:$mac)
            Text(status).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            HStack {
                if working { ProgressView().controlSize(.small) }
                Spacer()
                Button("Close") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Wake TV") { Task { await wake() } }
                    .disabled(target == nil && mac.isEmpty && ip.isEmpty)
            }
        }.frame(width:340).padding(22).disabled(working).interactiveDismissDisabled(working)
        .task {
            entries = (try? JSONDecoder().decode([WakeTarget].self,from:archive)) ?? []
            selected = entries.first?.id ?? ""
            if entries.isEmpty { await scan() }
        }
    }
}
