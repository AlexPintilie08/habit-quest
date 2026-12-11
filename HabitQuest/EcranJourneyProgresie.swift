import MotorObiceiuri
import SwiftUI

struct EcranJourneyProgresie: View {
    let progresie: MotorProgresie
    let stareObiceiuri: StareObiceiuri
    let personaj: Personaj

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("animatiiActive") private var animatiiActive = true
    @AppStorage("vibratiiActive") private var vibratiiActive = true
    @State private var dataSelectata = Calendar.autoupdatingCurrent.startOfDay(for: Date())
    @State private var resetareCamera = 0
    @State private var eroareRecompensa = false
    @State private var nivelNouAtins: Int?

    private let calendar = Calendar.autoupdatingCurrent

    private var azi: Date { calendar.startOfDay(for: Date()) }

    private var interval: ClosedRange<Date> {
        ConstructorLume3D.intervalIstoric(
            stare: stareObiceiuri,
            progresie: progresie.raport,
            azi: azi,
            calendar: calendar
        )
    }

    private var noduri: [NodJourneyLume3D] {
        ConstructorLume3D.noduri(
            progresie: progresie.raport,
            stare: stareObiceiuri,
            in: interval,
            azi: azi,
            calendar: calendar
        )
    }

    private var configuratie: ConfiguratieScenaLume3D {
        ConfiguratieScenaLume3D(
            mod: .journey,
            cladiri: [],
            noduri: noduri,
            dataSelectata: calendar.startOfDay(for: dataSelectata),
            personaj: personaj,
            paleta: PaletaScenaLume3D(culori: culori)
        )
    }

