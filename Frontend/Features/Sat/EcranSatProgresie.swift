import MotorObiceiuri
import SwiftUI

struct EcranSatProgresie: View {
    let gestionar: GestionarObiceiuri
    let esteActiv: Bool

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @Environment(\.scenePhase) private var fazaAplicatie
    @AppStorage("animatiiActive") private var animatiiActive = true
    @State private var obiceiSelectat: UUID?
    @State private var scala: CGFloat = 1
    @State private var scalaLaInceputulGestului: CGFloat = 1
    @State private var deplasare = CGSize.zero
    @State private var deplasareLaInceputulGestului = CGSize.zero
    @State private var gestDePanActiv = false
    @State private var gestDeZoomActiv = false
    @State private var scena3DGata = false
    @State private var regiuneSat: RegiuneSat = .pajiste
    @State private var resetareCamera = 0

    private var obiceiuri: [Obicei] {
        gestionar.obiceiuriActive.filter { $0.tip == .pozitiv }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.normal) {
            antet
            insula
        }
        .padding(.horizontal, SpatiiHabitQuest.margineEcran)
        .padding(.top, SpatiiHabitQuest.sectiune)
        .padding(.bottom, SpatiiHabitQuest.normal)
        .frame(maxWidth: 700, maxHeight: .infinity, alignment: .top)
        .frame(maxWidth: .infinity)
        .background(culori.fundalPrincipal.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: Binding(
            get: { obiceiSelectat != nil },
            set: { if !$0 { obiceiSelectat = nil } }
        )) {
            if let obicei = obiceiuri.first(where: { $0.id == obiceiSelectat }),
               let progres = gestionar.progres(pentru: obicei.id) {
                detalii(obicei, progres: progres)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    private var antet: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                Text("Sat")
                    .font(TipografieHabitQuest.titlu)
                    .foregroundStyle(culori.textPrincipal)
                    .accessibilityAddTraits(.isHeader)
                Text("Fiecare obicei bun își lasă urma în lume.")
                    .font(TipografieHabitQuest.secundar)
                    .foregroundStyle(culori.textSecundar)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: SpatiiHabitQuest.mic) {
                Text("\(obiceiuri.count) \(obiceiuri.count == 1 ? "clădire" : "clădiri")")
                    .font(TipografieHabitQuest.detaliu.weight(.semibold))
                    .foregroundStyle(culori.textSecundar)
                    .fixedSize()
                #if DEBUG
                Menu {
                    Picker("Regiune prototip", selection: $regiuneSat) {
                        ForEach(RegiuneSat.allCases) { regiune in
                            Text(regiune.nume).tag(regiune)
                        }
                    }
                } label: {
                    Label(regiuneSat.nume, systemImage: "map")
                        .font(TipografieHabitQuest.detaliu)
                        .foregroundStyle(culori.actiune)
                }
                .accessibilityLabel("Schimbă regiunea prototipului")
                #endif
            }
        }
    }

    private var configuratieScena: ConfiguratieScenaLume3D {
        ConfiguratieScenaLume3D(
            mod: .sat,
            cladiri: ConstructorLume3D.cladiri(din: gestionar.stare, la: Date()),
            noduri: [],
            dataSelectata: Calendar.autoupdatingCurrent.startOfDay(for: Date()),
            personaj: Personaj(),
            paleta: PaletaScenaLume3D(culori: culori),
            regiuneSat: regiuneSat,
            idConstructieSelectata: obiceiSelectat
        )
    }

    private var insula: some View {
        GeometryReader { geometrie in
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(culori.suprafataSecundara)

                insulaFallback
                    .frame(width: geometrie.size.width, height: geometrie.size.height)
                    .opacity(scena3DGata ? 0 : 1)
                    .allowsHitTesting(!scena3DGata)

                ScenaLumeRealityKit(
                    configuratie: configuratieScena,
                    resetareCamera: resetareCamera,
                    esteActiva: esteActiv && fazaAplicatie == .active,
                    animatiiActive: animatiiActive && !reduceMiscarea,
                    selecteazaObicei: { obiceiSelectat = $0 },
                    onSceneReady: { scena3DGata = true }
                )
                .frame(width: geometrie.size.width, height: geometrie.size.height)
                .opacity(scena3DGata ? 1 : 0)
                .accessibilityLabel("Satul construit pe țestoasă. Atinge o clădire pentru detalii.")

                Button {
                    resetareCamera += 1
                    scala = 1
                    deplasare = .zero
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: SpatiiHabitQuest.zonaInteractivaMinima, height: SpatiiHabitQuest.zonaInteractivaMinima)
                        .background(.regularMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .padding(SpatiiHabitQuest.normal)
                .accessibilityLabel("Încadrează satul")

                if obiceiuri.isEmpty {
                    Label("Țestoasa așteaptă primul obicei", systemImage: "leaf")
                        .font(TipografieHabitQuest.detaliu.weight(.medium))
                        .padding(.horizontal, SpatiiHabitQuest.normal)
                        .padding(.vertical, SpatiiHabitQuest.compact)
                        .background(.regularMaterial, in: Capsule())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(SpatiiHabitQuest.normal)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .accessibilityElement(children: .contain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .frame(minHeight: 430)
    }

    private var insulaFallback: some View {
        GeometryReader { geometrie in
            let amprentaInsulei = min(CGFloat(1.3), 0.72 + CGFloat(obiceiuri.count) * 0.045)
            let cameraAutomata = max(CGFloat(0.72), 1 - CGFloat(max(0, obiceiuri.count - 6)) * 0.025
            )
            let latimeEticheta = min(116, geometrie.size.width * 0.30)
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(culori.suprafataSecundara)

                ForEach(0..<3) { index in
                    FormaInsula()
                        .fill(index == 0 ? culori.progres.opacity(0.22) : culori.suprafataAlternativa)
                        .frame(
                            width: geometrie.size.width * (amprentaInsulei - CGFloat(index) * 0.09),
                            height: geometrie.size.height * (0.62 + amprentaInsulei * 0.12 - CGFloat(index) * 0.06)
                        )
                        .offset(x: CGFloat(index) * 4, y: CGFloat(index) * 7)
                }

                DrumInsula(pozitii: obiceiuri.map {
                    pozitieCladireAfisata($0.id)
                })
                    .stroke(culori.suprafataSecundara, style: StrokeStyle(lineWidth: 12, lineCap: .round, lineJoin: .round))
                    .padding(geometrie.size.width * 0.08)

                ForEach(obiceiuri) { obicei in
                    let pozitie = pozitieCladireAfisata(obicei.id)
                    Button {
                        obiceiSelectat = obicei.id
                    } label: {
                        cladire(obicei, latimeEticheta: latimeEticheta)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(etichetaAccesibilitate(pentru: obicei))
                    .accessibilityHint("Deschide progresul clădirii asociate obiceiului.")
                    .position(
                        x: geometrie.size.width * pozitie.x,
                        y: geometrie.size.height * pozitie.y
                    )
                }
            }
            .scaleEffect(scala * cameraAutomata)
            .offset(deplasare)
            .frame(width: geometrie.size.width, height: geometrie.size.height)
            .clipped()
            .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { valoare in
                        if !gestDePanActiv {
                            deplasareLaInceputulGestului = deplasare
                            gestDePanActiv = true
                        }
                        deplasare = CGSize(
                            width: deplasareLaInceputulGestului.width + valoare.translation.width,
                            height: deplasareLaInceputulGestului.height + valoare.translation.height
                        )
                    }
                    .onEnded { _ in gestDePanActiv = false }
            )
            .simultaneousGesture(
                MagnifyGesture()
                    .onChanged { valoare in
                        if !gestDeZoomActiv {
                            scalaLaInceputulGestului = scala
                            gestDeZoomActiv = true
                        }
                        scala = min(1.7, max(0.85, scalaLaInceputulGestului * valoare.magnification))
                    }
                    .onEnded { _ in gestDeZoomActiv = false }
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) {
            Button {
                if animatiiActive && !reduceMiscarea {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        scala = 1
                        deplasare = .zero
                        scalaLaInceputulGestului = 1
                        deplasareLaInceputulGestului = .zero
                    }
                } else {
                    scala = 1
                    deplasare = .zero
                    scalaLaInceputulGestului = 1
                    deplasareLaInceputulGestului = .zero
                }
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: SpatiiHabitQuest.zonaInteractivaMinima, height: SpatiiHabitQuest.zonaInteractivaMinima)
                    .background(culori.suprafataSecundara, in: Circle())
            }
            .buttonStyle(.plain)
            .padding(SpatiiHabitQuest.normal)
            .accessibilityLabel("Încadrează insula")
        }
        .overlay {
            if obiceiuri.isEmpty {
                ContentUnavailableView(
                    "Insula așteaptă primul obicei",
                    systemImage: "house.lodge",
                    description: Text("Creează un obicei pozitiv pentru a începe construcția.")
                )
                .padding(.horizontal, SpatiiHabitQuest.sectiune)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Insulă cu clădiri asociate obiceiurilor pozitive")
    }

    private func cladire(_ obicei: Obicei, latimeEticheta: CGFloat) -> some View {
        let progres = gestionar.progres(pentru: obicei.id)
        let nivel = progres?.nivelCladire ?? 0
        return VStack(spacing: SpatiiHabitQuest.mic) {
            CladireSat(
                tip: gestionar.stare.pozitiiCladiri.first { $0.obiceiID == obicei.id }?.tipCladire ?? .locuinta,
                nivel: nivel
            )
            Text(obicei.nume)
                .font(TipografieHabitQuest.detaliu.weight(.medium))
                .foregroundStyle(culori.textPrincipal)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .truncationMode(.tail)
                .padding(.horizontal, SpatiiHabitQuest.compact)
                .padding(.vertical, SpatiiHabitQuest.mic)
                .frame(width: latimeEticheta)
                .background(culori.suprafataSecundara, in: Capsule())
        }
        .contentShape(Rectangle())
    }

    private func pozitieCladireAfisata(_ obiceiID: UUID) -> CGPoint {
        let pozitieSalvata = gestionar.pozitieCladire(pentru: obiceiID)
        let dispersie = min(1.5, 1 + CGFloat(max(0, obiceiuri.count - 4)) * 0.07)
        let x = min(0.84, max(0.16, 0.5 + (pozitieSalvata.x - 0.5) * dispersie))
        let y = min(0.83, max(0.17, 0.5 + (pozitieSalvata.y - 0.5) * dispersie))
        return CGPoint(x: x, y: y)
    }

    private func detalii(_ obicei: Obicei, progres: ProgresObicei) -> some View {
        NavigationStack {
            Form {
                Section("Obicei") {
                    LabeledContent("Tip", value: "Pozitiv")
                    LabeledContent("Obiectiv", value: descriereObiectiv(obicei))
                }
                Section("Evoluție") {
                    LabeledContent("Reușite cumulate", value: "\(progres.progresCurent)")
                    LabeledContent("Serie curentă", value: "\(progres.serieCurenta)")
                    LabeledContent("Consecvență înregistrată", value: progres.consecventaInregistrata.formatted(.percent.precision(.fractionLength(0))))
                    LabeledContent("Nivel atins", value: titluNivel(progres.nivelAtins))
                    LabeledContent("Starea clădirii", value: titluNivel(progres.nivelCladire))
                    LabeledContent("Întreținere", value: titluIntretinere(progres.nivelIntretinere))
                    if let prag = progres.pragUrmator {
                        LabeledContent("Pragul următor", value: "\(prag) reușite")
                    }
                }
                Section("Istoric recent") {
                    let instantaneeRecente = gestionar.stare.instantaneeZilnice
                        .filter { instantaneu in instantaneu.intrari.contains { $0.obiceiID == obicei.id } }
                        .sorted { ($0.zi.data(in: Calendar.autoupdatingCurrent) ?? .distantPast) > ($1.zi.data(in: Calendar.autoupdatingCurrent) ?? .distantPast) }
                        .prefix(7)
                    if instantaneeRecente.isEmpty {
                        Text("Istoricul începe odată cu prima înregistrare.")
                            .foregroundStyle(culori.textSecundar)
                    } else {
                        ForEach(Array(instantaneeRecente), id: \.id) { instantaneu in
                            if let intrare = instantaneu.intrari.first(where: { $0.obiceiID == obicei.id }) {
                                LabeledContent(
                                    instantaneu.zi.data(in: Calendar.autoupdatingCurrent)?.formatted(date: .abbreviated, time: .omitted) ?? "Dată necunoscută",
                                    value: titluRezultat(intrare.rezultat)
                                )
                            }
                        }
                    }
                }
                Section {
                    Text("Completările istorice sunt păstrate. Obiectivele editate nu rescriu snapshot-urile vechi.")
                        .font(TipografieHabitQuest.detaliu)
                        .foregroundStyle(culori.textSecundar)
                }
                Section {
                    NavigationLink("Detalii și gestionare obicei") {
                        EcranDetaliiObicei(gestionar: gestionar, obiceiID: obicei.id)
                    }
                }
            }
            .fundalListaHabitQuest()
            .navigationTitle(obicei.nume)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gata") { obiceiSelectat = nil }
                }
            }
        }
    }

    private func titluNivel(_ nivel: Int) -> String {
        switch nivel {
        case 0: "Ruine"
        case 1: "Adăpost"
        case 2: "Căsuță"
        case 3: "Locuință"
        case 4: "Atelier"
        case 5: "Casă mare"
        default: "Construcție măiestrită"
        }
    }

    private func titluIntretinere(_ nivel: Int) -> String {
        switch nivel {
        case 0: "Necesită reconstrucție"
        case 1: "Fragilă"
        case 2: "Necesită grijă"
        default: "Stabilă"
        }
    }

    private func titluRezultat(_ rezultat: RezultatObiceiZi) -> String {
        switch rezultat {
        case .completat: "Completat"
        case .evitat: "Evitare confirmată"
        case .abatere: "Abatere confirmată"
        case .ratat: "Ratat"
        case .pauza: "Pauză"
        case .necunoscut: "Necunoscut"
        case .inAsteptare: "În așteptare"
        }
    }

    private func etichetaAccesibilitate(pentru obicei: Obicei) -> String {
        let nivel = gestionar.progres(pentru: obicei.id)?.nivelCladire ?? 0
        return "\(obicei.nume), \(titluNivel(nivel)). Atinge pentru detalii."
    }
}

private struct CladireSat: View {
    let tip: TipCladireObicei
    let nivel: Int

    @Environment(\.culoriHabitQuest) private var culori

    var body: some View {
        Canvas { context, size in
            let culoare = nivel == 0 ? culori.textSecundar : culori.actiune
            let accent = nivel == 0 ? culori.textPrincipal.opacity(0.42) : culori.progres
            let fundal = culori.suprafataSecundara
            let corp = CGRect(x: 12, y: 22, width: 44, height: 34)
            let baza = CGRect(x: 8, y: 53, width: 52, height: 5)
            context.fill(Path(ellipseIn: CGRect(x: 5, y: 55, width: 58, height: 8)), with: .color(culori.textPrincipal.opacity(0.12)))
            context.fill(Path(roundedRect: baza, cornerRadius: 2), with: .color(accent))

            switch tip {
            case .biblioteca:
                context.fill(Path(roundedRect: corp, cornerRadius: 3), with: .color(fundal))
                context.fill(Path(roundedRect: CGRect(x: 9, y: 16, width: 50, height: 8), cornerRadius: 2), with: .color(culoare))
                for index in 0..<3 {
                    let raft = CGRect(x: 16 + index * 12, y: 29, width: 8, height: 23)
                    context.fill(Path(roundedRect: raft, cornerRadius: 1), with: .color(accent.opacity(0.8)))
                }
                context.fill(Path(roundedRect: CGRect(x: 12, y: 39, width: 44, height: 3), cornerRadius: 1), with: .color(culoare))
            case .arena:
                context.fill(Path(ellipseIn: CGRect(x: 10, y: 46, width: 48, height: 9)), with: .color(culoare))
                context.fill(Path(roundedRect: CGRect(x: 14, y: 25, width: 40, height: 24), cornerRadius: 2), with: .color(fundal))
                for index in 0..<4 {
                    let coloana = CGRect(x: CGFloat(16 + index * 10), y: 25, width: 5, height: 23)
                    context.fill(Path(roundedRect: coloana, cornerRadius: 2), with: .color(accent))
                }
                context.fill(Path(roundedRect: CGRect(x: 11, y: 20, width: 46, height: 6), cornerRadius: 2), with: .color(culoare))
            case .fantana:
                context.fill(Path(roundedRect: CGRect(x: 28, y: 26, width: 12, height: 27), cornerRadius: 4), with: .color(accent))
                context.fill(Path(ellipseIn: CGRect(x: 11, y: 42, width: 46, height: 10)), with: .color(culoare))
                context.fill(Path(ellipseIn: CGRect(x: 16, y: 39, width: 36, height: 8)), with: .color(fundal))
                context.fill(Path(ellipseIn: CGRect(x: 19, y: 22, width: 30, height: 8)), with: .color(culoare))
                context.fill(Path(ellipseIn: CGRect(x: 22, y: 21, width: 24, height: 5)), with: .color(fundal))
                for x in [24.0, 34.0, 44.0] {
                    context.fill(Path(ellipseIn: CGRect(x: x, y: 10, width: 4, height: 9)), with: .color(accent))
                }
            case .sanctuar:
                context.fill(Path(roundedRect: CGRect(x: 13, y: 29, width: 42, height: 25), cornerRadius: 3), with: .color(fundal))
                context.fill(Path(ellipseIn: CGRect(x: 19, y: 12, width: 30, height: 26)), with: .color(culoare))
                context.fill(Path(roundedRect: CGRect(x: 26, y: 35, width: 16, height: 19), cornerRadius: 8), with: .color(accent))
                context.fill(Path(roundedRect: CGRect(x: 9, y: 27, width: 50, height: 6), cornerRadius: 2), with: .color(culoare))
            case .atelier:
                context.fill(Path(roundedRect: corp, cornerRadius: 2), with: .color(fundal))
                var acoperis = Path()
                acoperis.move(to: CGPoint(x: 10, y: 24))
                acoperis.addLines([
                    CGPoint(x: 10, y: 16), CGPoint(x: 22, y: 16), CGPoint(x: 22, y: 11),
                    CGPoint(x: 34, y: 11), CGPoint(x: 34, y: 16), CGPoint(x: 46, y: 16),
                    CGPoint(x: 46, y: 12), CGPoint(x: 58, y: 12), CGPoint(x: 58, y: 24)
                ])
                acoperis.closeSubpath()
                context.fill(acoperis, with: .color(culoare))
                for index in 0..<3 {
                    context.fill(Path(roundedRect: CGRect(x: CGFloat(17 + index * 12), y: 32, width: 7, height: 11), cornerRadius: 2), with: .color(accent))
                }
                context.fill(Path(roundedRect: CGRect(x: 30, y: 43, width: 9, height: 11), cornerRadius: 3), with: .color(culoare.opacity(0.75)))
            case .locuinta:
                context.fill(Path(roundedRect: corp, cornerRadius: 3), with: .color(fundal))
                var acoperis = Path()
                acoperis.move(to: CGPoint(x: 8, y: 26))
                acoperis.addLine(to: CGPoint(x: 34, y: 8))
                acoperis.addLine(to: CGPoint(x: 60, y: 26))
                acoperis.closeSubpath()
                context.fill(acoperis, with: .color(culoare))
                context.fill(Path(roundedRect: CGRect(x: 18, y: 31, width: 8, height: 8), cornerRadius: 2), with: .color(accent))
                context.fill(Path(roundedRect: CGRect(x: 42, y: 31, width: 8, height: 8), cornerRadius: 2), with: .color(accent))
                context.fill(Path(roundedRect: CGRect(x: 29, y: 40, width: 10, height: 15), cornerRadius: 4), with: .color(culoare.opacity(0.75)))
            }

            if nivel == 0 {
                var fisura = Path()
                fisura.move(to: CGPoint(x: size.width * 0.47, y: 26))
                fisura.addLine(to: CGPoint(x: size.width * 0.42, y: 36))
                fisura.addLine(to: CGPoint(x: size.width * 0.51, y: 41))
                context.stroke(fisura, with: .color(culori.textPrincipal.opacity(0.55)), lineWidth: 1.5)
                context.stroke(Path(roundedRect: CGRect(x: 8, y: 8, width: 52, height: 48), cornerRadius: 3), with: .color(culoare.opacity(0.35)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
        .frame(width: 68, height: 62)
        .accessibilityHidden(true)
    }
}

private struct FormaInsula: Shape {
    func path(in rect: CGRect) -> Path {
        let puncte: [CGPoint] = [
            CGPoint(x: 0.50, y: 0.02), CGPoint(x: 0.72, y: 0.10),
            CGPoint(x: 0.95, y: 0.28), CGPoint(x: 0.92, y: 0.54),
            CGPoint(x: 0.80, y: 0.82), CGPoint(x: 0.58, y: 0.96),
            CGPoint(x: 0.34, y: 0.91), CGPoint(x: 0.12, y: 0.77),
            CGPoint(x: 0.04, y: 0.51), CGPoint(x: 0.14, y: 0.23)
        ]
        var path = Path()
        path.addLines(puncte.map { CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height) })
        path.closeSubpath()
        return path
    }
}

private struct DrumInsula: Shape {
    let pozitii: [CGPoint]

    func path(in rect: CGRect) -> Path {
        guard !pozitii.isEmpty else { return Path() }
        let puncte = pozitii.map { CGPoint(x: $0.x * rect.width, y: $0.y * rect.height) }
        var path = Path()
        path.move(to: puncte[0])
        for punct in puncte.dropFirst() {
            let curent = path.currentPoint ?? punct
            path.addQuadCurve(
                to: punct,
                control: CGPoint(x: (curent.x + punct.x) / 2 + 10, y: (curent.y + punct.y) / 2)
            )
        }
        return path
    }
}
