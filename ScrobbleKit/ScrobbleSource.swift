import Foundation

struct ScrobbleSource: Codable, Hashable, Identifiable {
    let bundleIdentifier: String
    let name: String

    var id: String { bundleIdentifier }

    static func load(from data: Data) -> [ScrobbleSource] {
        (try? JSONDecoder().decode([ScrobbleSource].self, from: data)) ?? []
    }

    static func save(_ sources: [ScrobbleSource]) -> Data {
        (try? JSONEncoder().encode(sources)) ?? Data()
    }
}
