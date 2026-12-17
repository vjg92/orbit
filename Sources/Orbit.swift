import SwiftUI
import Security

struct Device: Decodable, Identifiable {
    let deviceId: String
    let label: String?
    let name: String
    let components: [Component]
    struct Component: Decodable {
        let id: String
        let capabilities: [Capability]
        struct Capability: Decodable { let id: String }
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
    static func load() throws -> String {
        var q = query
        q[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary,&result)
        if status == errSecItemNotFound { return "" }
        guard status == 0, let data = result as? Data else { throw Failure("Keychain unavailable") }
        return String(decoding:data,as:UTF8.self)
    }
    static func save(_ value: String) throws {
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
    func start() async {
        do {
            let saved = try Vault.load()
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
        guard !busy, !draining else { return }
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
            devices = found
            if tv == nil { chosen = found.count == 1 ? found[0].id : "" }
            message = tv == nil ? "Select your TV" : "Ready"
            if tv != nil { select() } else { setup = true }
        } catch { report(error) }
    }
    func select() {
        light(.idle)
        guard tv != nil else { return }
        UserDefaults.standard.set(chosen,forKey:"tv")
        message = "Ready"
        failed = false
        setup = false
    }
    func forget() {
        light(.idle)
        let code = SecItemDelete(Vault.query as CFDictionary)
        guard code == 0 || code == errSecItemNotFound else { report(Failure("Keychain deletion failed")); return }
        devices = []
        token = ""
        chosen = ""
        UserDefaults.standard.removeObject(forKey:"tv")
        failed = false
        message = "Connect SmartThings"
    }
    @Published var sending = false
    func press(_ key:String) {
        guard !busy, !setup else { return }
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
                    guard tv.caps.contains(cmd.capability) else { throw Failure("TV lacks \(cmd.capability)") }
                    let data = try await request(base+"/"+tv.id+"/commands",token,cmd)
                    struct Reply: Decodable {
                        struct Result: Decodable { let status:String }
                        let results:[Result]
                    }
                    let reply = try JSONDecoder().decode(Reply.self,from:data)
                    guard let status = reply.results.first?.status, ["ACCEPTED","COMPLETED","SUCCESS"].contains(status) else { throw Failure("TV command rejected") }
                    failed = false
                    light(.success)
                    message = key + " · " + status.lowercased()
                } catch { queue.removeAll(); report(error) }
            }
        }
    }
}
