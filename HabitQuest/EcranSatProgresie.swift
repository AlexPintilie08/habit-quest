import MotorObiceiuri
import SwiftUI

private enum PanouSat: Identifiable {
    case gestionare
    case obicei(UUID)
    case cladire(CladireSat)

    var id: String {
        switch self {
        case .gestionare: "gestionare"
        case let .obicei(id): "obicei-\(id.uuidString)"
        case let .cladire(cladire): "cladire-\(cladire.id)"
        }
    }
}

struct EcranSatProgresie: View {
    let progresie: MotorProgresie
    let gestionar: GestionarObiceiuri
    let personaj: Personaj

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("animatiiActive") private var animatiiActive = true
    @State private var panou: PanouSat?
    @State private var obiceiSelectat: UUID?
    @State private var resetareCamera = 0

    private var ziuaCurenta: Date { Calendar.autoupdatingCurrent.startOfDay(for: Date()) }

    private var cladiri: [CladireLume3D] {
        ConstructorLume3D.cladiri(din: gestionar.stare, la: ziuaCurenta)
    }

    private var configuratie: ConfiguratieScenaLume3D {
        ConfiguratieScenaLume3D(
            mod: .sat,
            cladiri: cladiri,
            noduri: [],
            dataSelectata: ziuaCurenta,
            personaj: personaj,
            paleta: PaletaScenaLume3D(culori: culori),
            idConstructieSelectata: obiceiSelectat
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SpatiiHabitQuest.sectiune) {
                antet
                RandResurseProgresie(resurse: progresie.raport.resurse)
                ScenaLumeRealityKit(
                    configuratie: configuratie,
                    resetareCamera: resetareCamera,
                    selecteazaObicei: selecteazaObicei
                )
                .frame(height: 460)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .accessibilityLabel("Sat tridimensional. Rotește cu un deget și apropie cu două degete.")
                controaleScena

                if cladiri.isEmpty {
                    ContentUnavailableView(
                        "Satul este pregătit",
                        systemImage: "house.lodge",
                        description: Text("Creează un obicei pozitiv pentru a ridica prima construcție.")
                    )
                } else {
                    progresObiceiuri
                }

                Button {
                    panou = .gestionare
                } label: {
                    Label("Edificii și activitate", systemImage: "building.2.crop.circle")
                        .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)

                Text("Insula se extinde odată cu obiceiurile tale. Atinge o construcție pentru detalii.")
                    .font(TipografieHabitQuest.detaliu)
                    .foregroundStyle(culori.textSecundar)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, SpatiiHabitQuest.margineEcran)
            .padding(.vertical, SpatiiHabitQuest.sectiune)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .background(culori.fundalPrincipal.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $panou) { destinatie in
            switch destinatie {
            case .gestionare:
                PanouGestionareSat(progresie: progresie) { cladire in
                    panou = .cladire(cladire)
                }
            case let .obicei(id):
                if let obicei = gestionar.stare.obiceiuri.first(where: { $0.id == id }) {
                    PanouObiceiSat(
                        obicei: obicei,
                        cladire: cladiri.first(where: { $0.id == id })
                    )
                }
            case let .cladire(cladire):
                PanouCladireProgresie(cladire: cladire, progresie: progresie)
            }
        }
    }

