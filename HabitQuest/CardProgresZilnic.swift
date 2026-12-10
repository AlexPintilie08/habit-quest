import SwiftUI

struct CardProgresZilnic: View {
    let obiceiuriCompletate: Int
    let totalObiceiuri: Int
    let dateDisponibile: Bool

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("animatiiActive") private var animatiiActive = true

    private let dimensiuneInel: CGFloat = 80

    private var completariValide: Int {
        min(max(obiceiuriCompletate, 0), max(totalObiceiuri, 0))
    }

    private var progres: Double {
        guard dateDisponibile, totalObiceiuri > 0 else { return 0 }
        return Double(completariValide) / Double(totalObiceiuri)
    }

    private var procent: Int {
        Int((progres * 100).rounded())
    }

    private var rezumat: String {
        guard dateDisponibile else { return "Progres indisponibil" }
        guard totalObiceiuri > 0 else { return "Niciun obicei activ" }
        guard totalObiceiuri != 1 else { return "\(completariValide) din 1 obicei completat" }
        return "\(completariValide) din \(totalObiceiuri) obiceiuri completate"
    }

    private var sumarVizibil: String {
        guard dateDisponibile else { return "Progres indisponibil" }
        guard totalObiceiuri > 0 else { return "Niciun obicei activ" }
        guard totalObiceiuri != 1 else { return "\(completariValide) din 1 obicei" }
        return "\(completariValide) din \(totalObiceiuri) obiceiuri"
    }

    private var valoareAccesibila: String {
        guard dateDisponibile else { return "Progres indisponibil" }
        guard totalObiceiuri > 0 else { return "Niciun obicei activ" }
        return "\(procent)%, \(rezumat)"
    }

    var body: some View {
        HStack(spacing: SpatiiHabitQuest.sectiune) {
            ZStack {
                Circle()
                    .stroke(culori.textSecundar.opacity(0.18), lineWidth: 7)

                Circle()
                    .trim(from: 0, to: progres)
                    .stroke(culori.progres, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(
                        animatiiActive && !reduceMiscarea ? MiscareHabitQuest.scurta : nil,
                        value: progres
                    )

                Text(dateDisponibile && totalObiceiuri > 0 ? "\(procent)%" : "—")
                    .font(TipografieHabitQuest.titlu.monospacedDigit())
                    .foregroundStyle(culori.textPrincipal)
            }
            .frame(width: dimensiuneInel, height: dimensiuneInel)

            VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                Text("Progresul de azi")
                    .font(TipografieHabitQuest.accent)
                    .foregroundStyle(culori.textPrincipal)

                Text(sumarVizibil)
                    .font(TipografieHabitQuest.secundar)
                    .foregroundStyle(culori.textSecundar)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(SpatiiHabitQuest.sectiune)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            culori.suprafataSecundara,
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progresul de azi")
        .accessibilityValue(valoareAccesibila)
    }
}
