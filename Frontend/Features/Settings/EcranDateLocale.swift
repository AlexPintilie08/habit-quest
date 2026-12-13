import MotorObiceiuri
import SwiftUI
import UniformTypeIdentifiers

struct EcranDateLocale: View {
    let gestionar: GestionarObiceiuri

    @Environment(\.culoriHabitQuest) private var culori
    @AppStorage("vibratiiActive") private var vibratiiActive = true
    @State private var prezintaImportul = false
    @State private var prezintaExportul = false
    @State private var sursaImportului: URL?
    @State private var document: CopieObiceiuri?
    @State private var confirmare: ConfirmareDate?
    @State private var rezultat: String?
    @State private var eroare: String?

    var body: some View {
        Group {
            if gestionar.poateModificaDatele {
                formular
            } else {
                StareDateObiceiuri(
                    mesaj: gestionar.mesajEroare,
                    reincearca: { gestionar.reincearcaIncarcarea() }
                )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(culori.fundalPrincipal)
            }
        }
        .navigationTitle("Date locale")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $prezintaImportul, allowedContentTypes: [.json]) { rezultat in
            switch rezultat {
            case .success(let url):
                self.rezultat = nil
                sursaImportului = url
            case .failure:
                raporteazaEroarea("Fișierul nu a putut fi deschis.")
            }
        }
        .fileExporter(
            isPresented: $prezintaExportul,
            document: document,
            contentType: .json,
            defaultFilename: "HabitQuest-obiceiuri"
        ) { rezultat in
            switch rezultat {
            case .success:
                afiseazaRezultatul("Copia a fost exportată.")
            case .failure:
                raporteazaEroarea("Copia nu a putut fi exportată.")
            }
            document = nil
        }
        .task(id: sursaImportului) {
            if let sursaImportului {
                await pregatesteImportul(din: sursaImportului)
            }
        }
        .alert(confirmare?.titlu ?? "Confirmă", isPresented: Binding(
            get: { confirmare != nil },
            set: { if !$0 { confirmare = nil } }
        ), presenting: confirmare) { operatie in
            Button(operatie.actiune, role: .destructive) {
                aplica(operatie)
            }
            Button("Anulează", role: .cancel) {}
        } message: { operatie in
            Text(operatie.mesaj)
        }
    }

    private var formular: some View {
        Form {
            Section {
                Button("Exportă copia JSON", systemImage: "square.and.arrow.up", action: pregatesteExportul)
                    .disabled(sursaImportului != nil)
                Button("Importă copia JSON", systemImage: "square.and.arrow.down") {
                    prezintaImportul = true
                }
                .disabled(sursaImportului != nil)

                if sursaImportului != nil {
                    ProgressView("Se citește copia…")
                }
            } header: {
                Text("Copii de siguranță")
            } footer: {
                Text("Copia include obiceiurile active și arhivate, împreună cu completările. Importul înlocuiește aceste date după confirmare.")
            }
            .listRowBackground(culori.suprafataSecundara)

            Section {
                Button(role: .destructive) {
                    confirmare = .resetare
                } label: {
                    Label("Resetează progresul", systemImage: "trash")
                }
                .disabled(gestionar.stare.completari.isEmpty || sursaImportului != nil)
            } header: {
                Text("Progres")
            } footer: {
                Text(gestionar.stare.completari.isEmpty
                     ? "Nu ai completări de resetat."
                     : "Resetarea șterge istoricul completărilor și păstrează obiceiurile, personajul și preferințele.")
            }
            .listRowBackground(culori.suprafataSecundara)

            if let mesaj = eroare ?? rezultat {
                Section {
                    Label(mesaj, systemImage: eroare == nil ? "checkmark.circle" : "exclamationmark.triangle")
                        .foregroundStyle(eroare == nil ? culori.progres : culori.eroare)
                }
                .listRowBackground(culori.suprafataSecundara)
            }
        }
        .fundalListaHabitQuest()
    }

    private func pregatesteExportul() {
        eroare = nil
        rezultat = nil
        do {
            let date = try gestionar.exportaCopia()
            guard date.count <= CopieObiceiuri.limitaOcteti else {
                raporteazaEroarea("Copia depășește limita de 16 MB pentru transfer.")
                return
            }
            document = CopieObiceiuri(date: date)
            prezintaExportul = true
        } catch {
            raporteazaEroarea("Copia nu a putut fi pregătită.")
        }
    }

    private func pregatesteImportul(din url: URL) async {
        eroare = nil
        do {
            let copie = try await Task.detached(priority: .userInitiated) {
                try CopieObiceiuri.citeste(din: url)
            }.value
            try Task.checkCancellation()
            sursaImportului = nil
            confirmare = .importa(copie)
        } catch {
            guard !Task.isCancelled else { return }
            sursaImportului = nil
            if error is EroareFisierCopie {
                raporteazaEroarea("Alege o copie JSON de cel mult 16 MB.")
            } else if error is EroareCopieObiceiuri {
                raporteazaEroarea("Fișierul nu conține o copie validă a obiceiurilor Habit Quest.")
            } else {
                raporteazaEroarea("Fișierul nu a putut fi citit.")
            }
        }
    }

    private func aplica(_ operatie: ConfirmareDate) {
        do {
            switch operatie {
            case .importa(let copie):
                try gestionar.importaCopia(copie)
                afiseazaRezultatul("Obiceiurile și completările au fost importate.")
            case .resetare:
                try gestionar.reseteazaProgresul()
                afiseazaRezultatul("Istoricul completărilor a fost șters.")
            }
        } catch {
            raporteazaEroarea("Datele nu au putut fi salvate. Încearcă din nou.")
        }
    }

    private func afiseazaRezultatul(_ mesaj: String) {
        rezultat = mesaj
        eroare = nil
        FeedbackHabitQuest.reda(.succes, activ: vibratiiActive)
    }

    private func raporteazaEroarea(_ mesaj: String) {
        eroare = mesaj
        rezultat = nil
        FeedbackHabitQuest.reda(.eroare, activ: vibratiiActive)
    }
}

