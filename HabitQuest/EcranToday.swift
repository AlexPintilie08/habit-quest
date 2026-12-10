import MotorObiceiuri
import SwiftUI

struct EcranToday: View {
    let gestionar: GestionarObiceiuri
    let progresie: MotorProgresie

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("vibratiiActive") private var vibratiiActive = true
    @AppStorage("animatiiActive") private var animatiiActive = true
    @AppStorage("numeErou") private var numeErou = "Aventurier"
    @AppStorage(InitializatorProfilDemo.cheiePreferinta) private var profilDemoObiceiuriInitializate = false
    @State private var prezintaFormular = false
    @State private var eroareAfisata: String?
    @State private var nivelNouAtins: Int?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let obiceiuriActive = gestionar.obiceiuriActive
            let ziAstazi = ZiCalendaristica(data: context.date, calendar: .autoupdatingCurrent)
            let iduriCompletateAstazi = Set(
                gestionar.stare.completari.lazy
                    .filter { $0.zi == ziAstazi }
                    .map(\.obiceiID)
            )
            let obiceiuriCompletate = obiceiuriActive.filter {
                iduriCompletateAstazi.contains($0.id)
            }
            let iduriObiceiuriCompletate = Set(obiceiuriCompletate.map(\.id))
            let obiceiuriDeFacut = obiceiuriActive.filter {
                !iduriObiceiuriCompletate.contains($0.id)
            }

            VStack(alignment: .leading, spacing: 0) {
                Text(dataAfisata(context.date))
                    .font(TipografieHabitQuest.secundar)
                    .foregroundStyle(culori.textSecundar)
                    .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                    .padding(.top, SpatiiHabitQuest.compact)
                    .padding(.bottom, SpatiiHabitQuest.normal)

                CardAventurierProgresie(nume: numeErou, raport: progresie.raport)
                    .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                    .padding(.bottom, SpatiiHabitQuest.normal)

                CalendarSaptamanal(
                    zile: zileSaptamanale(pentru: context.date),
                    ziCurenta: context.date
                )
                .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                .padding(.bottom, SpatiiHabitQuest.normal)

                if let misiuneAzi = progresie.misiuni.first(where: { $0.id.hasPrefix("zilnica-3-") }) {
                    RandMisiuneProgresie(misiune: misiuneAzi) {
                        let nivelAnterior = progresie.raport.nivel
                        if progresie.revendicaMisiune(misiuneAzi.id) {
                            FeedbackHabitQuest.reda(.succes, activ: vibratiiActive)
                            actualizeazaNivel(deLa: nivelAnterior)
                        } else {
                            eroareAfisata = progresie.mesajEroare ?? "Recompensa nu a putut fi revendicată."
                        }
                    }
                    .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                    .padding(.bottom, SpatiiHabitQuest.normal)
                }

                CardProgresZilnic(
                    obiceiuriCompletate: obiceiuriCompletate.count,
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
                            Section("De făcut (\(obiceiuriDeFacut.count))") {
                                if obiceiuriDeFacut.isEmpty {
                                    Text("Toate obiceiurile de azi sunt completate.")
                                        .font(TipografieHabitQuest.secundar)
                                        .foregroundStyle(culori.textSecundar)
                                } else {
                                    ForEach(obiceiuriDeFacut) { obicei in
                                        randObicei(obicei, esteCompletat: false)
                                    }
                                }
                            }

                            Section("Completate (\(obiceiuriCompletate.count))") {
                                if obiceiuriCompletate.isEmpty {
                                    Text("Niciun obicei completat încă.")
                                        .font(TipografieHabitQuest.secundar)
                                        .foregroundStyle(culori.textSecundar)
                                } else {
                                    ForEach(obiceiuriCompletate) { obicei in
                                        randObicei(obicei, esteCompletat: true)
                                    }
                                }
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
            .onChange(of: ziAstazi) { _, _ in
                progresie.reconciliaza(cu: gestionar.stare, la: context.date)
            }
        }
        .overlay(alignment: .top) {
            if let nivelNouAtins {
                BannerNivelNou(nivel: nivelNouAtins) {
                    animeaza { self.nivelNouAtins = nil }
                }
                .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                .padding(.top, SpatiiHabitQuest.mic)
                .transition(
                    reduceMiscarea
                        ? .identity
                        : .move(edge: .top).combined(with: .opacity)
                )
            }
        }
        .navigationTitle("Azi")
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
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if gestionar.poateModificaDatele && !gestionar.obiceiuriActive.isEmpty {
                HStack {
                    Spacer()
                    Button {
                        prezintaFormular = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.title2.weight(.semibold))
                            .frame(width: 56, height: 56)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(culori.actiune)
                    .clipShape(Circle())
                    .accessibilityLabel("Adaugă obicei")
                    .accessibilityIdentifier("adauga-obicei")
                }
                .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                .padding(.vertical, SpatiiHabitQuest.compact)
            }
        }
        .sheet(isPresented: $prezintaFormular) {
            NavigationStack {
                EcranAdaugaObicei(gestionar: gestionar)
            }
        }
        .alertaOperatie("Nu s-a putut salva", mesaj: $eroareAfisata)
        .onAppear(perform: initializeazaProfilulDemo)
    }

