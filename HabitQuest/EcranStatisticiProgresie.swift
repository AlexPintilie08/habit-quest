import Charts
import MotorObiceiuri
import SwiftUI

struct PanouStatisticiPersonaj: View {
    let progresie: MotorProgresie

    @Environment(\.culoriHabitQuest) private var culori

    var body: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
            Text("Progres personal")
                .font(TipografieHabitQuest.accent)
                .foregroundStyle(culori.textPrincipal)
                .accessibilityAddTraits(.isHeader)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: SpatiiHabitQuest.compact) {
                statistica("Completări totale", valoare: "\(progresie.raport.completariIstorice)", simbol: "checkmark.circle")
                statistica("Ultimele 7 zile", valoare: "\(progresie.raport.completariUltimele7Zile)", simbol: "calendar")
                statistica("Ultimele 30 zile", valoare: "\(progresie.raport.completariUltimele30Zile)", simbol: "chart.bar")
                statistica("Rată · 7 zile", valoare: "\(Int((progresie.raport.rataCompletare7Zile * 100).rounded()))%", simbol: "chart.pie")
                statistica("Rată · 30 zile", valoare: "\(Int((progresie.raport.rataCompletare30Zile * 100).rounded()))%", simbol: "chart.bar.xaxis")
                statistica("Record de serie", valoare: "\(progresie.raport.streakRecord) zile", simbol: "flame")
                statistica("Zile complete", valoare: "\(progresie.raport.zilePerfecte)", simbol: "sun.max")
            }

            Text("Rata folosește obiceiurile zilnice active. Obiceiurile săptămânale au o țintă de sesiuni, fără zile fixe.")
                .font(TipografieHabitQuest.detaliu)
                .foregroundStyle(culori.textSecundar)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SpatiiHabitQuest.normal)
        .background(
            culori.suprafataSecundara,
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
    }

    private func statistica(_ titlu: String, valoare: String, simbol: String) -> some View {
        LabeledContent {
            Text(valoare)
                .font(TipografieHabitQuest.detaliu.monospacedDigit())
                .foregroundStyle(culori.textPrincipal)
        } label: {
            Label(titlu, systemImage: simbol)
                .font(TipografieHabitQuest.detaliu)
                .foregroundStyle(culori.textSecundar)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }
}

struct ListaRealizariProgresie: View {
    let realizari: [RealizareProgresie]

    @Environment(\.culoriHabitQuest) private var culori

    var body: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
            Text("Realizări")
                .font(TipografieHabitQuest.accent)
                .foregroundStyle(culori.textPrincipal)
                .accessibilityAddTraits(.isHeader)

            ForEach(realizari) { realizare in
                HStack(spacing: SpatiiHabitQuest.normal) {
                    Image(systemName: realizare.esteDeblocata ? realizare.simbol : "lock")
                        .foregroundStyle(realizare.esteDeblocata ? culori.accentChihlimbar : culori.textSecundar)
                        .frame(width: 28)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                        Text(realizare.titlu)
                            .font(TipografieHabitQuest.accent)
                            .foregroundStyle(culori.textPrincipal)
                        Text(realizare.esteDeblocata ? realizare.descriere : "Progres: \(realizare.progres) din \(realizare.obiectiv)")
                            .font(TipografieHabitQuest.detaliu)
                            .foregroundStyle(culori.textSecundar)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, SpatiiHabitQuest.mic)
                .accessibilityElement(children: .combine)
                .accessibilityValue(realizare.esteDeblocata ? "Deblocată" : "Încă blocată")
            }
        }
        .padding(SpatiiHabitQuest.normal)
        .background(
            culori.suprafataSecundara,
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
    }
}

struct EcranStatisticiProgresie: View {
    let progresie: MotorProgresie

