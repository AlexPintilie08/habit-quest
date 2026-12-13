import MotorObiceiuri
import SwiftUI

private enum RamuraJourney: String, CaseIterable, Identifiable {
    case complet
    case partial
    case revenire

    var id: Self { self }

    var titlu: String {
        switch self {
        case .complet: "Complet"
        case .partial: "Parțial"
        case .revenire: "Revenire"
        }
    }

    var simbol: String {
        switch self {
        case .complet: "checkmark.circle"
        case .partial: "circle.lefthalf.filled"
        case .revenire: "arrow.uturn.forward.circle"
        }
    }

    var conditie: String {
        switch self {
        case .complet: "Dacă sunt îndeplinite toate obiectivele deja planificate."
        case .partial: "Dacă rămâne deschis cel mult un obiectiv planificat."
        case .revenire: "Dacă primul pas al zilei este revenirea la primul obicei planificat."
        }
    }
}

struct EcranJourneyProgresie: View {
    let gestionar: GestionarObiceiuri
    let personaj: Personaj
    let deschideAzi: () -> Void

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("animatiiActive") private var animatiiActive = true
    @AppStorage("vibratiiActive") private var vibratiiActive = true
    @State private var dataSelectata = Calendar.autoupdatingCurrent.startOfDay(for: Date())
    @State private var ramuraSelectata: RamuraJourney = .complet
    @State private var mesajEroare: String?

    private let calendar = Calendar.autoupdatingCurrent

    private var azi: Date { calendar.startOfDay(for: Date()) }

    private var obiceiuriActive: [Obicei] { gestionar.obiceiuriActive }

    private var obiectivePlanificate: [Obicei] {
        obiceiuriActive.filter { obicei in
            switch obicei.frecventa {
            case .zilnica:
                true
            case let .saptamanala(sesiuniTinta):
                gestionar.progresSaptamanal(pentru: obicei, la: dataSelectata) < sesiuniTinta
            }
        }
    }

    private var zileTraseu: [Date] {
        let datePersistente = gestionar.stare.instantaneeZilnice.compactMap { $0.zi.data(in: calendar) }
        let dateCompletari = gestionar.stare.completari.compactMap { $0.zi.data(in: calendar) }
        let dateCrearii = gestionar.stare.obiceiuri.map(\.dataCrearii)
        let inceput = (datePersistente + dateCompletari + dateCrearii).map(calendar.startOfDay(for:)).min() ?? azi
        let zileTrecute = max(0, calendar.dateComponents([.day], from: inceput, to: azi).day ?? 0)
        let viitor = (1...7).reversed().compactMap { calendar.date(byAdding: .day, value: $0, to: azi) }
        let trecut = (0..<zileTrecute).compactMap { calendar.date(byAdding: .day, value: -$0 - 1, to: azi) }
        return viitor + [azi] + trecut
    }

    private var elementeTraseu: [ElementTraseuJourney] {
        zileTraseu.enumerated().map { index, zi in
            let instantaneu = gestionar.instantaneu(pentru: zi)
            let areRezultatPozitiv = instantaneu?.intrari.contains {
                $0.rezultat == .completat || $0.rezultat == .evitat
            } ?? false
            let numarRezultate: Int? = if zi <= azi, let instantaneu {
                instantaneu.intrari.filter { $0.rezultat == .completat || $0.rezultat == .evitat }.count
            } else {
                nil
            }
            let diferenta = calendar.dateComponents([.day], from: azi, to: zi).day ?? 0
            let alternanta = abs(diferenta).isMultiple(of: 2)
            let sideStep = areObiectivNerealizat(pentru: zi)

            return ElementTraseuJourney(
                data: zi,
                etichetaAccesibilitate: etichetaZi(zi),
                stare: zi > azi ? .viitor : areRezultatPozitiv ? .progres : .neutru,
                numarRezultate: numarRezultate,
                esteAzi: calendar.isDate(zi, inSameDayAs: azi),
                esteSelectat: calendar.isDate(zi, inSameDayAs: dataSelectata),
                marcatorEsteSelectat: zi == dataSelectata,
                butonEsteInStanga: alternanta != sideStep,
                deplasareMarcator: index.isMultiple(of: 2) ? -12 : 12
            )
        }
    }

    private var instantaneuSelectat: InstantaneuZi? {
        gestionar.instantaneu(pentru: dataSelectata)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.sectiune) {
            antet
            traseu
            ziSelectata
        }
        .padding(.horizontal, SpatiiHabitQuest.margineEcran)
        .padding(.top, SpatiiHabitQuest.sectiune)
        .padding(.bottom, SpatiiHabitQuest.normal)
        .frame(maxWidth: 700, maxHeight: .infinity, alignment: .top)
        .frame(maxWidth: .infinity)
        .background(culori.fundalPrincipal.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .alertaOperatie("Nu s-a putut salva", mesaj: $mesajEroare)
    }