private enum ConfirmareDate {
    case importa(StareObiceiuri)
    case resetare

    var titlu: String {
        switch self {
        case .importa: "Înlocuiești datele locale?"
        case .resetare: "Resetezi progresul?"
        }
    }

    var actiune: String {
        switch self {
        case .importa: "Înlocuiește datele"
        case .resetare: "Șterge completările"
        }
    }

    var mesaj: String {
        switch self {
        case .importa(let copie):
            "Obiceiurile active, cele arhivate și completările de pe acest dispozitiv vor fi înlocuite. Obiceiuri în copie: \(copie.obiceiuri.count). Completări în copie: \(copie.completari.count)."
        case .resetare:
            "Toate completările vor fi șterse. Obiceiurile, personajul și preferințele vor fi păstrate."
        }
    }
}

private enum EroareFisierCopie: Error {
    case preaMare
}

private struct CopieObiceiuri: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    static let limitaOcteti = 16_000_000
    let date: Data

    init(date: Data) {
        self.date = date
    }

    init(configuration: ReadConfiguration) throws {
        guard let date = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        guard date.count <= Self.limitaOcteti else { throw EroareFisierCopie.preaMare }
        self.date = date
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: date)
    }

    static func citeste(din url: URL) throws -> StareObiceiuri {
        let accesExtern = url.startAccessingSecurityScopedResource()
        defer { if accesExtern { url.stopAccessingSecurityScopedResource() } }

        var rezultat: Result<StareObiceiuri, Error>?
        var eroareCoordonare: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &eroareCoordonare) { fisier in
            rezultat = Result { try citesteContinutul(din: fisier) }
        }
        if let eroareCoordonare { throw eroareCoordonare }
        guard let rezultat else { throw CocoaError(.fileReadUnknown) }
        return try rezultat.get()
    }

    private static func citesteContinutul(din url: URL) throws -> StareObiceiuri {
        guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw CocoaError(.fileReadCorruptFile)
        }

        let fisier = try FileHandle(forReadingFrom: url)
        defer { try? fisier.close() }

        var date = Data()
        while let bloc = try fisier.read(upToCount: min(64 * 1024, limitaOcteti + 1 - date.count)),
              !bloc.isEmpty {
            date.append(bloc)
            guard date.count <= limitaOcteti else { throw EroareFisierCopie.preaMare }
        }
        return try StocareObiceiuriJSON.pregatesteImportul(date)
    }
}
