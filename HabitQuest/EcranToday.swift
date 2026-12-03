import MotorObiceiuri
import SwiftUI

struct EcranToday: View {
    let gestionar: GestionarObiceiuri

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("animatiiActive") private var animatiiActive = true
    @AppStorage("vibratiiActive") private var vibratiiActive = true
    @State private var prezintaFormular = false
    @State private var eroareAfisata: String?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let obiceiuriActive = gestionar.obiceiuriActive
            let numarCompletateAstazi = obiceiuriActive.filter {
                gestionar.esteCompletatAstazi($0.id)
            }.count

            VStack(alignment: .leading, spacing: 0) {
                Text(dataAfisata(context.date))
                    .font(TipografieHabitQuest.secundar)
                    .foregroundStyle(culori.textSecundar)
                    .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                    .padding(.top, SpatiiHabitQuest.compact)
                    .padding(.bottom, SpatiiHabitQuest.normal)

                CalendarSaptamanal(
                    zile: zileSaptamanale(pentru: context.date),
                    ziCurenta: context.date
                )
                .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                .padding(.bottom, SpatiiHabitQuest.normal)

                CardProgresZilnic(
                    obiceiuriCompletate: numarCompletateAstazi,
                    totalObiceiuri: obiceiuriActive.count,
                    dateDisponibile: gestionar.poateModificaDatele
                )
                .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                .padding(.bottom, SpatiiHabitQuest.normal)

                Group {
                    if !gestionar.poateModificaDatele {
                        StareDateObiceiuri(gestionar: gestionar)
                    } else if gestionar.obiceiuriActive.isEmpty {
                        StareContinut("Niciun obicei pentru azi", pictograma: "checklist") {
                            Button("Adaugă primul obicei", systemImage: "plus") {
                                prezintaFormular = true
                            }
                            .buttonStyle(.bordered)
                        }
                    } else {
                        List {
                            ForEach(obiceiuriActive) { obicei in
                                randObicei(obicei)
                            }
                        }
                        .listStyle(.insetGrouped)
                        .listRowSpacing(SpatiiHabitQuest.compact)
                        .fundalListaHabitQuest()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(culori.fundalPrincipal)
        }
        .navigationTitle("Astăzi")
        .tint(culori.actiune)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    EcranObiceiuriArhivate(gestionar: gestionar)
                } label: {
                    Image(systemName: "archivebox")
                }
                .accessibilityLabel("Obiceiuri arhivate")
                .accessibilityIdentifier("deschide-obiceiuri-arhivate")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    prezintaFormular = true
                } label: {
                    Label("Adaugă obicei", systemImage: "plus")
                }
                .disabled(!gestionar.poateModificaDatele)
            }
        }
        .sheet(isPresented: $prezintaFormular) {
            NavigationStack {
                EcranAdaugaObicei(gestionar: gestionar)
            }
        }
        .alertaOperatie("Nu s-a putut salva", mesaj: $eroareAfisata)
    }

    private func randObicei(_ obicei: Obicei) -> some View {
        let esteCompletat = gestionar.esteCompletatAstazi(obicei.id)

        return HStack(spacing: SpatiiHabitQuest.normal) {
            NavigationLink {
                EcranDetaliiObicei(gestionar: gestionar, obiceiID: obicei.id)
            } label: {
                VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                    Text(obicei.nume)
                        .font(TipografieHabitQuest.accent)
                        .foregroundStyle(culori.textPrincipal)

                    Text(descriereObiectiv(obicei))
                        .font(TipografieHabitQuest.secundar)
                        .foregroundStyle(culori.textSecundar)

                    if case let .saptamanala(sesiuniTinta) = obicei.frecventa {
                        Text("Progres săptămânal: \(gestionar.progresSaptamanal(pentru: obicei))/\(sesiuniTinta)")
                            .font(TipografieHabitQuest.detaliu)
                            .foregroundStyle(culori.textSecundar)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                let salvat = gestionar.seteazaCompletarea(
                    pentru: obicei.id,
                    esteCompletat: !esteCompletat
                )
                if salvat {
                    FeedbackHabitQuest.reda(esteCompletat ? .selectie : .succes, activ: vibratiiActive)
                } else {
                    FeedbackHabitQuest.reda(.eroare, activ: vibratiiActive)
                    eroareAfisata = gestionar.mesajEroare ?? "Completarea nu a putut fi salvată."
                    gestionar.curataMesajulDeEroare()
                }
            } label: {
                Image(systemName: esteCompletat ? "checkmark.circle.fill" : "circle")
                    .font(TipografieHabitQuest.subtitlu)
                    .foregroundStyle(esteCompletat ? culori.progres : culori.textSecundar)
                    .contentTransition(animatiiActive && !reduceMiscarea ? .symbolEffect(.replace) : .identity)
                    .animation(animatiiActive && !reduceMiscarea ? MiscareHabitQuest.scurta : nil, value: esteCompletat)
                    .frame(
                        minWidth: SpatiiHabitQuest.zonaInteractivaMinima,
                        minHeight: SpatiiHabitQuest.zonaInteractivaMinima
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                esteCompletat ? "Anulează completarea pentru \(obicei.nume)" : "Marchează \(obicei.nume) ca realizat"
            )
            .accessibilityValue(esteCompletat ? "Realizat astăzi" : "Nerealizat")
            .accessibilityIdentifier("completare-\(obicei.id.uuidString)")
        }
        .padding(.vertical, SpatiiHabitQuest.mic)
        .listRowBackground(culori.suprafataSecundara)
    }

    private func dataAfisata(_ data: Date) -> String {
        data.formatted(
            .dateTime
                .locale(Locale(identifier: "ro_RO"))
                .weekday(.wide)
                .day()
                .month(.wide)
        ).localizedCapitalized
    }

    private func zileSaptamanale(pentru dataCurenta: Date) -> [ZiProgresSaptamanal] {
        var calendar = Calendar.autoupdatingCurrent
        calendar.locale = Locale(identifier: "ro_RO")
        calendar.firstWeekday = 2

        guard let interval = calendar.dateInterval(of: .weekOfYear, for: dataCurenta) else {
            return []
        }

        let stare = gestionar.stare
        let iduriObiceiuri = Set(stare.obiceiuri.map(\.id))

        return (0..<7).compactMap { index in
            guard let data = calendar.date(byAdding: .day, value: index, to: interval.start) else {
                return nil
            }

            let zi = ZiCalendaristica(data: data, calendar: calendar)
            let numarCompletari = stare.completari.filter {
                $0.zi == zi && iduriObiceiuri.contains($0.obiceiID)
            }.count

            return ZiProgresSaptamanal(data: data, numarCompletari: numarCompletari)
        }
    }
}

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
    let gestionar: GestionarObiceiuri

    @AppStorage("vibratiiActive") private var vibratiiActive = true

    var body: some View {
        StareContinut(
            "Obiceiurile nu sunt disponibile",
            pictograma: "exclamationmark.triangle",
            mesaj: gestionar.mesajEroare ?? "Datele nu au putut fi citite.",
            esteEroare: true
        ) {
            Button("Reîncearcă") {
                let incarcat = gestionar.reincearcaIncarcarea()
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
    switch obicei.frecventa {
    case .zilnica:
        return "\(obiectiv) pe zi"
    case let .saptamanala(sesiuniTinta):
        return "\(obiectiv) · \(sesiuniTinta) sesiuni pe săptămână"
    }
}
