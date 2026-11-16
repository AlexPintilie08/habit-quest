import Foundation

public protocol DepozitObiceiuri {
    func incarca() throws -> StareObiceiuri
    func salveaza(_ stare: StareObiceiuri) throws
}

public struct StocareObiceiuriJSON: DepozitObiceiuri {
    private let fisier: URL

    public init(fisier: URL? = nil) {
        let directorAplicatie = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("HabitQuest", isDirectory: true)

        self.fisier = fisier
            ?? directorAplicatie?.appendingPathComponent("obiceiuri.json")
            ?? URL(fileURLWithPath: NSHomeDirectory())
                .appendingPathComponent("Library/Application Support/HabitQuest/obiceiuri.json")
    }

    public func incarca() throws -> StareObiceiuri {
        guard FileManager.default.fileExists(atPath: fisier.path) else {
            return StareObiceiuri()
        }

        let date = try Data(contentsOf: fisier)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(StareObiceiuri.self, from: date)
    }

    public func salveaza(_ stare: StareObiceiuri) throws {
        try FileManager.default.createDirectory(
            at: fisier.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let date = try encoder.encode(stare)
        try date.write(to: fisier, options: .atomic)
    }
}