    private var antet: some View {
        HStack(alignment: .center, spacing: SpatiiHabitQuest.normal) {
            VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                Text("Sat")
                    .font(TipografieHabitQuest.titlu)
                    .foregroundStyle(culori.textPrincipal)
                    .accessibilityAddTraits(.isHeader)
                Text("Construcțiile cresc odată cu țintele săptămânale.")
                    .font(TipografieHabitQuest.secundar)
                    .foregroundStyle(culori.textSecundar)
            }
            Spacer(minLength: 0)
            Text("\(cladiri.count) \(cladiri.count == 1 ? "obicei" : "obiceiuri")")
                .font(TipografieHabitQuest.detaliu.weight(.semibold))
                .foregroundStyle(culori.actiune)
                .fixedSize()
        }
    }

    private var controaleScena: some View {
        HStack(spacing: SpatiiHabitQuest.normal) {
            Label("Rotire și zoom", systemImage: "hand.draw")
                .font(TipografieHabitQuest.detaliu)
                .foregroundStyle(culori.textSecundar)
            Spacer()
            Button {
                if animatiiActive && !reduceMiscarea {
                    withAnimation(.easeInOut(duration: 0.2)) { resetareCamera += 1 }
                } else {
                    resetareCamera += 1
                }
            } label: {
                Label("Încadrează satul", systemImage: "arrow.up.left.and.arrow.down.right")
                    .font(TipografieHabitQuest.detaliu.weight(.medium))
                    .frame(minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Centrează camera și arată toate clădirile.")
        }
    }

    private var progresObiceiuri: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
            Text("Construcții")
                .font(TipografieHabitQuest.accent)
                .foregroundStyle(culori.textPrincipal)
                .accessibilityAddTraits(.isHeader)
            ForEach(cladiri) { cladire in
                Button {
                    obiceiSelectat = cladire.id
                    panou = .obicei(cladire.id)
                } label: {
                    HStack(spacing: SpatiiHabitQuest.normal) {
                        Image(systemName: cladire.nivel == 0 ? "hammer" : "house.fill")
                            .font(TipografieHabitQuest.accent)
                            .foregroundStyle(cladire.nivel == 0 ? culori.textSecundar : culori.actiune)
                            .frame(width: 34)
                        VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                            Text(cladire.nume)
                                .font(TipografieHabitQuest.secundar.weight(.semibold))
                                .foregroundStyle(culori.textPrincipal)
                            ProgressView(value: cladire.progresSaptamanal)
                                .tint(cladire.nivel == 0 ? culori.textSecundar : culori.progres)
                            Text("\(cladire.completariSaptamana) din \(cladire.obiectivSaptamana) completări săptămâna aceasta")
                                .font(TipografieHabitQuest.detaliu)
                                .foregroundStyle(culori.textSecundar)
                        }
                        Spacer(minLength: 0)
                        Text(cladire.nivel == 0 ? "Dărăpănată" : "Nivel \(cladire.nivel)")
                            .font(TipografieHabitQuest.detaliu.weight(.medium))
                            .foregroundStyle(cladire.nivel == 0 ? culori.textSecundar : culori.progres)
                    }
                    .padding(SpatiiHabitQuest.normal)
                    .background(culori.suprafataSecundara, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(cladire.nume), \(cladire.completariSaptamana) din \(cladire.obiectivSaptamana), \(cladire.nivel == 0 ? "dărăpănată" : "nivelul \(cladire.nivel)")")
            }
        }
    }

    private func selecteazaObicei(_ id: UUID) {
        obiceiSelectat = id
        panou = .obicei(id)
    }
}

private struct RandResurseProgresie: View {
    let resurse: ResurseProgresie

    @Environment(\.culoriHabitQuest) private var culori

    var body: some View {
        ViewThatFits(in: .horizontal) {
            rand(spacing: SpatiiHabitQuest.sectiune)
            rand(spacing: SpatiiHabitQuest.compact)
        }
        .padding(.vertical, SpatiiHabitQuest.normal)
        .padding(.horizontal, SpatiiHabitQuest.compact)
        .background(culori.suprafataSecundara, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Resursele satului")
    }

    private func rand(spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            resursa(resurse.aur, titlu: "Aur", simbol: "circle.hexagongrid.fill")
            resursa(resurse.lemn, titlu: "Lemn", simbol: "tree.fill")
            resursa(resurse.piatra, titlu: "Piatră", simbol: "square.stack.3d.up.fill")
            resursa(resurse.cristale, titlu: "Cristale", simbol: "diamond.fill")
        }
        .frame(maxWidth: .infinity)
    }

    private func resursa(_ numar: Int, titlu: String, simbol: String) -> some View {
        VStack(spacing: SpatiiHabitQuest.mic) {
            Label("\(numar)", systemImage: simbol)
                .font(TipografieHabitQuest.accent.monospacedDigit())
                .foregroundStyle(culori.textPrincipal)
            Text(titlu)
                .font(TipografieHabitQuest.detaliu)
                .foregroundStyle(culori.textSecundar)
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel("\(titlu): \(numar)")
    }
}

private struct PanouGestionareSat: View {
    let progresie: MotorProgresie
    let selecteazaCladire: (CladireSat) -> Void

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.dismiss) private var inchide

