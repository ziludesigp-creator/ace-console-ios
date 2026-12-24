import SwiftUI
import Foundation

// MARK: - 目标

struct Target: Codable, Identifiable, Hashable {
    var host: String
    var port: Int
    var name: String

    var id: String { "\(host):\(port)" }
    var baseURL: URL? { URL(string: "http://\(host):\(port)") }
    var consoleURL: URL? { URL(string: "http://\(host):\(port)/m/") }
}
