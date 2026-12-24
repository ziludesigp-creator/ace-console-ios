import SwiftUI
import Foundation

final class AppModel: ObservableObject {
    @Published var host: String = ""
    @Published var portText: String = "8766"
    @Published var active: Target? = nil
    @Published var recents: [Target] = []

    @Published var scanning: Bool = false
    @Published var scanProgress: Double = 0
    @Published var found: [Target] = []
    @Published var message: String? = nil

    private var session: URLSession?

    init() {
        loadRecents()
        if let first = recents.first {
            host = first.host
            portText = String(first.port)
        }
    }

    var port: Int { Int(portText.trimmingCharacters(in: .whitespaces)) ?? 8766 }

    func connectTyped() {
        var clean = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            message = "先填后端的 IP，或者用扫描找一下"
            return
        }
        if clean.hasPrefix("http://") { clean = String(clean.dropFirst(7)) }
        if clean.hasPrefix("https://") { clean = String(clean.dropFirst(8)) }
        if clean.contains("/") { clean = String(clean.split(separator: "/")[0]) }
        var p = port
        if clean.contains(":") {
            let parts = clean.split(separator: ":")
            clean = String(parts[0])
            if parts.count > 1, let v = Int(parts[1]) { p = v }
        }
        open(Target(host: clean, port: p, name: clean))
    }

    func open(_ t: Target) {
        remember(t)
        active = t
    }

    func close() {
        active = nil
    }

    func forget(_ t: Target) {
        recents.removeAll { $0.id == t.id }
        persist()
    }

    func remember(_ t: Target) {
        recents.removeAll { $0.id == t.id }
        recents.insert(t, at: 0)
        if recents.count > 8 { recents = Array(recents.prefix(8)) }
        persist()
    }

    private func loadRecents() {
        guard let data = UserDefaults.standard.data(forKey: "ace.recents") else { return }
        if let list = try? JSONDecoder().decode([Target].self, from: data) {
            recents = list
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(recents) {
            UserDefaults.standard.set(data, forKey: "ace.recents")
        }
    }

    func startScan() {
        guard !scanning else { return }
        guard let prefix = LanScanner.localPrefix() else {
            message = "拿不到本机 IP，先确认手机连着 Wi-Fi"
            return
        }
        scanning = true
        scanProgress = 0
        found = []
        message = "正在扫 \(prefix).0/24 …"

        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 1.5
        cfg.timeoutIntervalForResource = 2.0
        cfg.waitsForConnectivity = false
        let s = URLSession(configuration: cfg)
        session = s

        let p = port
        let group = DispatchGroup()
        let lock = NSLock()
        var done = 0
        let total = 254

        for i in 1...total {
            let ip = "\(prefix).\(i)"
            guard let url = URL(string: "http://\(ip):\(p)/api/info") else { continue }
            group.enter()
            s.dataTask(with: url) { data, resp, _ in
                var ok = false
                if let http = resp as? HTTPURLResponse, http.statusCode == 200,
                   let d = data, d.count > 8 {
                    ok = true
                }
                lock.lock()
                done += 1
                let ratio = Double(done) / Double(total)
                lock.unlock()
                DispatchQueue.main.async {
                    self.scanProgress = ratio
                    if ok, !self.found.contains(where: { $0.host == ip }) {
                        self.found.append(Target(host: ip, port: p, name: ip))
                        self.message = "找到 \(self.found.count) 个后端"
                    }
                }
            }.resume()
        }

        group.notify(queue: .main) {
            self.scanning = false
            self.scanProgress = 1
            self.session = nil
            if self.found.isEmpty {
                self.message = "这个网段没找到服务：确认后端是用 --host 0.0.0.0 启动的，并且和手机同一个 Wi-Fi"
            } else {
                self.message = "找到 \(self.found.count) 个后端，点一下就能连"
            }
        }
    }

    func cancelScan() {
        session?.invalidateAndCancel()
        session = nil
        scanning = false
        message = "已停止扫描"
    }
}

enum LanScanner {
    static func localPrefix() -> String? {
        var addrs: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addrs) == 0, let first = addrs else { return nil }
        defer { freeifaddrs(addrs) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let p = ptr {
            defer { ptr = p.pointee.ifa_next }
            guard let sa = p.pointee.ifa_addr else { continue }
            guard sa.pointee.sa_family == UInt8(AF_INET) else { continue }
            let name = String(cString: p.pointee.ifa_name)
            guard name == "en0" || name == "en1" else { continue }

            var buf = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let rc = getnameinfo(sa, socklen_t(sa.pointee.sa_len),
                                 &buf, socklen_t(buf.count),
                                 nil, 0, NI_NUMERICHOST)
            guard rc == 0 else { continue }
            let ip = String(cString: buf)
            let parts = ip.split(separator: ".")
            if parts.count == 4 {
                return "\(parts[0]).\(parts[1]).\(parts[2])"
            }
        }
        return nil
    }
}
