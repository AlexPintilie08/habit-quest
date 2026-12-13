import MotorObiceiuri
import SwiftUI

struct IndicatorProgresHabitQuest: View {
    let valoare: Double
    var total: Double = 1
    let titluAccesibil: String
    let valoareAccesibila: String

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("animatiiActive") private var animatiiActive = true

    private var progresSigur: Double {
        guard total > 0 else { return 0 }
        return min(max(valoare, 0), total)
    }

    var body: some View {
        ProgressView(value: progresSigur, total: max(total, 1))
            .tint(culori.actiune)
            .animation(MiscareHabitQuest.permisa(animatiiActive, reduceMotion: reduceMiscarea), value: progresSigur)
            .accessibilityLabel(titluAccesibil)
            .accessibilityValue(valoareAccesibila)
    }
}

struct BannerNivelNou: View {
    let nivel: Int
    let inchide: () -> Void

    @Environment(\.culoriHabitQuest) private var culori

    var body: some View {
        HStack(spacing: SpatiiHabitQuest.normal) {
            Label("Ai ajuns la nivelul \(nivel)", systemImage: "sparkles")
                .font(TipografieHabitQuest.secundar.weight(.semibold))
                .foregroundStyle(culori.textPrincipal)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: inchide) {
                Image(systemName: "xmark")
                    .font(TipografieHabitQuest.detaliu.weight(.semibold))
                    .foregroundStyle(culori.textSecundar)
                    .frame(width: SpatiiHabitQuest.zonaInteractivaMinima, height: SpatiiHabitQuest.zonaInteractivaMinima)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Închide mesajul de nivel nou")
        }
        .padding(.leading, SpatiiHabitQuest.normal)
        .padding(.vertical, SpatiiHabitQuest.mic)
        .background(
            culori.suprafataSecundara,
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
    }
}

struct CardProgresPersonajXP: View {
    let raport: RaportProgresie

    @Environment(\.culoriHabitQuest) private var culori

    var body: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
            HStack {
                Label("Nivel Character \(raport.nivel)", systemImage: "sparkles")
                    .font(TipografieHabitQuest.accent)
                    .foregroundStyle(culori.textPrincipal)
                Spacer(minLength: SpatiiHabitQuest.mic)
                Text("\(raport.experientaTotala) XP total")
                    .font(TipografieHabitQuest.detaliu.monospacedDigit())
                    .foregroundStyle(culori.textSecundar)
            }

            IndicatorProgresHabitQuest(
                valoare: raport.progresNivel,
                titluAccesibil: "Progres spre nivelul Character \(raport.nivel + 1)",
                valoareAccesibila: "\(raport.experientaInNivel) din \(raport.experientaUrmatorNivel) XP"
            )

            Text("\(raport.experientaInNivel) / \(raport.experientaUrmatorNivel) XP până la nivelul următor")
                .font(TipografieHabitQuest.detaliu.monospacedDigit())
                .foregroundStyle(culori.textSecundar)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ListaMisiuniProgresie: View {
    let misiuni: [MisiuneProgresie]
    let revendica: (String) -> Void

    @Environment(\.culoriHabitQuest) private var culori

    var body: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
            AntetSectiuneHabitQuest("Misiuni")

            ForEach(misiuni) { misiune in
                RandMisiuneProgresie(misiune: misiune) {
                    revendica(misiune.id)
                }
            }
        }
    }
}

struct RandMisiuneProgresie: View {
    let misiune: MisiuneProgresie
    let revendica: () -> Void

    @Environment(\.culoriHabitQuest) private var culori

    var body: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
            HStack(alignment: .top, spacing: SpatiiHabitQuest.normal) {
                VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                    Text(misiune.titlu)
                        .font(TipografieHabitQuest.accent)
                        .foregroundStyle(culori.textPrincipal)
                    Text(misiune.descriere)
                        .font(TipografieHabitQuest.secundar)
                        .foregroundStyle(culori.textSecundar)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if misiune.esteRevendicata {
                    Label("Obținută", systemImage: "checkmark.circle.fill")
                        .font(TipografieHabitQuest.detaliu)
                        .foregroundStyle(culori.progres)
                        .fixedSize()
                } else if misiune.esteCompletata {
                    Button("Revendică", action: revendica)
                        .font(TipografieHabitQuest.detaliu.weight(.semibold))
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }

            IndicatorProgresHabitQuest(
                valoare: Double(misiune.progres),
                total: Double(misiune.obiectiv),
                titluAccesibil: "Progres: \(misiune.titlu)",
                valoareAccesibila: "\(misiune.progres) din \(misiune.obiectiv)"
            )

            HStack {
                Text("\(misiune.progres) din \(misiune.obiectiv)")
                Spacer()
                Text(sumarRecompensa)
            }
            .font(TipografieHabitQuest.detaliu.monospacedDigit())
            .foregroundStyle(culori.textSecundar)
        }
        .padding(SpatiiHabitQuest.normal)
        .background(culori.suprafataSecundara, in: RoundedRectangle(cornerRadius: RazeHabitQuest.suprafata, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private var sumarRecompensa: String {
        let resurse = [
            (misiune.recompensa.aur, "aur"),
            (misiune.recompensa.lemn, "lemn"),
            (misiune.recompensa.piatra, "piatră"),
            (misiune.recompensa.cristale, "cristale")
        ]
        .filter { $0.0 > 0 }
        .map { "\($0.0) \($0.1)" }

        return resurse.isEmpty ? "Fără recompense" : resurse.joined(separator: " · ")
    }
}

struct ListaTranzactiiProgresie: View {
    let tranzactii: [TranzactieProgresie]

    @Environment(\.culoriHabitQuest) private var culori

    var body: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
            Text("Activitate recentă")
                .font(TipografieHabitQuest.accent)
                .foregroundStyle(culori.textPrincipal)
                .accessibilityAddTraits(.isHeader)

            if tranzactii.isEmpty {
                Text("Recompensele și upgrade-urile vor apărea aici.")
                    .font(TipografieHabitQuest.secundar)
                    .foregroundStyle(culori.textSecundar)
            } else {
                ForEach(tranzactii) { tranzactie in
                    HStack(alignment: .top, spacing: SpatiiHabitQuest.normal) {
                        Image(systemName: tranzactie.esteCheltuiala ? "arrow.up.right" : "arrow.down.left")
                            .foregroundStyle(tranzactie.esteCheltuiala ? culori.textSecundar : culori.progres)
                            .frame(width: 24)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                            Text(tranzactie.titlu)
                                .font(TipografieHabitQuest.secundar.weight(.semibold))
                                .foregroundStyle(culori.textPrincipal)
                            Text(tranzactie.detalii)
                                .font(TipografieHabitQuest.detaliu)
                                .foregroundStyle(culori.textSecundar)
                            Text(tranzactie.data.formatted(date: .abbreviated, time: .omitted))
                                .font(TipografieHabitQuest.detaliu)
                                .foregroundStyle(culori.textSecundar)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(SpatiiHabitQuest.normal)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(culori.suprafataSecundara, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
