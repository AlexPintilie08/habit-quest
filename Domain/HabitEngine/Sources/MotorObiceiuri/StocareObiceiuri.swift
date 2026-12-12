import Foundation

public protocol DepozitObiceiuri {
    func incarca() throws -> StareObiceiuri
    func salveaza(_ stare: StareObiceiuri) throws
}

public enum EroareCopieObiceiuri: Error {
    case continutInvalid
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

        return try Self.decodifica(Data(contentsOf: fisier))
    }

    public func salveaza(_ stare: StareObiceiuri) throws {
        try FileManager.default.createDirectory(
            at: fisier.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        try Self.codifica(stare).write(to: fisier, options: .atomic)
    }

    public static func pregatesteImportul(_ date: Data) throws -> StareObiceiuri {
        guard let stare = try? decodifica(date) else {
            throw EroareCopieObiceiuri.continutInvalid
        }
        try valideazaCopia(stare)
        return stare
    }

    static func codifica(_ stare: StareObiceiuri) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(stare)
    }

    static func valideazaCopia(_ stare: StareObiceiuri) throws {
        let identificatori = Set(stare.obiceiuri.map(\.id))
        var completariUnice = Set<String>()
        var zileInstantaneuUnice = Set<String>()
        var pozitiiUnice = Set<UUID>()

        guard identificatori.count == stare.obiceiuri.count,
              stare.obiceiuri.allSatisfy({ obicei in
                  obicei.nume == Obicei.numeCuratat(obicei.nume) &&
                      Obicei.valideaza(
                          nume: obicei.nume,
                          obiectiv: obicei.obiectiv,
                          unitate: obicei.unitate,
                          frecventa: obicei.frecventa
                      ) == nil
              }),
              stare.completari.allSatisfy({ completare in
                  let zi = completare.zi
                  return completariUnice.insert(completare.id).inserted &&
                      (0...10_000).contains(zi.era) &&
                      (1...10_000).contains(zi.an) &&
                      (1...13).contains(zi.luna) &&
                      (1...31).contains(zi.zi)
              }),
              stare.instantaneeZilnice.allSatisfy({ instantaneu in
                  let zi = instantaneu.zi
                  var evenimenteUnice = Set<String>()
                  return zileInstantaneuUnice.insert(instantaneu.id).inserted &&
                      (0...10_000).contains(zi.era) &&
                      (1...10_000).contains(zi.an) &&
                      (1...13).contains(zi.luna) &&
                      (1...31).contains(zi.zi) &&
                      Set(instantaneu.intrari.map(\.obiceiID)).count == instantaneu.intrari.count &&
                      instantaneu.evenimenteRPG.allSatisfy { evenimenteUnice.insert($0.id).inserted }
              }),
              stare.pozitiiCladiri.allSatisfy({ pozitie in
                  identificatori.contains(pozitie.obiceiID) &&
                      pozitiiUnice.insert(pozitie.obiceiID).inserted &&
                      (0...1).contains(pozitie.x) && (0...1).contains(pozitie.y)
              })
        else {
            throw EroareCopieObiceiuri.continutInvalid
        }
    }

    private static func decodifica(_ date: Data) throws -> StareObiceiuri {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(StareObiceiuri.self, from: date)
    }
}