    var body: some View {
        NavigationStack {
            List {
                Section("Edificii") {
                    ForEach(progresie.cladiri) { stare in
                        Button {
                            selecteazaCladire(stare.cladire)
                        } label: {
                            HStack {
                                Label(stare.cladire.titlu, systemImage: stare.cladire.simbol)
                                Spacer()
                                Text(stare.nivel == 0 ? "Neconstruită" : "Nivel \(stare.nivel)")
                                    .foregroundStyle(culori.textSecundar)
                            }
                        }
                        .foregroundStyle(culori.textPrincipal)
                    }
                }
                Section {
                    ListaTranzactiiProgresie(tranzactii: progresie.tranzactii)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                } header: {
                    Text("Activitate economică")
                }
            }
            .scrollContentBackground(.hidden)
            .background(culori.fundalPrincipal)
            .navigationTitle("Satul tău")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gata") { inchide() }
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }
}

private struct PanouObiceiSat: View {
    let obicei: Obicei
    let cladire: CladireLume3D?

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.dismiss) private var inchide

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: SpatiiHabitQuest.sectiune) {
                Label(cladire?.nume ?? obicei.nume, systemImage: cladire?.nivel == 0 ? "hammer" : "house.fill")
                    .font(TipografieHabitQuest.subtitlu)
                    .foregroundStyle(culori.textPrincipal)
                if let cladire {
                    LabeledContent("Stare", value: cladire.nivel == 0 ? "Dărăpănată" : "Nivel \(cladire.nivel)")
                    LabeledContent("Progres săptămânal", value: "\(cladire.completariSaptamana) din \(cladire.obiectivSaptamana)")
                    ProgressView(value: cladire.progresSaptamanal)
                        .tint(culori.progres)
                }
                LabeledContent("Obiectiv", value: "\(obicei.obiectiv) \(obicei.unitate.denumire(pentru: obicei.obiectiv))")
                if let categorie = obicei.categorie {
                    LabeledContent("Categorie", value: categorie.titlu)
                }
                Spacer(minLength: 0)
            }
            .padding(SpatiiHabitQuest.margineEcran)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(culori.fundalPrincipal)
            .navigationTitle("Obicei")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gata") { inchide() }
                }
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
    }
}

private struct PanouCladireProgresie: View {
    let cladire: CladireSat
    let progresie: MotorProgresie

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.dismiss) private var inchide
    @AppStorage("vibratiiActive") private var vibratiiActive = true
    @State private var eroareAfisata = false

    private var stareCladire: StareCladireProgresie? {
        progresie.cladiri.first { $0.cladire == cladire }
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: SpatiiHabitQuest.sectiune) {
                Label(cladire.titlu, systemImage: cladire.simbol)
                    .font(TipografieHabitQuest.subtitlu)
                    .foregroundStyle(culori.textPrincipal)
                Text(cladire.descriere)
                    .font(TipografieHabitQuest.corp)
                    .foregroundStyle(culori.textSecundar)

                if let stareCladire {
                    LabeledContent("Nivel", value: stareCladire.nivel == 0 ? "Neconstruită" : "\(stareCladire.nivel) din 3")
                    if let cost = stareCladire.costUrmator {
                        LabeledContent("Cost", value: "\(cost.aur) aur · \(cost.lemn) lemn · \(cost.piatra) piatră · \(cost.cristale) cristale")
                    } else {
                        Label("Nivel maxim", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(culori.progres)
                    }
                    Button(stareCladire.nivel == 0 ? "Construiește" : "Îmbunătățește") {
                        if progresie.imbunatateste(cladire) {
                            FeedbackHabitQuest.reda(.succes, activ: vibratiiActive)
                            inchide()
                        } else {
                            eroareAfisata = true
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(culori.actiune)
                    .disabled(stareCladire.costUrmator == nil)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(SpatiiHabitQuest.margineEcran)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(culori.fundalPrincipal)
            .navigationTitle("Edificiu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gata") { inchide() }
                }
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
            .alert("Resurse insuficiente", isPresented: $eroareAfisata) {
                Button("Închide", role: .cancel) {}
            } message: {
                Text("Continuă obiceiurile pentru a strânge resursele necesare.")
            }
        }
    }
}
