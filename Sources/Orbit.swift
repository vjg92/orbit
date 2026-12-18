import SwiftUI
import Security

struct Device: Codable, Identifiable {
    let deviceId: String
    let label: String?
    let name: String
    let components: [Component]
    struct Component: Codable {
        let id: String
        let capabilities: [Capability]
        struct Capability: Codable { let id: String }
    }
    var id: String { deviceId }
    var title: String { label ?? name }
    var caps: Set<String> { Set(components.first{$0.id == "main"}?.capabilities.map(\.id) ?? []) }
}
struct Page: Decodable {
    let items: [Device]
    let _links: Links?
    struct Links: Decodable {
        let next: Next?
        struct Next: Decodable { let href: String }
    }
}
struct Failure: LocalizedError {
    let errorDescription: String?
    init(_ reason: String) { errorDescription = reason }
}
struct Command: Codable {
    var component = "main"
    let capability: String
    let command: String
    var arguments: [String] = []
    static func make(_ key: String) -> Self {
        let apps = ["NETFLIX":"3201907018807","prime video":"3201910019365","Disney+":"3201901017640","Samsung TV Plus":"com.samsung.tv.tvPlusDeeplinker"]
        if let id = apps[key] { return Self(capability:"custom.launchapp",command:"launchApp",arguments:[id]) }
        switch key {
        case "on","off": return Self(capability:"switch",command:key)
        case "volumeUp","volumeDown": return Self(capability:"audioVolume",command:key)
        case "channelUp","channelDown": return Self(capability:"tvChannel",command:key)
        default: return Self(capability:"samsungvd.remoteControl",command:"send",arguments:[key,"PRESS_AND_RELEASED"])
        }
    }
}
enum Vault {
    static let query: [String:Any] = [kSecClass as String:kSecClassGenericPassword,
        kSecAttrService as String:"local.orbit.tv", kSecAttrAccount as String:"SmartThings"]
    static func load(_ account:String = "SmartThings") throws -> String {
        var q = query
        q[kSecAttrAccount as String] = account
        q[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary,&result)
        if status == errSecItemNotFound { return "" }
        guard status == 0, let data = result as? Data else { throw Failure("Keychain unavailable") }
        return String(decoding:data,as:UTF8.self)
    }
    static func save(_ value: String,_ account:String = "SmartThings") throws {
        var query = Self.query
        query[kSecAttrAccount as String] = account
        let fields = [kSecValueData as String: Data(value.utf8)]
        var status = SecItemUpdate(query as CFDictionary, fields as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query.merging(fields){_,v in v} as CFDictionary,nil)
        }
        if status != 0 { throw Failure("Couldn’t save to Keychain") }
    }
}
struct Throttle: LocalizedError {
    let delay: Double
    var errorDescription: String? { "Rate limited · retry in \(Int(delay)) seconds" }
}
@MainActor final class Controller: ObservableObject {
    enum Lamp { case idle, success, limited, error }
    @Published private(set) var lamp = Lamp.idle
    private var timer: Task<Void,Never>?
    func light(_ state:Lamp, seconds:Double = 2) {
        timer?.cancel()
        lamp = state
        guard state != .idle else { return }
        let deadline = ContinuousClock.now.advanced(by:.seconds(seconds))
        timer = Task { [weak self] in
            do { try await Task.sleep(until:deadline,tolerance:.zero,clock:.continuous) } catch { return }
            self?.lamp = .idle
        }
    }
    @Published var devices = [Device]()
    @Published var chosen = UserDefaults.standard.string(forKey:"tv") ?? ""
    @Published var message = "Connect SmartThings"
    @Published var setup = false
    @Published var busy = false
    @Published var failed = false
    private var token = ""
    private var queue = [String]()
    private var draining = false
    var tv: Device? { devices.first{$0.id == chosen} }
    @Published var address = ""
    @Published var pairing = false
    @Published var verifying = false
    @Published var paired = UserDefaults.standard.stringArray(forKey:"pairedTVs") ?? []
    private var local:LocalRemote?
    private var pending:LocalRemote?
    private var attempt = UUID()
    var hasLocal:Bool { paired.contains(chosen) }
    var hasCloud:Bool { !token.isEmpty }
    func cancelPair() {
        attempt = UUID()
        pending?.close()
        pending = nil
        pairing = false
        verifying = false
    }
    func disconnect() {
        local?.close()
        local = nil
    }
    func pair() {
        guard let tv, !pairing, !sending, !busy else { return }
        let ip = address.trimmingCharacters(in:.whitespacesAndNewlines)
        guard Pairing.valid(ip) else { report(Failure("Enter the TV’s private IPv4 address")); return }
        disconnect()
        let client = LocalRemote(host:ip)
        let current = UUID()
        attempt = current
        pending = client
        pairing = true
        verifying = true
        failed = false
        message = "Checking TV…"
        Task {
            do {
                let model = try await client.inspect()
                guard current == attempt else { return }
                verifying = false
                message = "On \(model), highlight Allow for Orbit and select OK."
                let issued = try await client.open()
                guard current == attempt else { return }
                verifying = true
                message = "Checking local reconnection…"
                let pin = client.trust.pin
                client.close()
                let fresh = LocalRemote(host:ip,pin:pin)
                pending = fresh
                let verified = try await fresh.open(saved:issued)
                guard current == attempt else { return }
                try Pairing(host:ip,pin:pin,token:verified,device:tv).save()
                if !paired.contains(tv.id) { paired.append(tv.id) }
                UserDefaults.standard.set(paired,forKey:"pairedTVs")
                local = fresh
                cloudOnly = false
                pending = nil
                cancelPair()
                failed = false
                light(.success)
                message = "Paired · local reconnection verified"
            } catch {
                guard current == attempt else { return }
                cancelPair()
                report(error)
            }
        }
    }
    func forgetLocal() {
        guard hasLocal else { return }
        var query = Vault.query
        query[kSecAttrAccount as String] = "LAN."+chosen
        let status = SecItemDelete(query as CFDictionary)
        guard status == 0 || status == errSecItemNotFound else { report(Failure("Keychain deletion failed")); return }
        disconnect()
        paired.removeAll { $0 == chosen }
        UserDefaults.standard.set(paired,forKey:"pairedTVs")
        address = ""
        message = "Removed local pairing"
    }
    func deliver(_ key:String,to tv:Device) async throws {
        if local?.socket == nil { disconnect() }
        if local == nil {
            guard let saved = try Pairing.load(tv.id) else { throw Failure("Pair this TV again") }
            let remote = LocalRemote(host:saved.host,pin:saved.pin)
            do {
                let updated = try await remote.open(saved:saved.token)
                if updated != saved.token {
                    try Pairing(host:saved.host,pin:saved.pin,token:updated,device:tv).save()
                }
                local = remote
            } catch { remote.close(); throw error }
        }
        guard let local else { throw Failure("TV unavailable") }
        try await local.send(key)
    }
    let base = "https://api.smartthings.com/v1/devices"
    let session = URLSession(configuration:.ephemeral)
    func request(_ path:String, _ secret:String, _ action:Command? = nil) async throws -> Data {
        guard let url = URL(string:path), url.scheme == "https", url.host == "api.smartthings.com" else { throw Failure("Invalid SmartThings URL") }
        var req = URLRequest(url:url,timeoutInterval:12)
        req.setValue("Bearer "+secret,forHTTPHeaderField:"Authorization")
        if let action {
            req.httpMethod = "POST"
            req.setValue("application/json",forHTTPHeaderField:"Content-Type")
            req.httpBody = try JSONEncoder().encode(["commands":[action]])
        }
        let (data,response) = try await session.data(for:req)
        switch (response as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200..<300: return data
        case 401: throw Failure("Renew your token")
        case 403: throw Failure("Check token permissions")
        case 422: throw Failure("Unsupported command")
        case 429:
            let retry = (response as? HTTPURLResponse)?.value(forHTTPHeaderField:"Retry-After")
            throw Throttle(delay:min(86400,max(1,retry.flatMap(Double.init) ?? 60)))
        default: throw Failure("SmartThings unavailable")
        }
    }
    func start(loadPairing: (String) throws -> Pairing? = { try Pairing.load($0) },
               loadCloud: () throws -> String = { try Vault.load() }) async {
        for id in paired {
            if let item = try? loadPairing(id), !devices.contains(where:{$0.id == id}) {
                devices.append(item.device)
                if id == chosen { address = item.host }
            }
        }
        if hasLocal && tv != nil { message = "Local Wi-Fi"; return }
        do {
            let saved = try loadCloud()
            if !saved.isEmpty { await connect(saved,save:false) }
        } catch { report(error) }
    }
    func report(_ error:Error) {
        if let limit = error as? Throttle { light(.limited,seconds:limit.delay) }
        else { light(.error,seconds:5) }
        failed = true
        message = error.localizedDescription
    }
    func connect(_ input:String,save:Bool = true) async {
        guard !busy, !draining, !pairing else { return }
        busy = true
        light(.idle)
        defer { busy = false }
        failed = false
        message = "Finding TVs…"
        let secret = input.trimmingCharacters(in:.whitespacesAndNewlines)
        do {
            var next:String? = base
            var found = [Device]()
            var seen = Set<String>()
            while let path = next, seen.insert(path).inserted {
                let data = try await request(path,secret)
                let page = try JSONDecoder().decode(Page.self,from:data)
                found += page.items.filter { !$0.caps.isDisjoint(with:["samsungvd.remoteControl","tvChannel"]) }
                next = page._links?.next?.href
            }
            guard !found.isEmpty else { throw Failure("No TVs found in this account") }
            if save { try Vault.save(secret) }
            token = secret
            devices = found + devices.filter { d in paired.contains(d.id) && !found.contains(where:{$0.id == d.id}) }
            if tv == nil { chosen = found.count == 1 ? found[0].id : "" }
            message = tv == nil ? "Select your TV" : "Ready"
            if tv != nil { select() } else { setup = true }
        } catch { report(error) }
    }
    func select() {
        light(.idle)
        cloudOnly = false
        disconnect()
        address = (try? Pairing.load(chosen))?.host ?? ""
        guard tv != nil else { return }
        UserDefaults.standard.set(chosen,forKey:"tv")
        message = hasLocal ? "Local Wi-Fi" : "Ready"
        failed = false
        setup = false
    }
    func forget() {
        light(.idle)
        let code = SecItemDelete(Vault.query as CFDictionary)
        guard code == 0 || code == errSecItemNotFound else { report(Failure("Keychain deletion failed")); return }
        disconnect()
        devices.removeAll { !paired.contains($0.id) }
        cloudOnly = false
        token = ""
        if !hasLocal {
            chosen = ""
            UserDefaults.standard.removeObject(forKey:"tv")
        }
        failed = false
        message = "SmartThings token removed"
    }
    @Published var sending = false
    @Published var cloudOnly = false
    func press(_ key:String,approval:Bool = false) {
        guard !busy, !verifying, (!setup && !pairing) || (approval && pairing && !sending) else { return }
        guard let tv else { setup = true; return }
        guard queue.count < 8 else { return }
        queue.append(key)
        if draining { return }
        draining = true
        sending = true
        Task {
            defer { draining = false; sending = false }
            while !queue.isEmpty {
                let key = queue.removeFirst()
                let cmd = Command.make(key)
                do {
                    if hasLocal && !approval && !cloudOnly {
                        do { try await deliver(key,to:tv) }
                        catch { disconnect(); throw error }
                        failed = false
                        light(.success)
                        message = key + " · sent over Wi-Fi"
                        continue
                    }
                    guard !token.isEmpty else { throw Failure("Connect SmartThings first") }
                    guard tv.caps.contains(cmd.capability) else { throw Failure("TV lacks \(cmd.capability)") }
                    let data = try await request(base+"/"+tv.id+"/commands",token,cmd)
                    struct Reply: Decodable {
                        struct Result: Decodable { let status:String }
                        let results:[Result]
                    }
                    let reply = try JSONDecoder().decode(Reply.self,from:data)
                    if approval && !pairing { return }
                    guard let status = reply.results.first?.status, ["ACCEPTED","COMPLETED","SUCCESS"].contains(status) else { throw Failure("TV command rejected") }
                    failed = false
                    light(.success)
                    if !approval { message = key + " · " + status.lowercased() }
                } catch {
                    queue.removeAll()
                    if approval && !pairing { return }
                    report(error)
                }
            }
        }
    }
}
