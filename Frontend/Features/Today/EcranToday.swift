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
    @State private var dataSelectata = Calendar.autoupdatingCurrent.startOfDay(for: .now)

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
            let calendar = Calendar.autoupdatingCurrent
            let dataAstazi = calendar.startOfDay(for: context.date)
            let dataZileiSelectate = calendar.startOfDay(for: dataSelectata)
            let esteAstazi = calendar.isDate(dataZileiSelectate, inSameDayAs: dataAstazi)
            let ziCalendaristicaAstazi = ZiCalendaristica(data: dataAstazi, calendar: calendar)
            let ziSelectata = ZiCalendaristica(data: dataZileiSelectate, calendar: calendar)
            let obiceiuriPentruZi = esteAstazi
                ? gestionar.obiceiuriActive
                : gestionar.stare.obiceiuri.filter {
                    calendar.startOfDay(for: $0.dataCrearii) <= dataZileiSelectate
                }
            let obiceiuriPozitive = obiceiuriPentruZi.filter { $0.tip == .pozitiv }
            let obiceiuriNegative = obiceiuriPentruZi.filter { $0.tip == .negativ }
            let instantaneuSelectat = gestionar.instantaneu(pentru: ziSelectata)
            let iduriCompletate = Set(
                gestionar.stare.completari.lazy
                    .filter { $0.zi == ziSelectata }
                    .map(\.obiceiID)
            )
            let rezultateInstantaneu = (instantaneuSelectat?.intrari ?? []).reduce(into: [UUID: RezultatObiceiZi]()) {
                $0[$1.obiceiID] = $1.rezultat
            }
            let obiceiuriCompletate = obiceiuriPozitive.filter {
                iduriCompletate.contains($0.id) || rezultateInstantaneu[$0.id] == .completat
            }
            let iduriObiceiuriCompletate = Set(obiceiuriCompletate.map(\.id))
            let obiceiuriDeFacut = obiceiuriPozitive.filter {
                !iduriObiceiuriCompletate.contains($0.id)
            }
            let rezultateNegative = obiceiuriNegative.reduce(into: [UUID: RezultatObiceiZi]()) {
                $0[$1.id] = rezultateInstantaneu[$1.id]
                    ?? (esteAstazi ? gestionar.rezultatAstazi(pentru: $1.id) : .necunoscut)
            }
            let progresRealizat = obiceiuriCompletate.count + rezultateNegative.values.filter { $0 == .evitat }.count

            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                    Text(dataAfisata(dataZileiSelectate))
                        .font(TipografieHabitQuest.secundar)
                        .foregroundStyle(culori.textSecundar)

                    if !esteAstazi {
                        Label("Istoric · doar pentru consultare", systemImage: "clock")
                            .font(TipografieHabitQuest.detaliu)
                            .foregroundStyle(culori.textSecundar)
                    }
                }
                .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                .padding(.top, SpatiiHabitQuest.compact)
                .padding(.bottom, SpatiiHabitQuest.normal)

                CalendarSaptamanal(
                    zile: zileSaptamanale(pentru: dataAstazi),
                    ziCurenta: dataAstazi,
                    ziSelectata: dataZileiSelectate,
                    selecteazaZiua: selecteazaZiua
                )
                .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                .padding(.bottom, SpatiiHabitQuest.normal)

                if esteAstazi, let misiuneAzi = progresie.misiuni.first(where: { $0.id.hasPrefix("zilnica-3-") }) {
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
                    totalObiceiuri: obiceiuriPentruZi.count,
                    dateDisponibile: gestionar.poateModificaDatele,
                    titlu: esteAstazi ? "Progresul de azi" : "Progresul zilei",
                    mesajFaraObiceiuri: esteAstazi ? "Niciun obicei activ" : "Nicio activitate în această zi"
                )
                .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                .padding(.bottom, SpatiiHabitQuest.normal)

                Group {
                    if !gestionar.poateModificaDatele {
                        StareDateObiceiuri(
                            mesaj: gestionar.mesajEroare,
                            reincearca: { gestionar.reincearcaIncarcarea() }
                        )
                    } else if obiceiuriPentruZi.isEmpty {
                        if esteAstazi {
                            StareContinut("Niciun obicei pentru azi", pictograma: "checklist") {
                                Button("Adaugă primul obicei", systemImage: "plus") {
                                    prezintaFormular = true
                                }
                                .stilButonSecundarHabitQuest(culoare: culori.actiune)
                            }
                        } else {
                            StareContinut(
                                "Nicio activitate în această zi",
                                pictograma: "calendar",
                                mesaj: "Nu există obiceiuri sau înregistrări păstrate pentru data selectată."
                            )
                        }
                    } else {
                        List {
                            if !obiceiuriPozitive.isEmpty {
                                if esteAstazi {
                                    Section("De făcut (\(obiceiuriDeFacut.count))") {
                                        ForEach(obiceiuriDeFacut) { obicei in
                                            randObicei(obicei, esteCompletat: false, dataSelectata: dataZileiSelectate, esteEditabil: true)
                                        }
                                    }

                                    Section("Completate (\(obiceiuriCompletate.count))") {
                                        ForEach(obiceiuriCompletate) { obicei in
                                            randObicei(obicei, esteCompletat: true, dataSelectata: dataZileiSelectate, esteEditabil: true)
                                        }
                                    }
                                } else {
                                    Section("Completate (\(obiceiuriCompletate.count))") {
                                        ForEach(obiceiuriCompletate) { obicei in
                                            randObicei(obicei, esteCompletat: true, dataSelectata: dataZileiSelectate, esteEditabil: false)
                                        }
                                    }

                                    Section("Necompletate (\(obiceiuriDeFacut.count))") {
                                        ForEach(obiceiuriDeFacut) { obicei in
                                            randObicei(obicei, esteCompletat: false, dataSelectata: dataZileiSelectate, esteEditabil: false)
                                        }
                                    }
                                }
                            }

                            if !obiceiuriNegative.isEmpty {
                                Section(esteAstazi ? "De evitat (\(obiceiuriNegative.count))" : "Rezultate înregistrate (\(obiceiuriNegative.count))") {
                                    ForEach(obiceiuriNegative) { obicei in
                                        randObicei(
                                            obicei,
                                            esteCompletat: false,
                                            dataSelectata: dataZileiSelectate,
                                            esteEditabil: esteAstazi,
                                            rezultatZi: rezultateNegative[obicei.id] ?? .necunoscut
                                        )
                                    }
                                }
                            }
                        }
                        .listStyle(.insetGrouped)
                        .listRowSpacing(SpatiiHabitQuest.compact)
                        .fundalListaHabitQuest()
                        .safeAreaInset(edge: .bottom, spacing: 0) {
                            if gestionar.poateModificaDatele && esteAstazi {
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
            .onChange(of: ziCalendaristicaAstazi) { ziVeche, ziNoua in
                if let dataVeche = ziVeche.data(in: calendar), calendar.isDate(dataSelectata, inSameDayAs: dataVeche) {
                    dataSelectata = ziNoua.data(in: calendar) ?? dataAstazi
                }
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
        dataSelectata: Date,
        esteEditabil: Bool,
        rezultatZi: RezultatObiceiZi = .inAsteptare
    ) -> some View {
        return RandObiceiAzi(
            obicei: obicei,
            gestionar: gestionar,
            esteCompletat: esteCompletat,
            dataSelectata: dataSelectata,
            esteEditabil: esteEditabil,
            actiuneCompletare: { gestioneazaCompletarea(obicei, esteCompletat: esteCompletat) },
            rezultatZi: rezultatZi,
            progres: esteEditabil ? progresie.progresExperientaObiceiuri.first { $0.obiceiID == obicei.id } : nil,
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
            .stilButonPrincipalHabitQuest(culoare: culori.actiune)
            .clipShape(Circle())
            .shadow(
                color: culori.umbraControlPlutitor,
                radius: ElevatieHabitQuest.razaUmbraControlPlutitor,
                y: ElevatieHabitQuest.deplasareYControlPlutitor
            )
            .accessibilityLabel("Adaugă obicei")
            .accessibilityIdentifier("adauga-obicei")
        }
        .padding(.horizontal, SpatiiHabitQuest.margineEcran)
    }

    private func selecteazaZiua(_ data: Date) {
        let calendar = Calendar.autoupdatingCurrent
        guard !calendar.isDate(dataSelectata, inSameDayAs: data) else { return }
        dataSelectata = calendar.startOfDay(for: data)
        FeedbackHabitQuest.reda(.selectie, activ: vibratiiActive)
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
        var obiceiuriRealizatePeZi: [ZiCalendaristica: Set<UUID>] = [:]
        for completare in stare.completari where iduriObiceiuri.contains(completare.obiceiID) {
            obiceiuriRealizatePeZi[completare.zi, default: []].insert(completare.obiceiID)
        }
        for instantaneu in stare.instantaneeZilnice {
            for intrare in instantaneu.intrari where intrare.rezultat == .evitat {
                obiceiuriRealizatePeZi[instantaneu.zi, default: []].insert(intrare.obiceiID)
            }
        }

        return (0..<7).compactMap { index in
            guard let data = calendar.date(byAdding: .day, value: index, to: interval.start) else {
                return nil
            }

            let zi = ZiCalendaristica(data: data, calendar: calendar)
            return ZiProgresSaptamanal(data: data, numarCompletari: obiceiuriRealizatePeZi[zi, default: []].count)
        }
    }
}
