import MotorObiceiuri
import SwiftUI

struct EcranToday: View {
    let gestionar: GestionarObiceiuri
    let progresie: MotorProgresie
    let esteDemo: Bool
    let defaults: UserDefaults

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("vibratiiActive") private var vibratiiActive = true
    @AppStorage("animatiiActive") private var animatiiActive = true
    @State private var prezintaFormular = false
    @State private var eroareAfisata: String?
    @State private var nivelNouAtins: Int?

    init(
        gestionar: GestionarObiceiuri,
        progresie: MotorProgresie,
        profilLocal: ProfilLocalHabitQuest
    ) {
        self.gestionar = gestionar
        self.progresie = progresie
        esteDemo = profilLocal.esteDemo
        defaults = profilLocal.defaults
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let obiceiuriActive = gestionar.obiceiuriActive
            let obiceiuriPozitive = obiceiuriActive.filter { $0.tip == .pozitiv }
            let obiceiuriNegative = obiceiuriActive.filter { $0.tip == .negativ }
            let ziAstazi = ZiCalendaristica(data: context.date, calendar: .autoupdatingCurrent)
            let iduriCompletateAstazi = Set(
                gestionar.stare.completari.lazy
                    .filter { $0.zi == ziAstazi }
                    .map(\.obiceiID)
            )
            let obiceiuriCompletate = obiceiuriPozitive.filter {
                iduriCompletateAstazi.contains($0.id)
            }
            let iduriObiceiuriCompletate = Set(obiceiuriCompletate.map(\.id))
            let obiceiuriDeFacut = obiceiuriPozitive.filter {
                !iduriObiceiuriCompletate.contains($0.id)
            }
            let rezultateNegative = Dictionary(uniqueKeysWithValues: obiceiuriNegative.map {
                ($0.id, gestionar.rezultatAstazi(pentru: $0.id))
            })
            let progresRealizat = obiceiuriCompletate.count + rezultateNegative.values.filter { $0 == .evitat }.count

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
                    obiceiuriCompletate: progresRealizat,
                    totalObiceiuri: obiceiuriActive.count,
                    dateDisponibile: gestionar.poateModificaDatele
                )
                .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                .padding(.bottom, SpatiiHabitQuest.normal)

                Group {
                    if !gestionar.poateModificaDatele {
                        StareDateObiceiuri(
                            mesaj: gestionar.mesajEroare,
                            reincearca: { gestionar.reincearcaIncarcarea() }
                        )
                    } else if gestionar.obiceiuriActive.isEmpty {
                        StareContinut("Niciun obicei pentru azi", pictograma: "checklist") {
                            Button("Adaugă primul obicei", systemImage: "plus") {
                                prezintaFormular = true
                            }
                            .buttonStyle(.bordered)
                        }
                    } else {
                        List {
                            if !obiceiuriPozitive.isEmpty {
                                Section("De făcut (\(obiceiuriDeFacut.count))") {
                                    ForEach(obiceiuriDeFacut) { obicei in
                                        randObicei(obicei, esteCompletat: false)
                                    }
                                }

                                Section("Completate (\(obiceiuriCompletate.count))") {
                                    ForEach(obiceiuriCompletate) { obicei in
                                        randObicei(obicei, esteCompletat: true)
                                    }
                                }
                            }

                            if !obiceiuriNegative.isEmpty {
                                Section("De evitat (\(obiceiuriNegative.count))") {
                                    ForEach(obiceiuriNegative) { obicei in
                                        randObicei(
                                            obicei,
                                            esteCompletat: false,
                                            rezultatZi: rezultateNegative[obicei.id] ?? .inAsteptare
                                        )
                                    }
                                }
                            }
                        }
                        .listStyle(.insetGrouped)
                        .listRowSpacing(SpatiiHabitQuest.compact)
                        .fundalListaHabitQuest()
                        .safeAreaInset(edge: .bottom, spacing: 0) {
                            if gestionar.poateModificaDatele {
                                butonAdaugaObicei
                                    .padding(.top, SpatiiHabitQuest.compact)
                                    .padding(.bottom, SpatiiHabitQuest.mic)
                                    .background(.regularMaterial)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(culori.fundalPrincipal)
            .onChange(of: ziAstazi) { _, _ in
                gestionar.finalizeazaZileAnterioare(panaLa: context.date)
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
        .sheet(isPresented: $prezintaFormular) {
            NavigationStack {
                EcranAdaugaObicei(gestionar: gestionar)
            }
        }
        .alertaOperatie("Nu s-a putut salva", mesaj: $eroareAfisata)
        .onAppear(perform: initializeazaProfilulDemo)
    }

    private func randObicei(
        _ obicei: Obicei,
        esteCompletat: Bool,
        rezultatZi: RezultatObiceiZi = .inAsteptare
    ) -> some View {
        return RandObiceiAzi(
            obicei: obicei,
            gestionar: gestionar,
            esteCompletat: esteCompletat,
            actiuneCompletare: { gestioneazaCompletarea(obicei, esteCompletat: esteCompletat) },
            rezultatZi: rezultatZi,
            progres: progresie.progresExperientaObiceiuri.first { $0.obiceiID == obicei.id },
            actiuneRezultat: { gestioneazaRezultatul($0, pentru: obicei) }
        )
    }

    private var butonAdaugaObicei: some View {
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
    }

    private func gestioneazaRezultatul(_ rezultat: RezultatObiceiZi, pentru obicei: Obicei) {
        let nivelAnterior = progresie.raport.nivel
        guard gestionar.marcheazaRezultat(rezultat, pentru: obicei.id) else {
            eroareAfisata = gestionar.mesajEroare ?? "Rezultatul zilei nu a putut fi salvat."
            return
        }
        progresie.reconciliaza(cu: gestionar.stare)
        actualizeazaNivel(deLa: nivelAnterior)
        FeedbackHabitQuest.reda(rezultat == .abatere ? .selectie : .succes, activ: vibratiiActive)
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
        let cheie = InitializatorProfilDemo.cheiePreferinta
        guard esteDemo, !defaults.bool(forKey: cheie), gestionar.poateModificaDatele else { return }

        guard gestionar.stare.obiceiuri.isEmpty, gestionar.stare.completari.isEmpty else {
            defaults.set(true, forKey: cheie)
            return
        }

        do {
            try gestionar.importaCopia(InitializatorProfilDemo.stareInitiala())
            defaults.set(true, forKey: cheie)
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