    private var antet: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
            Text("Journey")
                .font(TipografieHabitQuest.titlu)
                .foregroundStyle(culori.textPrincipal)
                .accessibilityAddTraits(.isHeader)
            Text("O zi, un pas. Trecutul rămâne al tău, iar ziua de azi se leagă de obiceiurile active.")
                .font(TipografieHabitQuest.secundar)
                .foregroundStyle(culori.textSecundar)
        }
    }

    private var traseu: some View {
        TraseuJourney(
            elemente: elementeTraseu,
            azi: azi,
            personaj: personaj,
            animatiePermisa: animatiiActive,
            selecteazaZiua: selecteazaZi
        )
    }

    private var ziSelectata: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.normal) {
            HStack {
                VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                    Text(dataSelectata.formatted(Date.FormatStyle(locale: Locale(identifier: "ro_RO")).weekday(.wide).day().month(.wide)))
                        .font(TipografieHabitQuest.accent)
                        .foregroundStyle(culori.textPrincipal)
                    Text(titluZileiSelectate)
                        .font(TipografieHabitQuest.detaliu)
                        .foregroundStyle(culori.textSecundar)
                }
                Spacer()
                if calendar.isDate(dataSelectata, inSameDayAs: azi) {
                    Button("Deschide Azi", action: deschideAzi)
                        .buttonStyle(.bordered)
                        .tint(culori.actiune)
                }
            }

            if calendar.isDate(dataSelectata, inSameDayAs: azi) {
                detaliiAzi
            } else if dataSelectata > azi {
                ramuriViitoare
            } else {
                detaliiIstorice
            }

            if calendar.isDate(dataSelectata, inSameDayAs: azi) {
                sefiObiceiuriNegative
            }
        }
        .padding(SpatiiHabitQuest.normal)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(culori.suprafataSecundara, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var detaliiAzi: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
            if obiceiuriActive.isEmpty {
                Text("Adaugă obiceiuri în Azi pentru a vedea planul zilei aici.")
                    .font(TipografieHabitQuest.secundar)
                    .foregroundStyle(culori.textSecundar)
            } else {
                ForEach(obiceiuriActive) { obicei in
                    RandObiceiAzi(
                        obicei: obicei,
                        gestionar: gestionar,
                        esteCompletat: gestionar.esteCompletatAstazi(obicei.id),
                        actiuneCompletare: { comutaCompletarea(obicei) },
                        rezultatZi: gestionar.rezultatAstazi(pentru: obicei.id),
                        progres: nil,
                        actiuneRezultat: { inregistreaza($0, pentru: obicei) }
                    )
                }
            }
        }
    }

    private var detaliiIstorice: some View {
        Group {
            if let instantaneuSelectat {
                VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
                    ForEach(instantaneuSelectat.intrari) { intrare in
                        VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                            HStack(spacing: SpatiiHabitQuest.compact) {
                                Image(systemName: simbol(intrare.rezultat))
                                    .foregroundStyle(culoare(intrare.rezultat))
                                Text(intrare.nume ?? "Obicei cu detalii istorice indisponibile")
                                    .font(TipografieHabitQuest.secundar)
                                    .foregroundStyle(culori.textPrincipal)
                                Spacer(minLength: 0)
                                Text(titlu(intrare.rezultat))
                                    .font(TipografieHabitQuest.detaliu)
                                    .foregroundStyle(culoare(intrare.rezultat))
                            }
                            if let rezultatSaptamanal = intrare.rezultatSaptamanal {
                                Text("Obiectivul săptămânal: \(titlu(rezultatSaptamanal))")
                                    .font(TipografieHabitQuest.detaliu)
                                    .foregroundStyle(culoare(rezultatSaptamanal))
                            }
                        }
                    }
                    if instantaneuSelectat.intrari.isEmpty {
                        stareNecunoscuta
                    }
                    if !instantaneuSelectat.evenimenteRPG.isEmpty {
                        Text("Evenimente de progres păstrate: \(instantaneuSelectat.evenimenteRPG.count)")
                            .font(TipografieHabitQuest.detaliu)
                            .foregroundStyle(culori.textSecundar)
                    }
                }
            } else {
                stareNecunoscuta
            }
        }
    }

    private var stareNecunoscuta: some View {
        Label("Nu există un rezultat înregistrat pentru această zi.", systemImage: "questionmark.circle")
            .font(TipografieHabitQuest.secundar)
            .foregroundStyle(culori.textSecundar)
            .accessibilityHint("Ziua rămâne necunoscută; nu este considerată o țintă ratată.")
    }

    private var ramuriViitoare: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
            Text("Trei variante pentru următoarea zi")
                .font(TipografieHabitQuest.secundar.weight(.medium))
                .foregroundStyle(culori.textPrincipal)
            Picker("Scenariu", selection: $ramuraSelectata) {
                ForEach(RamuraJourney.allCases) { ramura in
                    Label(ramura.titlu, systemImage: ramura.simbol).tag(ramura)
                }
            }
            .pickerStyle(.segmented)
            Text(ramuraSelectata.conditie)
                .font(TipografieHabitQuest.detaliu)
                .foregroundStyle(culori.textSecundar)
            if obiectivePlanificate.isEmpty {
                Text("Nu există obiceiuri active pentru această zi.")
                    .font(TipografieHabitQuest.detaliu)
                    .foregroundStyle(culori.textSecundar)
            } else {
                ForEach(obiectivePlanificate.indices, id: \.self) { index in
                    randPrevizualizare(obiectivePlanificate[index], index: index)
                }
            }
            Text("Planul zilnic urmează frecvențele active; obiectivele săptămânale rămân flexibile deoarece zilele sesiunilor nu sunt configurate. Scenariile sunt ipoteze și nu salvează rezultate viitoare.")
                .font(TipografieHabitQuest.detaliu)
                .foregroundStyle(culori.textSecundar)
        }
    }

    private func randPrevizualizare(_ obicei: Obicei, index: Int) -> some View {
        let pozitiveZilnice = obiectivePlanificate.filter {
            $0.tip == .pozitiv && $0.frecventa == .zilnica
        }
        let tintaPartiala = pozitiveZilnice.last?.id
        let rezultat: String
        let reusit: Bool?
        switch ramuraSelectata {
        case .complet:
            if case let .saptamanala(sesiuniTinta) = obicei.frecventa {
                let progres = gestionar.progresSaptamanal(pentru: obicei, la: dataSelectata)
                let sesiuniRamase = max(0, sesiuniTinta - progres)
                rezultat = sesiuniRamase <= 1 ? "Ținta săptămânală atinsă" : "1 din \(sesiuniTinta) sesiuni; \(sesiuniRamase - 1) rămase"
            } else {
                rezultat = obicei.tip == .negativ ? "Evitare confirmată" : "Obiectiv atins"
            }
            reusit = true
        case .partial:
            if obicei.id == tintaPartiala {
                rezultat = "Obiectiv zilnic neîndeplinit"
                reusit = false
            } else if obicei.tip == .negativ {
                rezultat = "Fără înregistrare; rezultat necunoscut"
                reusit = nil
            } else if case .saptamanala = obicei.frecventa {
                rezultat = "Țintă săptămânală în desfășurare"
                reusit = nil
            } else {
                rezultat = "Obiectiv atins"
                reusit = true
            }
        case .revenire:
            rezultat = index == 0 ? "Pas opțional de revenire" : "Rămâne în plan"
            reusit = nil
        }
        return HStack(spacing: SpatiiHabitQuest.compact) {
            Image(systemName: reusit == true ? "checkmark.circle.fill" : reusit == false ? "minus.circle.fill" : "circle.dashed")
                .foregroundStyle(reusit == true ? culori.progres : reusit == false ? culori.avertisment : culori.textSecundar)
            VStack(alignment: .leading, spacing: 2) {
                Text(obicei.nume)
                    .font(TipografieHabitQuest.detaliu.weight(.medium))
                    .foregroundStyle(culori.textPrincipal)
                Text(descriereObiectiv(obicei))
                    .font(TipografieHabitQuest.detaliu)
                    .foregroundStyle(culori.textSecundar)
            }
            Spacer(minLength: 0)
            Text(rezultat)
                .font(TipografieHabitQuest.detaliu)
                .foregroundStyle(reusit == true ? culori.progres : reusit == false ? culori.avertisment : culori.textSecundar)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private func areObiectivNerealizat(pentru zi: Date) -> Bool {
        if zi > azi, calendar.isDate(zi, inSameDayAs: dataSelectata) {
            return ramuraSelectata == .partial
        }
        return gestionar.instantaneu(pentru: zi)?.intrari.contains {
            $0.rezultat == .ratat || $0.rezultat == .abatere || $0.rezultatSaptamanal == .ratat
        } ?? false
    }

    private func deplasareTraseu(pentru zi: Date) -> CGFloat {
        guard let index = zileTraseu.firstIndex(where: { calendar.isDate($0, inSameDayAs: zi) }) else { return 0 }
        return index.isMultiple(of: 2) ? -12 : 12
    }

    private var sefiObiceiuriNegative: some View {
        let obiceiuriNegative = obiceiuriActive.filter { $0.tip == .negativ }
        return Group {
            if !obiceiuriNegative.isEmpty {
                VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
                    Text("Provocări active")
                        .font(TipografieHabitQuest.secundar.weight(.semibold))
                        .foregroundStyle(culori.textPrincipal)
                    ForEach(obiceiuriNegative) { obicei in
                        if let boss = gestionar.boss(pentru: obicei.id) {
                            VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                                HStack {
                                    Label(obicei.nume, systemImage: "bolt.shield.fill")
                                        .font(TipografieHabitQuest.secundar.weight(.medium))
                                        .foregroundStyle(culori.textPrincipal)
                                    Spacer()
                                    Text("\(boss.puncteViata)/\(boss.puncteViataMaxime)")
                                        .font(TipografieHabitQuest.detaliu.monospacedDigit())
                                        .foregroundStyle(culori.textSecundar)
                                }
                                ProgressView(value: Double(boss.puncteViata), total: Double(boss.puncteViataMaxime))
                                    .tint(culori.actiune)
                                Text(boss.puncteViata == 0 ? "Provocare depășită; progresul rămâne păstrat." : "Evitarea produce progres. O abatere confirmată îi redă energie.")
                                    .font(TipografieHabitQuest.detaliu)
                                    .foregroundStyle(culori.textSecundar)
                            }
                            .padding(SpatiiHabitQuest.normal)
                            .background(culori.suprafataAlternativa, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
                .padding(.top, SpatiiHabitQuest.compact)
            }
        }
    }

    private var titluZileiSelectate: String {
        if calendar.isDate(dataSelectata, inSameDayAs: azi) { return "Prezent interactiv" }
        if dataSelectata > azi { return "Zi viitoare · doar previzualizare" }
        return instantaneuSelectat == nil ? "Istoric necunoscut" : "Rezultate înregistrate"
    }

    private func selecteazaZi(_ zi: Date) {
        let actiune = { dataSelectata = calendar.startOfDay(for: zi) }
        if animatiiActive && !reduceMiscarea {
            withAnimation(.easeInOut(duration: 0.18), actiune)
        } else {
            actiune()
        }
    }

    private func comutaCompletarea(_ obicei: Obicei) {
        let salvat = gestionar.seteazaCompletarea(
            pentru: obicei.id,
            esteCompletat: !gestionar.esteCompletatAstazi(obicei.id)
        )
        if !salvat {
            mesajEroare = gestionar.mesajEroare ?? "Completarea nu a putut fi salvată."
            return
        }
        FeedbackHabitQuest.reda(.succes, activ: vibratiiActive)
    }

    private func inregistreaza(_ rezultat: RezultatObiceiZi, pentru obicei: Obicei) {
        guard gestionar.marcheazaRezultat(rezultat, pentru: obicei.id) else {
            mesajEroare = gestionar.mesajEroare ?? "Rezultatul zilei nu a putut fi salvat."
            return
        }
        FeedbackHabitQuest.reda(rezultat == .abatere ? .selectie : .succes, activ: vibratiiActive)
    }

    private func etichetaZi(_ zi: Date) -> String {
        let ziText = zi.formatted(Date.FormatStyle(locale: Locale(identifier: "ro_RO")).weekday(.wide).day().month(.wide))
        if calendar.isDate(zi, inSameDayAs: azi) { return "Astăzi, \(ziText)" }
        return "\(ziText), \(descriereStare(pentru: zi))"
    }

    private func descriereStare(pentru zi: Date) -> String {
        if calendar.isDate(zi, inSameDayAs: azi) { return "prezent interactiv" }
        if zi > azi { return "previzualizare viitoare" }
        return gestionar.instantaneu(pentru: zi) == nil ? "istoric necunoscut" : "rezultate înregistrate"
    }

    private func simbol(_ rezultat: RezultatObiceiZi) -> String {
        switch rezultat {
        case .completat, .evitat: "checkmark.circle.fill"
        case .ratat, .abatere: "minus.circle"
        case .pauza: "pause.circle"
        case .inAsteptare, .necunoscut: "questionmark.circle"
        }
    }

    private func culoare(_ rezultat: RezultatObiceiZi) -> Color {
        switch rezultat {
        case .completat, .evitat: culori.progres
        case .ratat, .abatere: culori.avertisment
        case .inAsteptare, .necunoscut, .pauza: culori.textSecundar
        }
    }

    private func titlu(_ rezultat: RezultatObiceiZi) -> String {
        switch rezultat {
        case .completat: "Completat"
        case .ratat: "Ratat"
        case .evitat: "Evitata"
        case .abatere: "Abatere"
        case .pauza: "Pauză"
        case .inAsteptare: "În așteptare"
        case .necunoscut: "Necunoscut"
        }
    }
}