    private func randObicei(_ obicei: Obicei, esteCompletat: Bool) -> some View {
        return RandObiceiAzi(
            obicei: obicei,
            gestionar: gestionar,
            esteCompletat: esteCompletat,
            actiuneCompletare: { gestioneazaCompletarea(obicei, esteCompletat: esteCompletat) }
        )
    }

    private func gestioneazaCompletarea(_ obicei: Obicei, esteCompletat: Bool) {
        let nivelAnterior = progresie.raport.nivel
        let salvat = gestionar.seteazaCompletarea(
            pentru: obicei.id,
            esteCompletat: !esteCompletat
        )
        if salvat {
            progresie.reconciliaza(cu: gestionar.stare)
            actualizeazaNivel(deLa: nivelAnterior)
            FeedbackHabitQuest.reda(esteCompletat ? .selectie : .succes, activ: vibratiiActive)
        } else {
            FeedbackHabitQuest.reda(.eroare, activ: vibratiiActive)
            eroareAfisata = gestionar.mesajEroare ?? "Completarea nu a putut fi salvată."
            gestionar.curataMesajulDeEroare()
        }
    }

    private func animeaza(_ actiune: () -> Void) {
        withAnimation(animatiiActive && !reduceMiscarea ? .easeInOut(duration: 0.2) : nil, actiune)
    }

    private func actualizeazaNivel(deLa nivelAnterior: Int) {
        guard progresie.raport.nivel > nivelAnterior else { return }
        animeaza { nivelNouAtins = progresie.raport.nivel }
    }

    private func initializeazaProfilulDemo() {
        guard !profilDemoObiceiuriInitializate, gestionar.poateModificaDatele else { return }

        guard gestionar.stare.obiceiuri.isEmpty, gestionar.stare.completari.isEmpty else {
            profilDemoObiceiuriInitializate = true
            return
        }

        do {
            try gestionar.importaCopia(InitializatorProfilDemo.stareInitiala())
            profilDemoObiceiuriInitializate = true
        } catch {
            eroareAfisata = gestionar.mesajEroare ?? "Datele demonstrative nu au putut fi inițializate."
        }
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
        var completariPeZi: [ZiCalendaristica: Int] = [:]
        for completare in stare.completari where iduriObiceiuri.contains(completare.obiceiID) {
            completariPeZi[completare.zi, default: 0] += 1
        }

        return (0..<7).compactMap { index in
            guard let data = calendar.date(byAdding: .day, value: index, to: interval.start) else {
                return nil
            }

            let zi = ZiCalendaristica(data: data, calendar: calendar)
            return ZiProgresSaptamanal(data: data, numarCompletari: completariPeZi[zi, default: 0])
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
