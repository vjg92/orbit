import Foundation
import CryptoKit
import Security

struct Pairing: Codable {
    let host: String
    let pin: String
    let token: String
    let device: Device
    static func valid(_ host:String) -> Bool {
        let parts = host.split(separator:".",omittingEmptySubsequences:false).compactMap { UInt8($0) }
        guard parts.count == 4, parts.map(String.init).joined(separator:".") == host else { return false }
        return parts[0] == 10 || (parts[0] == 192 && parts[1] == 168) ||
            (parts[0] == 172 && (16...31).contains(parts[1]))
    }
}

struct PairingStore {
    let directory: URL
    init(directory: URL = URL.applicationSupportDirectory.appending(path:"Orbit/Pairings")) {
        self.directory = directory
    }

    private func file(_ id:String) -> URL {
        let key = SHA256.hash(data:Data(id.utf8)).map { String(format:"%02x",$0) }.joined()
        return directory.appendingPathComponent(key + ".json")
    }

    func load(_ id:String) throws -> Pairing? {
        do {
            let item = try JSONDecoder().decode(Pairing.self,from:Data(contentsOf:file(id)))
            guard item.device.id == id else { throw Failure("Pairing does not match this TV") }
            return item
        } catch CocoaError.fileReadNoSuchFile { return nil }
    }

    func save(_ item:Pairing) throws {
        let fm = FileManager.default
        let permissions: [FileAttributeKey:Any] = [.posixPermissions:0o700]
        try fm.createDirectory(at:directory,withIntermediateDirectories:true,attributes:permissions)
        try fm.setAttributes(permissions,ofItemAtPath:directory.path)
        let destination = file(item.device.id)
        let temporary = directory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at:temporary) }
        try JSONEncoder().encode(item).write(to:temporary,options:.withoutOverwriting)
        try fm.setAttributes([.posixPermissions:0o600],ofItemAtPath:temporary.path)
        guard rename(temporary.path,destination.path) == 0 else { throw Failure("Cannot save local pairing") }
    }

    func remove(_ id:String) throws {
        do { try FileManager.default.removeItem(at:file(id)) }
        catch CocoaError.fileNoSuchFile { }
    }
}

// Samsung supplies a self-signed certificate. Trust the selected endpoint on
// initial pairing only, then require the same certificate before sending a token.
final class TVTrust: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    let host:String
    private let lock = NSLock()
    private var fingerprint:String
    var pin:String { lock.withLock { fingerprint } }
    init(host:String, pin:String) { self.host = host; fingerprint = pin }
    func urlSession(_ session:URLSession, task:URLSessionTask, willPerformHTTPRedirection response:HTTPURLResponse,
                    newRequest request:URLRequest, completionHandler:@escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
    func urlSession(_ session:URLSession, didReceive challenge:URLAuthenticationChallenge,
                    completionHandler:@escaping (URLSession.AuthChallengeDisposition,URLCredential?) -> Void) {
        let space = challenge.protectionSpace
        guard space.authenticationMethod == NSURLAuthenticationMethodServerTrust, space.host == host,
              space.port == 8002, let trust = space.serverTrust,
              let leaf = (SecTrustCopyCertificateChain(trust) as? [SecCertificate])?.first else {
            completionHandler(.cancelAuthenticationChallenge,nil); return
        }
        let hash = Data(SHA256.hash(data:SecCertificateCopyData(leaf) as Data)).base64EncodedString()
        let matches = lock.withLock {
            if fingerprint.isEmpty { fingerprint = hash }
            return fingerprint == hash
        }
        if matches { completionHandler(.useCredential,URLCredential(trust:trust)) }
        else { completionHandler(.cancelAuthenticationChallenge,nil) }
    }
}

