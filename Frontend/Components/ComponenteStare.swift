import MotorObiceiuri
import SwiftUI

struct StareContinut<Actiuni: View>: View {
    @Environment(\.culoriHabitQuest) private var culori

    let titlu: LocalizedStringKey
    let pictograma: String
    let mesaj: String?
    let esteEroare: Bool
    let actiuni: Actiuni

    init(
        _ titlu: LocalizedStringKey,
        pictograma: String,
        mesaj: String? = nil,
        esteEroare: Bool = false,
        @ViewBuilder actiuni: () -> Actiuni = { EmptyView() }
    ) {
        self.titlu = titlu
        self.pictograma = pictograma
        self.mesaj = mesaj
        self.esteEroare = esteEroare
        self.actiuni = actiuni()
    }

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(titlu)
                    .foregroundStyle(culori.textPrincipal)
            } icon: {
                Image(systemName: pictograma)
                    .foregroundStyle(esteEroare ? culori.eroare : culori.textSecundar)
            }
        } description: {
            if let mesaj {
                Text(mesaj)
                    .foregroundStyle(culori.textSecundar)
            }
        } actions: {
            actiuni
        }
        .tint(culori.actiune)
    }
}

struct StareDateObiceiuri: View {
    let mesaj: String?
    let reincearca: () -> Bool

    @AppStorage("vibratiiActive") private var vibratiiActive = true

    var body: some View {
        StareContinut(
            "Obiceiurile nu sunt disponibile",
            pictograma: "exclamationmark.triangle",
            mesaj: mesaj ?? "Datele nu au putut fi citite.",
            esteEroare: true
        ) {
            Button("Reîncearcă") {
                let incarcat = reincearca()
                FeedbackHabitQuest.reda(incarcat ? .succes : .eroare, activ: vibratiiActive)
            }
            .buttonStyle(.bordered)
        }
    }
}

extension View {
    func alertaOperatie(_ titlu: LocalizedStringKey, mesaj: Binding<String?>) -> some View {
        alert(titlu, isPresented: Binding(
            get: { mesaj.wrappedValue != nil },
            set: { if !$0 { mesaj.wrappedValue = nil } }
        )) {
            Button("OK") { mesaj.wrappedValue = nil }
        } message: {
            Text(mesaj.wrappedValue ?? "Încearcă din nou.")
        }
    }
}

func descriereObiectiv(_ obicei: Obicei) -> String {
    let obiectiv = "\(obicei.obiectiv) \(obicei.unitate.denumire(pentru: obicei.obiectiv))"
    let masura = obicei.tip == .pozitiv ? obiectiv : "Limită de \(obiectiv)"
    switch obicei.frecventa {
    case .zilnica:
        return "\(masura) pe zi"
    case let .saptamanala(sesiuniTinta):
        return "\(masura) · \(sesiuniTinta) sesiuni pe săptămână"
    }
}
