import MotorObiceiuri
import SwiftUI

struct EcranJourneyProgresie: View {
    let progresie: MotorProgresie

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("animatiiActive") private var animatiiActive = true
    @AppStorage("vibratiiActive") private var vibratiiActive = true
    @State private var eroareRecompensa = false
    @State private var nivelNouAtins: Int?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SpatiiHabitQuest.sectiune) {
                VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                    Text("Călătoria aventurierului")
                        .font(TipografieHabitQuest.subtitlu)
                        .foregroundStyle(culori.textPrincipal)
                    Text("Regiunile se deschid pe măsură ce acumulezi experiență.")
                        .font(TipografieHabitQuest.secundar)
                        .foregroundStyle(culori.textSecundar)
                }

                HartaJourneyProgresie(regiuni: progresie.regiuni) { id in
                    let nivelAnterior = progresie.raport.nivel
                    if progresie.exploreazaRegiunea(id) {
                        FeedbackHabitQuest.reda(.succes, activ: vibratiiActive)
                        actualizeazaNivel(deLa: nivelAnterior)
                    }
                }

                ListaMisiuniProgresie(misiuni: progresie.misiuni) { id in
                    let nivelAnterior = progresie.raport.nivel
                    if progresie.revendicaMisiune(id) {
                        FeedbackHabitQuest.reda(.succes, activ: vibratiiActive)
                        actualizeazaNivel(deLa: nivelAnterior)
                    } else {
                        eroareRecompensa = true
                    }
                }
            }
            .padding(.horizontal, SpatiiHabitQuest.margineEcran)
            .padding(.vertical, SpatiiHabitQuest.sectiune)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background(culori.fundalPrincipal.ignoresSafeArea())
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
        .animation(animatiiActive && !reduceMiscarea ? .easeInOut(duration: 0.2) : nil, value: progresie.regiuni)
        .alert("Recompensa nu a putut fi revendicată", isPresented: $eroareRecompensa) {
            Button("Închide", role: .cancel) {}
        } message: {
            Text(progresie.mesajEroare ?? "Verifică dacă obiectivul este complet și încearcă din nou.")
        }
    }

    private func actualizeazaNivel(deLa nivelAnterior: Int) {
        guard progresie.raport.nivel > nivelAnterior else { return }
        animeaza { nivelNouAtins = progresie.raport.nivel }
    }

    private func animeaza(_ actiune: () -> Void) {
        withAnimation(animatiiActive && !reduceMiscarea ? .easeInOut(duration: 0.2) : nil, actiune)
    }
}

private struct HartaJourneyProgresie: View {
    let regiuni: [RegiuneProgresie]
    let exploreaza: (String) -> Void

    @Environment(\.culoriHabitQuest) private var culori

    var body: some View {
        GeometryReader { geometrie in
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(culori.suprafataSecundara)

                Image(systemName: "mountain.2.fill")
                    .font(.system(size: 88))
                    .foregroundStyle(culori.suprafataAlternativa)
                    .position(x: geometrie.size.width * 0.76, y: geometrie.size.height * 0.18)
                    .accessibilityHidden(true)

                Image(systemName: "water.waves")
                    .font(.system(size: 76, weight: .light))
                    .foregroundStyle(culori.actiune.opacity(0.18))
                    .position(x: geometrie.size.width * 0.22, y: geometrie.size.height * 0.70)
                    .accessibilityHidden(true)

                traseu(in: geometrie.size)
                    .stroke(culori.accentChihlimbar.opacity(0.72), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [7, 7]))
                    .padding(.horizontal, 24)

                ForEach(regiuni) { regiune in
                    let index = regiuni.firstIndex(where: { $0.id == regiune.id }) ?? 0
                    let ultimaExplorata = regiuni.lastIndex(where: \.esteExplorata)
                    let regiuneCurenta = regiune.esteDeblocata && !regiune.esteExplorata
                        && (ultimaExplorata.map { index == $0 + 1 } ?? (index == 0))
                    butonRegiune(regiune, esteCurenta: regiuneCurenta)
                        .position(pozitie(index, in: geometrie.size))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .frame(height: 430)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Hartă cu regiuni deblocate prin experiență")
    }

    private func traseu(in marime: CGSize) -> Path {
        let puncte = regiuni.indices.map { pozitie($0, in: marime) }
        return Path { path in
            guard let primul = puncte.first else { return }
            path.move(to: primul)
            for index in puncte.indices.dropFirst() {
                path.addLine(to: puncte[index])
            }
        }
    }

    private func pozitie(_ index: Int, in marime: CGSize) -> CGPoint {
        let coordonate: [(CGFloat, CGFloat)] = [
            (0.20, 0.82), (0.75, 0.66), (0.32, 0.50),
            (0.76, 0.35), (0.28, 0.20), (0.68, 0.08)
        ]
        let coordonateSigura = coordonate[min(index, coordonate.count - 1)]
        return CGPoint(x: marime.width * coordonateSigura.0, y: marime.height * coordonateSigura.1)
    }

    private func butonRegiune(_ regiune: RegiuneProgresie, esteCurenta: Bool) -> some View {
        Button {
            exploreaza(regiune.id)
        } label: {
            VStack(spacing: SpatiiHabitQuest.mic) {
                ZStack(alignment: .bottomTrailing) {
                    Image(systemName: simbol(regiune))
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(regiune.esteDeblocata ? culori.textPeAccent : culori.textSecundar)
                        .frame(width: 44, height: 44)
                        .background(culoare(regiune), in: Circle())
                        .overlay {
                            Circle()
                                .stroke(esteCurenta ? culori.accentChihlimbar : .clear, lineWidth: 3)
                        }

                    if regiune.esteExplorata {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(culori.progres)
                            .background(culori.fundalPrincipal, in: Circle())
                            .offset(x: 3, y: 3)
                    }
                }

                Text(regiune.titlu)
                    .font(TipografieHabitQuest.detaliu.weight(.medium))
                    .foregroundStyle(culori.textPrincipal)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(width: 94)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!regiune.esteDeblocata || regiune.esteExplorata)
        .accessibilityLabel(regiune.titlu)
        .accessibilityValue(valoare(regiune))
    }

    private func simbol(_ regiune: RegiuneProgresie) -> String {
        if !regiune.esteDeblocata { return "lock.fill" }
        switch regiune.id {
        case "inceput": return "door.left.hand.open"
        case "padurea-soaptelor": return "tree.fill"
        case "valea-disciplinei": return "mountain.2.fill"
        case "muntii-cristal": return "diamond.fill"
        case "ruinele-vechi": return "building.columns.fill"
        default: return "building.2.fill"
        }
    }

    private func culoare(_ regiune: RegiuneProgresie) -> Color {
        guard regiune.esteDeblocata else { return culori.suprafataAlternativa }
        switch regiune.id {
        case "inceput", "padurea-soaptelor": return culori.progres
        case "valea-disciplinei", "muntii-cristal": return culori.actiune
        default: return culori.accentChihlimbar
        }
    }

    private func valoare(_ regiune: RegiuneProgresie) -> String {
        if regiune.esteExplorata { return "Explorată" }
        if regiune.esteDeblocata { return "Disponibilă pentru explorare" }
        return "Necesită \(regiune.experientaNecesara) XP"
    }
}
