import MotorObiceiuri
import SwiftUI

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

struct CardAventurierProgresie: View {
    let nume: String
    let raport: RaportProgresie

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("animatiiActive") private var animatiiActive = true

    var body: some View {
        HStack(spacing: SpatiiHabitQuest.normal) {
            Image("PersonajPlaceholderErou")
                .resizable()
                .scaledToFit()
                .frame(width: 48, height: 72)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                HStack(alignment: .firstTextBaseline) {
                    Text(nume)
                        .font(TipografieHabitQuest.accent)
                        .foregroundStyle(culori.textPrincipal)
                        .lineLimit(1)

                    Spacer(minLength: SpatiiHabitQuest.mic)

                    Label("\(raport.streakCurent) zile", systemImage: "flame")
                        .font(TipografieHabitQuest.detaliu)
                        .foregroundStyle(culori.accentChihlimbar)
                        .fixedSize()
                }

                HStack {
                    Text("Nivel \(raport.nivel) · \(raport.titluAventurier)")
                        .font(TipografieHabitQuest.secundar.weight(.semibold))
                    Spacer()
                    Text("\(raport.experientaInNivel) / \(raport.experientaUrmatorNivel) XP")
                        .font(TipografieHabitQuest.detaliu.monospacedDigit())
                        .foregroundStyle(culori.textSecundar)
                }
                .foregroundStyle(culori.textPrincipal)

                ProgressView(value: raport.progresNivel)
                    .tint(culori.actiune)
                    .animation(
                        animatiiActive && !reduceMiscarea ? MiscareHabitQuest.scurta : nil,
                        value: raport.experientaTotala
                    )
                    .accessibilityLabel("Progres nivel \(raport.nivel)")
                    .accessibilityValue("\(Int((raport.progresNivel * 100).rounded())) la sută")
            }
        }
        .padding(SpatiiHabitQuest.normal)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            culori.suprafataSecundara,
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .accessibilityElement(children: .contain)
    }
}

struct ListaMisiuniProgresie: View {
    let misiuni: [MisiuneProgresie]
    let revendica: (String) -> Void

    @Environment(\.culoriHabitQuest) private var culori

    var body: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
            Text("Misiuni")
                .font(TipografieHabitQuest.accent)
                .foregroundStyle(culori.textPrincipal)
                .accessibilityAddTraits(.isHeader)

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

            ProgressView(value: Double(misiune.progres), total: Double(misiune.obiectiv))
                .tint(culori.actiune)

            HStack {
                Text("\(misiune.progres) din \(misiune.obiectiv)")
                Spacer()
                Text("\(misiune.recompensaXP) XP · \(misiune.recompensa.aur) aur")
            }
            .font(TipografieHabitQuest.detaliu.monospacedDigit())
            .foregroundStyle(culori.textSecundar)
        }
        .padding(SpatiiHabitQuest.normal)
        .background(
            culori.suprafataSecundara,
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .accessibilityElement(children: .contain)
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
