import Foundation

struct ProfilLocalHabitQuest: Identifiable {
    let identificator: String
    let esteDemo: Bool
    let defaults: UserDefaults
    let fisierObiceiuri: URL

    var id: String { identificator }

    static let demo = ProfilLocalHabitQuest(identificator: "demo", esteDemo: true)

    static func cont(_ utilizatorID: UUID) -> ProfilLocalHabitQuest {
        ProfilLocalHabitQuest(identificator: utilizatorID.uuidString.lowercased(), esteDemo: false)
    }

    private init(identificator: String, esteDemo: Bool) {
        self.identificator = identificator
        self.esteDemo = esteDemo
        defaults = esteDemo
            ? .standard
            : UserDefaults(suiteName: "com.alexpintilie.habitquest.profile.\(identificator)")!

        let directorAplicatie = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? URL(fileURLWithPath: NSHomeDirectory())
                .appendingPathComponent("Library/Application Support", isDirectory: true)
        let directorHabitQuest = directorAplicatie
            .appendingPathComponent("HabitQuest", isDirectory: true)

        if esteDemo {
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