    private var nodSelectat: NodJourneyLume3D? {
        noduri.first { calendar.isDate($0.data, inSameDayAs: dataSelectata) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SpatiiHabitQuest.sectiune) {
                antet
                selectorZi

                ScenaLumeRealityKit(
                    configuratie: configuratie,
                    resetareCamera: resetareCamera,
                    selecteazaZi: selecteazaZi
                )
                .frame(height: 560)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .accessibilityLabel("Traseu tridimensional pe zile. Atinge un nod pentru a-l selecta.")

                informatiiZi

                sectiuneRegiuni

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
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .background(culori.fundalPrincipal.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .top) {
            if let nivelNouAtins {
                BannerNivelNou(nivel: nivelNouAtins) {
                    animeaza { self.nivelNouAtins = nil }
                }
                .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                .padding(.top, SpatiiHabitQuest.mic)
                .transition(reduceMiscarea ? .identity : .move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(animatiiActive && !reduceMiscarea ? .easeInOut(duration: 0.2) : nil, value: progresie.regiuni)
        .alert("Recompensa nu a putut fi revendicată", isPresented: $eroareRecompensa) {
            Button("Închide", role: .cancel) {}
        } message: {
            Text(progresie.mesajEroare ?? "Verifică dacă obiectivul este complet și încearcă din nou.")
        }
        .onAppear {
            dataSelectata = calendar.startOfDay(for: min(azi, interval.upperBound))
        }
    }

    private var antet: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
            Text("Journey")
                .font(TipografieHabitQuest.titlu)
                .foregroundStyle(culori.textPrincipal)
                .accessibilityAddTraits(.isHeader)
            Text("Un nod pentru fiecare zi a progresului tău.")
                .font(TipografieHabitQuest.secundar)
                .foregroundStyle(culori.textSecundar)
        }
    }

    private var selectorZi: some View {
        HStack(spacing: SpatiiHabitQuest.compact) {
            Button {
                modificaZi(cu: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .frame(width: SpatiiHabitQuest.zonaInteractivaMinima, height: SpatiiHabitQuest.zonaInteractivaMinima)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("Ziua anterioară")
            .disabled(calendar.startOfDay(for: dataSelectata) <= interval.lowerBound)

            DatePicker(
                "Ziua traseului",
                selection: $dataSelectata,
                in: interval,
                displayedComponents: .date
            )
            .datePickerStyle(.compact)
            .labelsHidden()
            .accessibilityLabel("Selectează ziua traseului")

            Button {
                modificaZi(cu: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .frame(width: SpatiiHabitQuest.zonaInteractivaMinima, height: SpatiiHabitQuest.zonaInteractivaMinima)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("Ziua următoare")
            .disabled(calendar.startOfDay(for: dataSelectata) >= interval.upperBound)

            if !calendar.isDate(dataSelectata, inSameDayAs: azi) {
                Button("Azi") {
                    dataSelectata = azi
                }
                .buttonStyle(.borderedProminent)
                .tint(culori.actiune)
            }

            Spacer(minLength: 0)
            Button {
                resetareCamera += 1
            } label: {
                Image(systemName: "scope")
                    .frame(width: SpatiiHabitQuest.zonaInteractivaMinima, height: SpatiiHabitQuest.zonaInteractivaMinima)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("Reîncadrează traseul")
        }
    }

    private var informatiiZi: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
            Text(dataSelectata.formatted(Date.FormatStyle(locale: Locale(identifier: "ro_RO")).weekday(.wide).day().month(.wide)))
                .font(TipografieHabitQuest.accent)
                .foregroundStyle(culori.textPrincipal)
            if let nodSelectat {
                HStack(spacing: SpatiiHabitQuest.compact) {
                    Circle()
                        .fill(culoareStare(nodSelectat))
                        .frame(width: 9, height: 9)
                    Text(titluStare(nodSelectat))
                        .font(TipografieHabitQuest.secundar.weight(.medium))
                        .foregroundStyle(culori.textPrincipal)
                    Spacer()
                    if nodSelectat.esteViitor {
                        Text("Se recalculează după schimbarea obiceiurilor")
                            .font(TipografieHabitQuest.detaliu)
                            .foregroundStyle(culori.textSecundar)
                    } else {
                        Text("\(nodSelectat.completari) evenimente păstrate")
                            .font(TipografieHabitQuest.detaliu.monospacedDigit())
                            .foregroundStyle(culori.textSecundar)
                    }
                }
            }
            HStack(spacing: SpatiiHabitQuest.compact) {
                Label("Rotire și zoom", systemImage: "hand.draw")
                Text("•")
                Label("Derivă laterală = țintă ratată", systemImage: "arrow.turn.up.right")
            }
            .font(TipografieHabitQuest.detaliu)
            .foregroundStyle(culori.textSecundar)
        }
        .padding(SpatiiHabitQuest.normal)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(culori.suprafataSecundara, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var sectiuneRegiuni: some View {
        VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact) {
            Text("Regiuni")
                .font(TipografieHabitQuest.accent)
                .foregroundStyle(culori.textPrincipal)
                .accessibilityAddTraits(.isHeader)
            ForEach(progresie.regiuni) { regiune in
                Button {
                    let nivelAnterior = progresie.raport.nivel
                    if progresie.exploreazaRegiunea(regiune.id) {
                        FeedbackHabitQuest.reda(.succes, activ: vibratiiActive)
                        actualizeazaNivel(deLa: nivelAnterior)
                    }
                } label: {
                    HStack(spacing: SpatiiHabitQuest.normal) {
                        Image(systemName: simbol(regiune))
                            .foregroundStyle(regiune.esteDeblocata ? culori.actiune : culori.textSecundar)
                            .frame(width: 28)
                        VStack(alignment: .leading, spacing: SpatiiHabitQuest.mic) {
                            Text(regiune.titlu)
                                .font(TipografieHabitQuest.secundar.weight(.medium))
                                .foregroundStyle(culori.textPrincipal)
                            Text(regiune.descriere)
                                .font(TipografieHabitQuest.detaliu)
                                .foregroundStyle(culori.textSecundar)
                        }
                        Spacer()
                        Text(stare(regiune))
                            .font(TipografieHabitQuest.detaliu)
                            .foregroundStyle(regiune.esteExplorata ? culori.progres : culori.textSecundar)
                    }
                    .padding(SpatiiHabitQuest.normal)
                    .background(culori.suprafataSecundara, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(!regiune.esteDeblocata || regiune.esteExplorata)
                .accessibilityValue(stare(regiune))
            }
        }
    }

    private func modificaZi(cu deplasare: Int) {
        guard let urmatoarea = calendar.date(byAdding: .day, value: deplasare, to: dataSelectata) else { return }
        dataSelectata = min(interval.upperBound, max(interval.lowerBound, calendar.startOfDay(for: urmatoarea)))
    }

    private func selecteazaZi(_ data: Date) {
        dataSelectata = min(interval.upperBound, max(interval.lowerBound, calendar.startOfDay(for: data)))
    }

    private func actualizeazaNivel(deLa nivelAnterior: Int) {
        guard progresie.raport.nivel > nivelAnterior else { return }
        animeaza { nivelNouAtins = progresie.raport.nivel }
    }

    private func animeaza(_ actiune: () -> Void) {
        withAnimation(animatiiActive && !reduceMiscarea ? .easeInOut(duration: 0.2) : nil, actiune)
    }

    private func titluStare(_ nod: NodJourneyLume3D) -> String {
        if nod.esteViitor { return "Viitor recalculabil" }
        if nod.estePrezent { return "Prezent interactiv" }
        if nod.areAbatere { return "Traseu cu abatere după țintă ratată" }
        if nod.completari > 0 { return "Progres istoric păstrat" }
        return "Zi din traseul istoric"
    }

    private func culoareStare(_ nod: NodJourneyLume3D) -> Color {
        if nod.esteViitor { return culori.textSecundar }
        if nod.areAbatere { return culori.avertisment }
        return nod.completari > 0 || nod.estePrezent ? culori.progres : culori.textSecundar
    }

    private func simbol(_ regiune: RegiuneProgresie) -> String {
        if regiune.esteExplorata { return "checkmark.circle.fill" }
        if !regiune.esteDeblocata { return "lock.fill" }
        return "mountain.2.fill"
    }

    private func stare(_ regiune: RegiuneProgresie) -> String {
        if regiune.esteExplorata { return "Explorată" }
        if regiune.esteDeblocata { return "Explorează" }
        return "\(regiune.experientaNecesara) XP"
    }
}
