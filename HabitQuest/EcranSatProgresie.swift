import MotorObiceiuri
import SwiftUI

struct EcranSatProgresie: View {
    let progresie: MotorProgresie

    @Environment(\.culoriHabitQuest) private var culori
    @State private var cladireSelectata: CladireSat?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SpatiiHabitQuest.sectiune) {
                VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                    Text("Construiește satul pas cu pas")
                        .font(TipografieHabitQuest.subtitlu)
                        .foregroundStyle(culori.textPrincipal)
                    Text("Clădirile cresc cu resurse câștigate din obiceiurile tale.")
                        .font(TipografieHabitQuest.secundar)
                        .foregroundStyle(culori.textSecundar)
                }

                RandResurseProgresie(resurse: progresie.raport.resurse)

                ScenaSatProgresie(cladiri: progresie.cladiri) { cladire in
                    cladireSelectata = cladire
                }

                ListaTranzactiiProgresie(tranzactii: progresie.tranzactii)

                Text("Atinge o clădire pentru nivel și costul următorului upgrade.")
                    .font(TipografieHabitQuest.detaliu)
                    .foregroundStyle(culori.textSecundar)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(.horizontal, SpatiiHabitQuest.margineEcran)
            .padding(.vertical, SpatiiHabitQuest.sectiune)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background(culori.fundalPrincipal.ignoresSafeArea())
        .sheet(item: $cladireSelectata) { cladire in
            PanouCladireProgresie(
                cladire: cladire,
                progresie: progresie
            )
        }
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
        .background(
            culori.suprafataSecundara,
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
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

private struct ScenaSatProgresie: View {
    let cladiri: [StareCladireProgresie]
    let selecteaza: (CladireSat) -> Void

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("animatiiActive") private var animatiiActive = true

    var body: some View {
        GeometryReader { geometrie in
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(culori.suprafataSecundara)

                StancaInsulei()
                    .fill(culori.suprafataAlternativa)
                    .padding(.horizontal, 8)
                    .padding(.top, 42)
                    .padding(.bottom, 24)

                TerenInsulei()
                    .fill(culori.suprafataAlternativa.opacity(0.82))
                    .padding(.horizontal, 8)
                    .padding(.top, 14)
                    .padding(.bottom, 88)

                Path { path in
                    path.move(to: CGPoint(x: geometrie.size.width * 0.18, y: geometrie.size.height * 0.75))
                    path.addCurve(
                        to: CGPoint(x: geometrie.size.width * 0.82, y: geometrie.size.height * 0.28),
                        control1: CGPoint(x: geometrie.size.width * 0.62, y: geometrie.size.height * 0.74),
                        control2: CGPoint(x: geometrie.size.width * 0.30, y: geometrie.size.height * 0.31)
                    )
                }
                .stroke(culori.accentChihlimbar.opacity(0.48), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .padding(.horizontal, 18)

                ForEach(cladiri) { stare in
                    Button {
                        selecteaza(stare.cladire)
                    } label: {
                        DiagramaCladireProgresie(stare: stare)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(eticheta(stare))
                    .frame(width: 96, height: 104)
                    .position(pozitie(pentru: stare.cladire, in: geometrie.size))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .frame(height: 410)
        .animation(animatiiActive && !reduceMiscarea ? .easeInOut(duration: 0.2) : nil, value: cladiri)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Satul tău. Alege o clădire pentru a o dezvolta.")
    }

    private func pozitie(pentru cladire: CladireSat, in marime: CGSize) -> CGPoint {
        let coordonate: (CGFloat, CGFloat)
        switch cladire {
        case .casa: coordonate = (0.50, 0.22)
        case .fierarie: coordonate = (0.23, 0.43)
        case .biblioteca: coordonate = (0.77, 0.43)
        case .gradina: coordonate = (0.20, 0.72)
        case .breasla: coordonate = (0.50, 0.72)
        case .primarie: coordonate = (0.80, 0.72)
        }
        return CGPoint(x: marime.width * coordonate.0, y: marime.height * coordonate.1)
    }

    private func eticheta(_ stare: StareCladireProgresie) -> String {
        let nivel = stare.nivel == 0 ? "neconstruită" : "nivelul \(stare.nivel)"
        return "\(stare.cladire.titlu), \(nivel). Deschide detaliile."
    }
}

private struct DiagramaCladireProgresie: View {
    let stare: StareCladireProgresie

    @Environment(\.culoriHabitQuest) private var culori

    private var inaltime: CGFloat {
        switch stare.nivel {
        case 0: 24
        case 1: 30
        case 2: 36
        default: 42
        }
    }

    var body: some View {
        VStack(spacing: SpatiiHabitQuest.mic) {
            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(culori.textSecundar.opacity(0.16))
                    .frame(width: 62, height: 12)

                VStack(spacing: 0) {
                    TriunghiAcoperis()
                        .fill(stare.nivel == 0 ? culori.textSecundar.opacity(0.55) : culori.accentChihlimbar)
                        .frame(width: 48, height: 20)
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(stare.nivel == 0 ? culori.textSecundar.opacity(0.35) : culori.actiune.opacity(0.72))
                        .frame(width: 40, height: inaltime)
                        .overlay {
                            Image(systemName: stare.nivel == 0 ? "plus" : stare.cladire.simbol)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(culori.textPeAccent)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                }
                .padding(.bottom, 5)
            }
            .frame(height: 68, alignment: .bottom)

            Text(stare.cladire.titlu)
                .font(TipografieHabitQuest.detaliu.weight(.medium))
                .foregroundStyle(culori.textPrincipal)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity)

            Text(stare.nivel == 0 ? "De construit" : "Nivel \(stare.nivel)")
                .font(TipografieHabitQuest.detaliu)
                .foregroundStyle(culori.textSecundar)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
    }
}

private struct TerenInsulei: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX + rect.width * 0.08, y: rect.minY + rect.height * 0.42))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.50, y: rect.minY + rect.height * 0.12))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.92, y: rect.minY + rect.height * 0.42))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.50, y: rect.minY + rect.height * 0.72))
            path.closeSubpath()
        }
    }
}

private struct StancaInsulei: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX + rect.width * 0.08, y: rect.minY + rect.height * 0.35))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.50, y: rect.minY + rect.height * 0.62))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.92, y: rect.minY + rect.height * 0.35))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.82, y: rect.minY + rect.height * 0.70))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.50, y: rect.minY + rect.height * 0.92))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.18, y: rect.minY + rect.height * 0.70))
            path.closeSubpath()
        }
    }
}

private struct TriunghiAcoperis: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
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
                        LabeledContent("Cost", value: descriere(cost))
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
            .navigationTitle("Sat")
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

    private func descriere(_ resurse: ResurseProgresie) -> String {
        "\(resurse.aur) aur · \(resurse.lemn) lemn · \(resurse.piatra) piatră · \(resurse.cristale) cristale"
    }
}