    @Environment(\.culoriHabitQuest) private var culori

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SpatiiHabitQuest.sectiune) {
                PanouStatisticiPersonaj(progresie: progresie)
                progresPeCategorie
                istoricMilestoneuri
                grafice
                seriiObiceiuri
                ListaRealizariProgresie(realizari: progresie.realizari)
            }
            .padding(.horizontal, SpatiiHabitQuest.margineEcran)
            .padding(.vertical, SpatiiHabitQuest.sectiune)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background(culori.fundalPrincipal.ignoresSafeArea())
        .navigationTitle("Progres")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var progresPeCategorie: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
            Text("Progres pe categorie")
                .font(TipografieHabitQuest.accent)
                .foregroundStyle(culori.textPrincipal)
                .accessibilityAddTraits(.isHeader)

            Text("Character XP se acordă la pragurile de progres ale obiceiurilor.")
                .font(TipografieHabitQuest.detaliu)
                .foregroundStyle(culori.textSecundar)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(progresie.raport.statisticiCategorii) { statistica in
                LabeledContent {
                    Text("\(statistica.experienta) XP · \(statistica.completari)")
                        .font(TipografieHabitQuest.detaliu.monospacedDigit())
                        .foregroundStyle(culori.textPrincipal)
                } label: {
                    Label(
                        "\(statistica.categorie.titlu) · \(statistica.categorie.familieCosmetica.titlu)",
                        systemImage: statistica.categorie.simbol
                    )
                        .font(TipografieHabitQuest.secundar)
                        .foregroundStyle(culori.textSecundar)
                }
            }
        }
        .padding(SpatiiHabitQuest.normal)
        .background(culori.suprafataSecundara, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var istoricMilestoneuri: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
            Text("Istoric Character XP")
                .font(TipografieHabitQuest.accent)
                .foregroundStyle(culori.textPrincipal)
                .accessibilityAddTraits(.isHeader)

            let evenimente = progresie.evenimenteMilestoneObicei.sorted { $0.data > $1.data }
            if evenimente.isEmpty {
                Text("Recompensele apar când un obicei atinge un prag de nivel.")
                    .font(TipografieHabitQuest.secundar)
                    .foregroundStyle(culori.textSecundar)
            } else {
                ForEach(evenimente) { eveniment in
                    HStack(alignment: .top, spacing: SpatiiHabitQuest.normal) {
                        Image(systemName: eveniment.esteActiv ? "sparkles" : "arrow.uturn.backward.circle")
                            .foregroundStyle(eveniment.esteActiv ? culori.accentChihlimbar : culori.textSecundar)
                            .frame(width: 24)
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                            Text("\(eveniment.numeObicei) · Nivel \(eveniment.nivelObicei)")
                                .font(TipografieHabitQuest.secundar.weight(.semibold))
                                .foregroundStyle(culori.textPrincipal)
                            Text(eveniment.esteActiv
                                 ? "+\(eveniment.xpPersonaj) Character XP"
                                 : "Recompensă retrasă · \(eveniment.xpPersonaj) XP")
                                .font(TipografieHabitQuest.detaliu)
                                .foregroundStyle(culori.textSecundar)
                            Text(eveniment.data.formatted(date: .abbreviated, time: .omitted))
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
        .background(culori.suprafataSecundara, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var grafice: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.sectiune) {
            VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
                Text("Activitate · 30 de zile")
                    .font(TipografieHabitQuest.accent)
                    .foregroundStyle(culori.textPrincipal)
                    .accessibilityAddTraits(.isHeader)

                if progresie.raport.activitateUltimele30Zile.allSatisfy({ $0.completari == 0 }) {
                    Text("Nu există completări în această perioadă.")
                        .font(TipografieHabitQuest.secundar)
                        .foregroundStyle(culori.textSecundar)
                } else {
                    Chart(progresie.raport.activitateUltimele30Zile) { punct in
                        BarMark(
                            x: .value("Zi", punct.zi, unit: .day),
                            y: .value("Completări", punct.completari)
                        )
                        .foregroundStyle(culori.actiune)
                    }
                    .chartYScale(domain: 0...max(1, progresie.raport.activitateUltimele30Zile.map(\.completari).max() ?? 0))
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day, count: 5)) {
                            AxisValueLabel(format: .dateTime.day())
                        }
                    }
                    .frame(height: 150)
                    .accessibilityLabel("Completări zilnice din ultimele 30 de zile")
                }
            }

            VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
                Text("Character XP · 7 zile")
                    .font(TipografieHabitQuest.accent)
                    .foregroundStyle(culori.textPrincipal)
                    .accessibilityAddTraits(.isHeader)

                if progresie.raport.activitateUltimele7Zile.allSatisfy({ $0.experienta == 0 }) {
                    Text("Character XP va apărea aici când atingi un prag.")
                        .font(TipografieHabitQuest.secundar)
                        .foregroundStyle(culori.textSecundar)
                } else {
                    Chart(progresie.raport.activitateUltimele7Zile) { punct in
                        LineMark(
                            x: .value("Zi", punct.zi, unit: .day),
                            y: .value("XP", punct.experienta)
                        )
                        .foregroundStyle(culori.accentChihlimbar)
                        .interpolationMethod(.catmullRom)

                        PointMark(
                            x: .value("Zi", punct.zi, unit: .day),
                            y: .value("XP", punct.experienta)
                        )
                        .foregroundStyle(culori.accentChihlimbar)
                    }
                    .frame(height: 130)
                    .accessibilityLabel("Character XP obținut din praguri în ultimele 7 zile")
                }
            }
        }
        .padding(SpatiiHabitQuest.normal)
        .background(culori.suprafataSecundara, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var seriiObiceiuri: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
            Text("Serii pe obicei")
                .font(TipografieHabitQuest.accent)
                .foregroundStyle(culori.textPrincipal)
                .accessibilityAddTraits(.isHeader)

            if progresie.raport.seriiObiceiuri.isEmpty {
                Text("Seriile apar după ce adaugi un obicei activ.")
                    .font(TipografieHabitQuest.secundar)
                    .foregroundStyle(culori.textSecundar)
            } else {
                ForEach(progresie.raport.seriiObiceiuri) { serie in
                    LabeledContent(serie.nume) {
                        Text("\(serie.serieCurenta) / \(serie.record) \(serie.unitate)")
                            .font(TipografieHabitQuest.detaliu.monospacedDigit())
                            .foregroundStyle(culori.textPrincipal)
                    }
                }
            }
        }
        .padding(SpatiiHabitQuest.normal)
        .background(culori.suprafataSecundara, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
