import Foundation

struct ProfilLocalHabitQuest: Identifiable {
    let identificator: String
    let esteDemo: Bool
    let defaults: UserDefaults
    let fisierObiceiuri: URL

    var id: String { identificator }

    static let demo = ProfilLocalHabitQuest(identificator: "demo", esteDemo: true)

    static func auditDemo(id: String) -> ProfilLocalHabitQuest {
        let caracterePermise = id.filter { $0.isASCII && ($0.isLetter || $0.isNumber || "-_".contains($0)) }
        let identificatorSigur = String(caracterePermise.prefix(48)).nilDacaGol ?? "sprint02"
        let profil = ProfilLocalHabitQuest(
            identificator: "audit-\(identificatorSigur)",
            esteDemo: true,
            directorAudit: identificatorSigur
        )
        return profil
    }

    static func cont(_ utilizatorID: UUID) -> ProfilLocalHabitQuest {
        ProfilLocalHabitQuest(identificator: utilizatorID.uuidString.lowercased(), esteDemo: false)
    }

    private init(identificator: String, esteDemo: Bool, directorAudit: String? = nil) {
        self.identificator = identificator
        self.esteDemo = esteDemo
        defaults = if let directorAudit {
            UserDefaults(suiteName: "com.alexpintilie.habitquest.visual-audit.\(directorAudit)")!
        } else if esteDemo {
            .standard
        } else {
            UserDefaults(suiteName: "com.alexpintilie.habitquest.profile.\(identificator)")!
        }

        let directorAplicatie = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? URL(fileURLWithPath: NSHomeDirectory())
                .appendingPathComponent("Library/Application Support", isDirectory: true)
        let directorHabitQuest = directorAplicatie
            .appendingPathComponent("HabitQuest", isDirectory: true)

        if let directorAudit {
            fisierObiceiuri = directorHabitQuest
                .appendingPathComponent("Profiles", isDirectory: true)
                .appendingPathComponent("VisualAudit", isDirectory: true)
                .appendingPathComponent(directorAudit, isDirectory: true)
                .appendingPathComponent("obiceiuri.json")
        } else if esteDemo {
            // Păstrează fișierul local existent în profilul Demo.
            fisierObiceiuri = directorHabitQuest.appendingPathComponent("obiceiuri.json")
        } else {
            fisierObiceiuri = directorHabitQuest
            .appendingPathComponent("Profiles", isDirectory: true)
            .appendingPathComponent(identificator, isDirectory: true)
            .appendingPathComponent("obiceiuri.json")
        }
    }
}

private extension String {
    var nilDacaGol: String? { isEmpty ? nil : self }
}
