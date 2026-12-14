import MotorObiceiuri
import SwiftUI

private enum FoaieJourney: Identifiable {
    case zi(Date)
    case istoric
    case provocari

    var id: String {
        switch self {
        case let .zi(data): "zi-\(Int(data.timeIntervalSince1970))"
        case .istoric: "istoric"
        case .provocari: "provocari"
        }
    }

    var necesitaInaltimeMare: Bool {
        if case .istoric = self { return true }
        return false
    }
}

struct EcranJourneyProgresie: View {
    let gestionar: GestionarObiceiuri
    let personaj: Personaj
    let esteActiv: Bool
    let deschideAzi: () -> Void

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @AppStorage("animatiiActive") private var animatiiActive = true
    @AppStorage("vibratiiActive") private var vibratiiActive = true
    @AppStorage("regiuneLume") private var regiunePersistata = RegiuneSat.pajiste.rawValue
    @State private var dataSelectata = Calendar.autoupdatingCurrent.startOfDay(for: .now)
    @State private var foaie: FoaieJourney?
    @State private var mesajEroare: String?

    private let calendar = Calendar.autoupdatingCurrent

    private var regiune: RegiuneSat {
        RegiuneSat(rawValue: regiunePersistata) ?? .pajiste
    }

    private var obiceiuriNegative: [Obicei] {
        PoliticaChecklistJourney.obiceiuriNegative(din: gestionar.obiceiuriActive)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let azi = calendar.startOfDay(for: context.date)
            let zile = PlanificatorJourney.construieste(
                din: gestionar.stare,
                azi: azi,
                calendar: calendar
            )
            let ziAfisata = calendar.startOfDay(for: dataSelectata)
            let ziSelectata = zile.first { calendar.isDate($0.data, inSameDayAs: ziAfisata) }
            let primaZi = zile.first?.data ?? azi
            let ultimaZi = zile.last?.data ?? azi

            ZStack {
                TraseuJourney(
                    zile: zile,
                    ziSelectata: ziAfisata,
                    personaj: personaj,
                    regiune: regiune,
                    animatiiActive: animatiiActive,
                    esteActiva: esteActiv,
                    selecteazaZiua: selecteazaZi
                )
                .ignoresSafeArea()

                VStack(spacing: SpatiiHabitQuest.normal) {
                    antet
                    Spacer(minLength: 0)
                    controale(
                        zi: ziAfisata,
                        rezumat: ziSelectata,
                        azi: azi,
                        inceput: primaZi,
                        final: ultimaZi
                    )
                }
                .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                .padding(.top, SpatiiHabitQuest.compact)
                .padding(.bottom, SpatiiHabitQuest.normal)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(culori.fundalPrincipal.ignoresSafeArea())
            .onChange(of: calendar.startOfDay(for: context.date)) { ziVeche, ziNoua in
                if calendar.isDate(dataSelectata, inSameDayAs: ziVeche) {
                    dataSelectata = ziNoua
                }
            }
            .sheet(item: $foaie) { destinatie in
                NavigationStack {
                    continutFoaie(destinatie, zi: ziAfisata, rezumat: ziSelectata, azi: azi, zile: zile)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Închide") { foaie = nil }
                                    .accessibilityLabel("Închide detaliile Journey")
                            }
                        }
                }
                .presentationDetents(destinatie.necesitaInaltimeMare ? [.large] : [.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .alertaOperatie("Nu s-a putut salva", mesaj: $mesajEroare)
    }

    private var antet: some View {
        HStack(alignment: .center, spacing: SpatiiHabitQuest.compact) {
            VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                Text("Journey")
                    .font(TipografieHabitQuest.titlu)
                    .foregroundStyle(culori.textPrincipal)
                    .accessibilityAddTraits(.isHeader)
                Text("Trecut păstrat · prezent activ · viitor neconfirmat")
                    .font(TipografieHabitQuest.detaliu)
                    .foregroundStyle(culori.textSecundar)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: SpatiiHabitQuest.mic)
            Menu {
                Picker("Regiune demonstrativă", selection: $regiunePersistata) {
                    ForEach(RegiuneSat.allCases) { regiune in
                        Text(regiune.nume).tag(regiune.rawValue)
                    }
                }
            } label: {
                Label(regiune.nume, systemImage: "mountain.2.fill")
                    .font(TipografieHabitQuest.detaliu.weight(.semibold))
                    .foregroundStyle(culori.textPrincipal)
                    .lineLimit(1)
                    .padding(.horizontal, SpatiiHabitQuest.compact)
                    .frame(minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
                    .background { material(rounded: RazeHabitQuest.control) }
                    .contentShape(Capsule())
            }
            .accessibilityLabel("Regiune vizuală: \(regiune.nume)")
        }
        .padding(.horizontal, SpatiiHabitQuest.normal)
        .padding(.vertical, SpatiiHabitQuest.compact)
        .background { material(rounded: RazeHabitQuest.suprafata) }
    }

    private func controale(
        zi: Date,
        rezumat: ZiJourney?,
        azi: Date,
        inceput: Date,
        final: Date
    ) -> some View {
        HStack(spacing: SpatiiHabitQuest.mic) {
            Button {
                navigheaza(cu: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .frame(width: SpatiiHabitQuest.zonaInteractivaMinima, height: SpatiiHabitQuest.zonaInteractivaMinima)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(zi <= inceput)
            .accessibilityLabel("Ziua anterioară")

            VStack(spacing: 2) {
                Text(zi.formatted(Date.FormatStyle(locale: Locale(identifier: "ro_RO")).weekday(.wide).day().month(.wide)))
                    .font(TipografieHabitQuest.detaliu.weight(.semibold))
                    .foregroundStyle(culori.textPrincipal)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(rezumat?.stare.titlu ?? "Fără rezultat păstrat")
                    .font(TipografieHabitQuest.detaliu)
                    .foregroundStyle(culori.textSecundar)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
            .contentShape(Rectangle())
            .onTapGesture { foaie = .zi(zi) }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Deschide rezultatele și detaliile acestei zile.")

            Button {
                selecteazaZi(azi)
            } label: {
                Image(systemName: "scope")
                    .font(.body.weight(.semibold))
                    .frame(width: SpatiiHabitQuest.zonaInteractivaMinima, height: SpatiiHabitQuest.zonaInteractivaMinima)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Revino la ziua curentă")

            Button {
                foaie = .istoric
            } label: {
                Image(systemName: "calendar")
                    .font(.body.weight(.semibold))
                    .frame(width: SpatiiHabitQuest.zonaInteractivaMinima, height: SpatiiHabitQuest.zonaInteractivaMinima)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Explorează toate zilele Journey")

            if !obiceiuriNegative.isEmpty {
                Button {
                    foaie = .provocari
                } label: {
                    Image(systemName: "bolt.shield")
                        .font(.body.weight(.semibold))
                        .frame(width: SpatiiHabitQuest.zonaInteractivaMinima, height: SpatiiHabitQuest.zonaInteractivaMinima)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Întâlniri cu obiceiurile de evitat")
            }

            Button {
                navigheaza(cu: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .frame(width: SpatiiHabitQuest.zonaInteractivaMinima, height: SpatiiHabitQuest.zonaInteractivaMinima)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(zi >= final)
            .accessibilityLabel("Ziua următoare")
        }
        .foregroundStyle(culori.actiune)
        .padding(.horizontal, SpatiiHabitQuest.mic)
        .padding(.vertical, SpatiiHabitQuest.mic)
        .background { material(rounded: RazeHabitQuest.control) }
    }

    @ViewBuilder
    private func continutFoaie(
        _ destinatie: FoaieJourney,
        zi: Date,
        rezumat: ZiJourney?,
        azi: Date,
        zile: [ZiJourney]
    ) -> some View {
        switch destinatie {
        case .istoric:
            ListaZileJourney(zile: zile) { data in
                selecteazaZi(data)
                foaie = nil
            }
        case .provocari:
            FoaieProvocariJourney(gestionar: gestionar, obiceiuri: obiceiuriNegative) { data in
                selecteazaZi(data)
                foaie = nil
            }
        case .zi:
            FoaieZiJourney(
                zi: zi,
                azi: azi,
                rezumat: rezumat,
                gestionar: gestionar,
                obiceiuriNegative: obiceiuriNegative,
                eroare: { mesajEroare = $0 },
                deschideAzi: {
                    foaie = nil
                    deschideAzi()
                }
            )
        }
    }

    private func selecteazaZi(_ data: Date) {
        let actiune = { dataSelectata = calendar.startOfDay(for: data) }
        if animatiiActive && !reduceMotion {
            withAnimation(.easeInOut(duration: 0.2), actiune)
        } else {
            actiune()
        }
        FeedbackHabitQuest.reda(.selectie, activ: vibratiiActive)
    }

    private func navigheaza(cu pas: Int) {
        guard let data = calendar.date(byAdding: .day, value: pas, to: calendar.startOfDay(for: dataSelectata)) else { return }
        selecteazaZi(data)
    }

    private func material(rounded radius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return Group {
            if reduceTransparency {
                shape.fill(culori.suprafataSecundara.opacity(0.98))
            } else if #available(iOS 26.0, *) {
                Color.clear.glassEffect(.regular, in: shape)
            } else {
                shape.fill(.regularMaterial)
            }
        }
    }
}

private struct ListaZileJourney: View {
    let zile: [ZiJourney]
    let selecteaza: (Date) -> Void

    @Environment(\.culoriHabitQuest) private var culori

    var body: some View {
        List {
            ForEach(zile.reversed()) { zi in
                Button { selecteaza(zi.data) } label: {
                    HStack(spacing: SpatiiHabitQuest.normal) {
                        Image(systemName: zi.stare.simbol)
                            .foregroundStyle(culoare(zi.stare))
                            .frame(width: 24)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                            Text(zi.data.formatted(Date.FormatStyle(locale: Locale(identifier: "ro_RO")).weekday(.wide).day().month(.wide).year()))
                                .font(TipografieHabitQuest.secundar.weight(.medium))
                                .foregroundStyle(culori.textPrincipal)
                            Text(zi.stare.titlu)
                                .font(TipografieHabitQuest.detaliu)
                                .foregroundStyle(culori.textSecundar)
                        }
                        Spacer()
                        if zi.reusite + zi.ratate > 0 {
                            Text("\(zi.reusite) / \(zi.reusite + zi.ratate)")
                                .font(TipografieHabitQuest.detaliu.monospacedDigit())
                                .foregroundStyle(culori.textSecundar)
                        }
                    }
                    .frame(minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(zi.data.formatted(date: .complete, time: .omitted)), \(zi.stare.titlu)")
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(culori.fundalPrincipal)
        .navigationTitle("Zile Journey")
    }

    private func culoare(_ stare: StareZiJourney) -> Color {
        switch stare {
        case .prezent, .viitor: culori.actiune
        case .succes: culori.progres
        case .progres: culori.accentChihlimbar
        case .abatere: culori.avertisment
        case .faraObiective, .necunoscuta: culori.textSecundar
        }
    }
}

private struct FoaieZiJourney: View {
    let zi: Date
    let azi: Date
    let rezumat: ZiJourney?
    let gestionar: GestionarObiceiuri
    let obiceiuriNegative: [Obicei]
    let eroare: (String) -> Void
    let deschideAzi: () -> Void

    @Environment(\.culoriHabitQuest) private var culori
    @AppStorage("vibratiiActive") private var vibratiiActive = true
    private let calendar = Calendar.autoupdatingCurrent

    private var esteAzi: Bool { calendar.isDate(zi, inSameDayAs: azi) }
    private var esteViitor: Bool { zi > azi }
    private var obiectiveNegativPlanificate: [Obicei] {
        obiceiuriNegative.filter { obicei in
            switch obicei.frecventa {
            case .zilnica: true
            case let .saptamanala(tinta): gestionar.progresSaptamanal(pentru: obicei, la: zi) < tinta
            }
        }
    }

    var body: some View {
        List {
            Section {
                Label(rezumat?.stare.titlu ?? "Fără rezultat păstrat", systemImage: rezumat?.stare.simbol ?? "questionmark.circle")
                    .font(TipografieHabitQuest.accent)
                    .foregroundStyle(culori.textPrincipal)
                Text(mesajZilei)
                    .font(TipografieHabitQuest.secundar)
                    .foregroundStyle(culori.textSecundar)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text(zi.formatted(Date.FormatStyle(locale: Locale(identifier: "ro_RO")).weekday(.wide).day().month(.wide).year()))
            }

            if esteAzi {
                Section("Obiceiuri de evitat astăzi") {
                    if obiectiveNegativPlanificate.isEmpty {
                        Text(obiceiuriNegative.isEmpty
                             ? "Nu ai încă obiceiuri de evitat pentru Journey."
                             : "Țintele săptămânale de evitare au fost atinse.")
                            .font(TipografieHabitQuest.secundar)
                            .foregroundStyle(culori.textSecundar)
                    } else {
                        ForEach(obiectiveNegativPlanificate) { obicei in
                            RandObiceiAzi(
                                obicei: obicei,
                                gestionar: gestionar,
                                esteCompletat: false,
                                dataSelectata: zi,
                                esteEditabil: true,
                                actiuneCompletare: {},
                                rezultatZi: gestionar.rezultatAstazi(pentru: obicei.id),
                                progres: nil,
                                actiuneRezultat: { rezultat in
                                    guard gestionar.marcheazaRezultat(rezultat, pentru: obicei.id) else {
                                        eroare(gestionar.mesajEroare ?? "Rezultatul zilei nu a putut fi salvat.")
                                        return
                                    }
                                    FeedbackHabitQuest.reda(rezultat == .abatere ? .selectie : .succes, activ: vibratiiActive)
                                }
                            )
                        }
                    }
                }
            } else if esteViitor {
                Section("Ramuri posibile · previzualizare") {
                    Label("Continuitate", systemImage: "arrow.up.right.circle")
                    Text(mesajContinuitate)
                        .font(TipografieHabitQuest.detaliu)
                        .foregroundStyle(culori.textSecundar)
                    if !obiceiuriNegative.isEmpty {
                        Label("Perioadă dificilă", systemImage: "arrow.turn.down.right")
                        Text("Dacă apare o abatere la \(obiceiuriNegative.map(\.nume).joined(separator: ", ")), traseul poate face un pas lateral. Niciun rezultat viitor nu este înregistrat.")
                            .font(TipografieHabitQuest.detaliu)
                            .foregroundStyle(culori.textSecundar)
                    }
                    if let abatereRecuperabila {
                        Label("Revenire", systemImage: "arrow.uturn.forward.circle")
                        Text("Poți reveni la progres după abaterea înregistrată pentru \(abatereRecuperabila).")
                            .font(TipografieHabitQuest.detaliu)
                            .foregroundStyle(culori.textSecundar)
                    }
                    Text("Aceste ramuri sunt ipoteze vizuale. Nu aleg o cale în locul tău și nu salvează date.")
                        .font(TipografieHabitQuest.detaliu)
                        .foregroundStyle(culori.textSecundar)
                }
            } else {
                Section("Rezultatele păstrate") {
                    if let instantaneu = rezumat?.instantaneu {
                        ForEach(instantaneu.intrari) { intrare in
                            rezultat(intrare)
                        }
                        let rezultateSaptamanale = instantaneu.intrari.filter { $0.rezultatSaptamanal != nil }
                        if !rezultateSaptamanale.isEmpty {
                            ForEach(rezultateSaptamanale) { intrare in
                                if let rezultat = intrare.rezultatSaptamanal {
                                    Label(
                                        "\(intrare.nume ?? "Obiectiv săptămânal") · săptămână: \(titlu(rezultat))",
                                        systemImage: "calendar.badge.checkmark"
                                    )
                                    .font(TipografieHabitQuest.detaliu)
                                    .foregroundStyle(culoare(rezultat))
                                }
                            }
                        }
                        if instantaneu.intrari.isEmpty {
                            Text("Nu au existat obiective aplicabile în această zi.")
                                .font(TipografieHabitQuest.secundar)
                                .foregroundStyle(culori.textSecundar)
                        }
                    } else {
                        Label("Nu există un snapshot pentru această zi. Istoricul nu este considerat ratat.", systemImage: "questionmark.circle")
                            .font(TipografieHabitQuest.secundar)
                            .foregroundStyle(culori.textSecundar)
                    }
                }

            if let evenimente = rezumat?.instantaneu?.evenimenteRPG, !evenimente.isEmpty {
                Section("Evenimente asociate") {
                    ForEach(evenimente) { eveniment in
                        Label(descriere(eveniment), systemImage: "sparkle")
                            .font(TipografieHabitQuest.detaliu)
                            .foregroundStyle(culori.textSecundar)
                    }
                }
            }
            }

            if esteAzi {
                Section {
                    Button("Deschide Azi", action: deschideAzi)
                }
            }
        }
        .listStyle(.insetGrouped)
        .fundalListaHabitQuest()
        .navigationTitle("Journey")
    }

    private var mesajZilei: String {
        if esteAzi { return "Prezentul rămâne conectat la rezultatele și obiceiurile active din Habit Engine." }
        if esteViitor { return "Ziua viitoare este o previzualizare. Journey nu o înregistrează ca succes sau eșec." }
        if rezumat?.stare == .necunoscuta { return "Nu există date complete pentru această zi; nu deducem o abatere." }
        if rezumat?.stare == .faraObiective { return "Snapshot-ul păstrat nu conține obiective aplicabile." }
        return "Istoricul este afișat din snapshot-ul local păstrat de Habit Engine."
    }

    private var mesajContinuitate: String {
        let dataUltimuluiProgres = gestionar.stare.instantaneeZilnice
            .filter { $0.intrari.contains { $0.rezultat == .completat || $0.rezultat == .evitat } }
            .compactMap({ $0.zi.data(in: calendar) })
            .max()
        guard let dataUltimuluiProgres else {
            return "Dacă ritmul continuă, traseul poate urma direcția principală; este doar o posibilitate."
        }
        let data = dataUltimuluiProgres.formatted(date: .abbreviated, time: .omitted)
        return "Ultimul progres păstrat este din \(data); continuitatea rămâne o posibilitate, nu o predicție."
    }

    private var abatereRecuperabila: String? {
        gestionar.stare.instantaneeZilnice
            .flatMap(\.intrari)
            .first(where: { $0.tip == .negativ && $0.rezultat == .abatere })?
            .nume
    }

    private func rezultat(_ intrare: IntrareInstantaneuZi) -> some View {
        HStack {
            Image(systemName: simbol(intrare.rezultat))
                .foregroundStyle(culoare(intrare.rezultat))
                .accessibilityHidden(true)
            Text(intrare.nume ?? "Obicei cu detalii indisponibile")
                .font(TipografieHabitQuest.secundar)
                .foregroundStyle(culori.textPrincipal)
            Spacer()
            Text(titlu(intrare.rezultat))
                .font(TipografieHabitQuest.detaliu)
                .foregroundStyle(culoare(intrare.rezultat))
        }
        .accessibilityElement(children: .combine)
    }

    private func simbol(_ rezultat: RezultatObiceiZi) -> String {
        switch rezultat {
        case .completat, .evitat: "checkmark.circle.fill"
        case .ratat, .abatere: "arrow.uturn.backward.circle.fill"
        case .pauza: "pause.circle"
        case .inAsteptare, .necunoscut: "questionmark.circle"
        }
    }

    private func culoare(_ rezultat: RezultatObiceiZi) -> Color {
        switch rezultat {
        case .completat, .evitat: culori.progres
        case .ratat, .abatere: culori.avertisment
        default: culori.textSecundar
        }
    }

    private func titlu(_ rezultat: RezultatObiceiZi) -> String {
        switch rezultat {
        case .completat: "Completat"
        case .ratat: "Ratat"
        case .evitat: "Evitare înregistrată"
        case .abatere: "Abatere înregistrată"
        case .pauza: "Pauză"
        case .inAsteptare: "În așteptare"
        case .necunoscut: "Necunoscut"
        }
    }

    private func descriere(_ eveniment: EvenimentRPGInstantaneu) -> String {
        let nume = gestionar.stare.obiceiuri.first(where: { $0.id == eveniment.obiceiID })?.nume ?? "Provocare"
        return switch eveniment.tip {
        case .lovituraBoss: "\(nume) · evitare înregistrată · \(eveniment.valoare)"
        case .regenerareBoss: "\(nume) · abatere înregistrată · \(eveniment.valoare)"
        case .pragAtins: "\(nume) · prag de progres atins · \(eveniment.valoare)"
        }
    }
}

private struct InregistrareBossJourney: Identifiable {
    let data: Date
    let eveniment: EvenimentRPGInstantaneu

    var id: String { eveniment.id }
}

private struct FoaieProvocariJourney: View {
    let gestionar: GestionarObiceiuri
    let obiceiuri: [Obicei]
    let deschideZiua: (Date) -> Void

    @Environment(\.culoriHabitQuest) private var culori
    private let calendar = Calendar.autoupdatingCurrent

    var body: some View {
        List {
            if obiceiuri.isEmpty {
                ContentUnavailableView("Fără provocări active", systemImage: "bolt.shield", description: Text("Journey afișează întâlniri numai pentru obiceiurile de evitat active."))
            }
            ForEach(obiceiuri) { obicei in
                if let boss = gestionar.boss(pentru: obicei.id) {
                    Section {
                        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
                            HStack {
                                Label(obicei.nume, systemImage: "bolt.shield.fill")
                                    .font(TipografieHabitQuest.accent)
                                    .foregroundStyle(culori.textPrincipal)
                                Spacer()
                                Text("\(boss.puncteViata)/\(boss.puncteViataMaxime)")
                                    .font(TipografieHabitQuest.detaliu.monospacedDigit())
                                    .foregroundStyle(culori.textSecundar)
                            }
                            ProgressView(value: Double(boss.puncteViata), total: Double(max(1, boss.puncteViataMaxime)))
                                .tint(culori.actiune)
                                Text("Prag păstrat: \(boss.pragAtins). Starea provine din motorul existent; Journey nu aplică damage sau regenerare suplimentară.")
                                    .font(TipografieHabitQuest.detaliu)
                                    .foregroundStyle(culori.textSecundar)
                                    .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, SpatiiHabitQuest.mic)
                    } header: {
                        Text("Întâlnire asociată")
                    }

                    let evenimente = gestionar.stare.instantaneeZilnice
                        .compactMap { instantaneu -> [InregistrareBossJourney] in
                            guard let data = instantaneu.zi.data(in: calendar) else { return [] }
                            return instantaneu.evenimenteRPG
                                .filter { $0.obiceiID == obicei.id && $0.tip != .pragAtins }
                                .map { InregistrareBossJourney(data: data, eveniment: $0) }
                        }
                        .flatMap { $0 }
                        .sorted { $0.data > $1.data }

                    Section("Istoricul întâlnirilor") {
                        if evenimente.isEmpty {
                            Text("Nu există întâlniri înregistrate pentru acest obicei.")
                                .font(TipografieHabitQuest.secundar)
                                .foregroundStyle(culori.textSecundar)
                        } else {
                            ForEach(evenimente) { inregistrare in
                                Button { deschideZiua(inregistrare.data) } label: {
                                    HStack {
                                        Label(
                                            inregistrare.eveniment.tip == .lovituraBoss ? "Evitare" : "Abatere",
                                            systemImage: inregistrare.eveniment.tip == .lovituraBoss ? "checkmark.circle" : "arrow.uturn.backward.circle"
                                        )
                                        .foregroundStyle(inregistrare.eveniment.tip == .lovituraBoss ? culori.progres : culori.avertisment)
                                        Spacer()
                                        Text(inregistrare.data.formatted(date: .abbreviated, time: .omitted))
                                            .foregroundStyle(culori.textSecundar)
                                    }
                                    .frame(minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Deschide întâlnirea \(inregistrare.data.formatted(date: .complete, time: .omitted))")
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .fundalListaHabitQuest()
        .navigationTitle("Provocări")
    }
}

enum PoliticaChecklistJourney {
    static func obiceiuriNegative(din obiceiuri: [Obicei]) -> [Obicei] {
        obiceiuri.filter { $0.tip == .negativ }
    }
}