@MainActor final class LocalRemote {
    let trust:TVTrust
    let session:URLSession
    var socket:URLSessionWebSocketTask?
    private var listener:Task<Void,Never>?
    init(host:String,pin:String = "") {
        trust = TVTrust(host:host,pin:pin)
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 6
        config.urlCache = nil
        session = URLSession(configuration:config,delegate:trust,delegateQueue:nil)
    }
    func close() {
        listener?.cancel()
        socket?.cancel(with:.goingAway,reason:nil)
        socket = nil
        session.invalidateAndCancel()
    }
    struct TV:Decodable {
        let modelName:String
        let PowerState:String?
        let TokenAuthSupport:String?
        let wifiMac:String?
        let networkType:String?
    }
    func info() async throws -> TV {
        guard Pairing.valid(trust.host), let url = URL(string:"https://\(trust.host):8002/api/v2/") else { throw Failure("Enter a private IPv4 address") }
        let (data,_) = try await session.data(from:url)
        struct Info: Decodable {
            let device:TV
        }
        return try JSONDecoder().decode(Info.self,from:data).device
    }
    func inspect() async throws -> String {
        let tv = try await info()
        guard !trust.pin.isEmpty, tv.TokenAuthSupport != "false" else { throw Failure("Secure pairing unavailable") }
        guard tv.PowerState?.lowercased() != "standby" else { throw Failure("Turn the TV on first") }
        return tv.modelName
    }
    static func connected(_ data:Data, saved:String) throws -> String? {
        let body = try JSONSerialization.jsonObject(with:data) as? [String:Any]
        switch body?["event"] as? String {
        case "ms.channel.connect":
            let payload = body?["data"] as? [String:Any]
            let token = payload?["token"] as? String ?? (payload?["token"] as? NSNumber)?.stringValue ?? saved
            guard !token.isEmpty else { throw Failure("TV did not return a pairing token") }
            return token
        case "ms.channel.unauthorized","ms.channel.timeOut","ms.error":
            throw Failure("TV declined or timed out. Check Allowed Devices and retry.")
        default: return nil
        }
    }
    func open(saved:String = "") async throws -> String {
        guard Pairing.valid(trust.host), saved.isEmpty || !trust.pin.isEmpty,
              var url = URLComponents(string:"wss://\(trust.host):8002/api/v2/channels/samsung.remote.control") else { throw Failure("Invalid TV endpoint") }
        url.queryItems = [URLQueryItem(name:"name",value:Data("Orbit".utf8).base64EncodedString())]
        if !saved.isEmpty { url.queryItems?.append(URLQueryItem(name:"token",value:saved)) }
        guard let endpoint = url.url else { throw Failure("Invalid TV address") }
        let ws = session.webSocketTask(with:endpoint)
        socket = ws
        ws.resume()
        let timeout = Task {
            do { try await Task.sleep(for:.seconds(saved.isEmpty ? 45 : 8)) } catch { return }
            ws.cancel(with:.goingAway,reason:nil)
        }
        defer { timeout.cancel() }
        while true {
            let data:Data
            switch try await ws.receive() {
            case .string(let s): data = Data(s.utf8)
            case .data(let d): data = d
            @unknown default: continue
            }
            if let result = try Self.connected(data,saved:saved) {
                guard !trust.pin.isEmpty else { throw Failure("TV identity unavailable") }
                listener = Task { [weak self] in
                    do {
                        while !Task.isCancelled { _ = try await ws.receive() }
                    } catch {
                        if self?.socket === ws { self?.close() }
                    }
                }
                return result
            }
        }
    }
    static func packet(_ key:String) throws -> String {
        let keys = ["volumeUp":"VOLUP","volumeDown":"VOLDOWN","channelUp":"CHUP","channelDown":"CHDOWN",
                    "OK":"ENTER","BACK":"RETURN","off":"POWEROFF","on":"POWERON","PLAY_BACK":"PLAYPAUSE"]
        let cmd = Command.make(key)
        let body:[String:Any]
        if cmd.command == "launchApp" {
            body = ["method":"ms.channel.emit","params":["event":"ed.apps.launch","to":"host",
                    "data":["action_type":"DEEP_LINK","appId":cmd.arguments[0]] as [String:String]] as [String:Any]]
        } else {
            body = ["method":"ms.remote.control","params":["Cmd":"Click","DataOfCmd":"KEY_"+(keys[key] ?? key),
                    "Option":"false","TypeOfRemote":"SendRemoteKey"]]
        }
        return String(decoding:try JSONSerialization.data(withJSONObject:body),as:UTF8.self)
    }
    func send(_ key:String) async throws {
        guard let socket else { throw Failure("TV disconnected") }
        try await socket.send(.string(Self.packet(key)))
        try await Task.sleep(for:.milliseconds(160))
    }
}
