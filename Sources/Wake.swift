import SwiftUI
import Darwin

struct WakeTarget: Codable, Identifiable, Sendable {
    let model:String
    let host:String
    let mac:String
    var id:String { mac }
    var label:String { model + " · " + (host.isEmpty ? mac : host) }

    static func normalize(_ input:String) -> String? {
        let raw = input.trimmingCharacters(in:.whitespacesAndNewlines).uppercased()
        let compact = raw.replacingOccurrences(of:"-",with:":")
        let bytes = compact.split(separator:":",omittingEmptySubsequences:false)
        guard bytes.count == 6, bytes.allSatisfy({ $0.count == 2 && $0.allSatisfy(\.isHexDigit) }),
              let first = UInt8(bytes[0],radix:16), first & 1 == 0, compact != "00:00:00:00:00:00" else { return nil }
        return compact
    }

    func packet() throws -> [UInt8] {
        guard let value = Self.normalize(mac) else { throw Failure("Enter a valid TV MAC address.") }
        let bytes = value.split(separator:":").compactMap { UInt8($0,radix:16) }
        return Array(repeating:255,count:6) + Array(repeating:bytes,count:16).flatMap{$0}
    }

    static func transmit(_ fd:Int32,_ bytes:[UInt8],_ host:String,_ port:UInt16) -> Bool {
        var dst = sockaddr_in()
        dst.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        dst.sin_family = sa_family_t(AF_INET)
        dst.sin_port = port.bigEndian
        guard inet_pton(AF_INET,host,&dst.sin_addr) == 1 else { return false }
        return withUnsafePointer(to:&dst) { ptr in
            ptr.withMemoryRebound(to:sockaddr.self,capacity:1) { addr in
                bytes.withUnsafeBytes { sendto(fd,$0.baseAddress,$0.count,0,addr,socklen_t(MemoryLayout<sockaddr_in>.size)) == bytes.count }
            }
        }
    }

    static func interfaces() -> [(ip:UInt32,mask:UInt32)] {
        var head:UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let head else { return [] }
        defer { freeifaddrs(head) }
        var results = [(UInt32,UInt32)]()
        for ptr in sequence(first:head,next:{$0.pointee.ifa_next}) {
            let item = ptr.pointee
            guard item.ifa_flags & UInt32(IFF_UP | IFF_BROADCAST) == UInt32(IFF_UP | IFF_BROADCAST),
                  let addr = item.ifa_addr, let mask = item.ifa_netmask,
                  addr.pointee.sa_family == AF_INET else { continue }
            let ip = UnsafeRawPointer(addr).load(as:sockaddr_in.self).sin_addr.s_addr
            let netmask = UnsafeRawPointer(mask).load(as:sockaddr_in.self).sin_addr.s_addr
            guard Pairing.valid(string(ip)), netmask != 0, ~netmask != 0 else { continue }
            results.append((ip,netmask))
        }
        return results
    }
    static func string(_ ip:UInt32) -> String {
        withUnsafeBytes(of:ip){ $0.map(String.init).joined(separator:".") }
    }
    static func nearby(_ host:String) -> Bool {
        guard Pairing.valid(host) else { return false }
        let ip = inet_addr(host)
        return interfaces().contains { ip & $0.mask == $0.ip & $0.mask }
    }
    func send() async throws {
        let data = try packet()
        let fd = socket(AF_INET,SOCK_DGRAM,IPPROTO_UDP)
        guard fd >= 0 else { throw Failure("Couldn’t open a network socket.") }
        defer { Darwin.close(fd) }
        var yes:Int32 = 1
        guard setsockopt(fd,SOL_SOCKET,SO_BROADCAST,&yes,socklen_t(MemoryLayout.size(ofValue:yes))) == 0 else { throw Failure("Broadcast unavailable.") }
        let nets = Self.interfaces().filter { host.isEmpty || (Pairing.valid(host) && inet_addr(host) & $0.mask == $0.ip & $0.mask) }
        guard !nets.isEmpty else { throw Failure("Join the TV’s network or update its address.") }
        var destinations = Set(nets.map { Self.string($0.ip | ~$0.mask) })
        if !host.isEmpty { destinations.insert(host) }
        var sent = false
        for round in 0..<3 {
            if round > 0 { try await Task.sleep(for:.milliseconds(350)) }
            for dest in destinations {
                for port:UInt16 in [9,7] where Self.transmit(fd,data,dest,port) { sent = true }
            }
        }
        guard sent else { throw Failure("Send failed. Check Local Network access in System Settings.") }
    }
    // Search only advertised Samsung services. Ignore URLs in discovery replies.
    static func discover() -> Set<String> {
        let fd = socket(AF_INET,SOCK_DGRAM,IPPROTO_UDP)
        guard fd >= 0 else { return [] }
        defer { Darwin.close(fd) }
        let request = "M-SEARCH * HTTP/1.1\r\nHOST: 239.255.255.250:1900\r\nMAN: \"ssdp:discover\"\r\nMX: 1\r\nST: ssdp:all\r\n\r\n"
        guard transmit(fd,Array(request.utf8),"239.255.255.250",1900) else { return [] }
        var found = Set<String>()
        let end = ContinuousClock.now.advanced(by:.seconds(2))
        var poller = pollfd(fd:fd,events:Int16(POLLIN),revents:0)
        var buf = [UInt8](repeating:0,count:4096)
        while ContinuousClock.now < end && found.count < 12 {
            guard poll(&poller,1,150) > 0 else { continue }
            var source = sockaddr_in()
            var size = socklen_t(MemoryLayout<sockaddr_in>.size)
            let count = withUnsafeMutablePointer(to:&source) { ptr in
                ptr.withMemoryRebound(to:sockaddr.self,capacity:1) { recvfrom(fd,&buf,4096,0,$0,&size) }
            }
            guard count > 0, String(decoding:buf.prefix(count),as:UTF8.self).lowercased().contains("samsung") else { continue }
            let host = string(source.sin_addr.s_addr)
            if nearby(host) { found.insert(host) }
        }
        return found
    }

    @MainActor static func read(_ ip:String) async throws -> (WakeTarget,String) {
        guard nearby(ip) else { throw Failure("Enter an IP address on this network.") }
        let client = LocalRemote(host:ip)
        defer { client.close() }
        let tv = try await client.info()
        guard let mac = normalize(tv.wifiMac ?? ""), tv.networkType?.lowercased() != "wired" else {
            throw Failure("Enter the MAC address of the TV’s active adapter.")
        }
        return (WakeTarget(model:tv.modelName,host:ip,mac:mac),tv.PowerState?.lowercased() ?? "unknown")
    }
    @MainActor func confirmed() async throws -> Bool {
        guard !host.isEmpty else { return false }
        let end = ContinuousClock.now.advanced(by:.seconds(20))
        while ContinuousClock.now < end {
            try await Task.sleep(for:.seconds(2))
            if let (device,state) = try? await Self.read(host), device.mac == mac, state == "on" { return true }
        }
        return false
    }
}
