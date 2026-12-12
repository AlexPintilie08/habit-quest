import SwiftUI

struct EcranBunVenit: View {
    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverActiv
    @AppStorage("animatiiActive") private var animatiiActive = true
    @AppStorage("vibratiiActive") private var vibratiiActive = true

    let deschideAutentificarea: () -> Void

    @State private var paginaActiva = 0
    @State private var progresActiv = 0.0
    @State private var aIncheiat = false

    private var parcurgereAutomata: Bool {
        animatiiActive && !reduceMotion && !voiceOverActiv
    }

    private struct StarePaginare: Equatable {
        let paginaActiva: Int
        let parcurgereAutomata: Bool
    }

    private let slideuri = [
        SlideBunVenit(
            id: 0,
            titlu: "Bun venit in Habit Quest",
            descriere: "Transforma-ti obiceiurile intr-o aventura. Construieste-ti propria lume si evolueaza in fiecare zi.",
            ilustratie: "IlustratiePoartaInsula"
        ),
        SlideBunVenit(
            id: 1,
            titlu: "Fiecare zi conteaza",
            descriere: "Completeaza misiuni, castiga XP, avanseaza pe harta si deblocheaza recompense.",
            ilustratie: "IlustratieHartaAventura"
        ),
        SlideBunVenit(
            id: 2,
            titlu: "Creeaza-ti eroul",
            descriere: "Personalizeaza-ti personajul, creste in nivel si deblocheaza echipamente si obiecte speciale.",
            ilustratie: "IlustratieAventurierInsula"
        ),
        SlideBunVenit(
            id: 3,
            titlu: "Construieste-ti satul",
            descriere: "Fiecare obicei bun aduce un nou locuitor. Ajuta-l sa evolueze si transforma satul intr-o lume unica.",
            ilustratie: "IlustratieSatNori"
        ),
        SlideBunVenit(
            id: 4,
            titlu: "Obiceiurile bune prind viata",
            descriere: "Cititul, sportul sau studiul devin misiuni pentru locuitorii satului tau.",
            ilustratie: "IlustratieSatMedieval"
        ),
        SlideBunVenit(
            id: 5,
            titlu: "Invinge obiceiurile rele",
            descriere: "Transforma obiceiurile de care vrei sa scapi in adversari. Progresul tau te ajuta sa ii invingi.",
            ilustratie: "IlustratieInsulaEroica"
        )
    ]

    var body: some View {
        TabView(selection: $paginaActiva) {
            ForEach(slideuri) { slide in
                ContinutSlideBunVenit(slide: slide)
                    .tag(slide.id)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(alignment: .bottom) {
                Button {
                    FeedbackHabitQuest.reda(.selectie, activ: vibratiiActive)
                    incheieOnboarding()
                } label: {
                    Text("Skip")
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .accessibilityLabel("Omite introducerea")

                Spacer(minLength: SpatiiHabitQuest.normal)

                VStack(alignment: .trailing, spacing: SpatiiHabitQuest.normal) {
                    butonUrmatorulSlide

                    IndicatorPaginare(
                        paginaActiva: paginaActiva,
                        numarPagini: slideuri.count,
                        progres: parcurgereAutomata ? progresActiv : 1
                    )
                }
            }
            .padding(.horizontal, SpatiiHabitQuest.margineEcran)
            .padding(.bottom, SpatiiHabitQuest.normal)
            .padding(.top, SpatiiHabitQuest.compact)
            .background(culori.fundalPrincipal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(culori.fundalPrincipal.ignoresSafeArea())
        .task(id: StarePaginare(paginaActiva: paginaActiva, parcurgereAutomata: parcurgereAutomata)) {
            guard parcurgereAutomata else { return }
            let paginaProgramata = paginaActiva
            progresActiv = 0
            withAnimation(.linear(duration: 5)) {
                progresActiv = 1
            }

            do {
                try await Task.sleep(for: .seconds(5))
            } catch {
                return
            }

            guard !Task.isCancelled, paginaActiva == paginaProgramata else { return }
            treciLaUrmatorulSlide()
        }
    }

    @ViewBuilder
    private var butonUrmatorulSlide: some View {
        let buton = Button {
            FeedbackHabitQuest.reda(.selectie, activ: vibratiiActive)
            treciLaUrmatorulSlide()
        } label: {
            Image(systemName: "arrow.right")
                .font(TipografieHabitQuest.subtitlu.weight(.semibold))
                .frame(minWidth: SpatiiHabitQuest.zonaInteractivaMinima,
                       minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
        }
        .buttonBorderShape(.circle)
        .tint(culori.actiune)
        .foregroundStyle(culori.textPeAccent)
        .accessibilityLabel(paginaActiva == slideuri.count - 1
                            ? "Continuă la autentificare" : "Următorul slide")

        if #available(iOS 26, *) {
            buton.buttonStyle(.glassProminent)
        } else {
            buton.buttonStyle(.borderedProminent)
        }
    }

    private func treciLaUrmatorulSlide() {
        if paginaActiva < slideuri.count - 1 {
            withAnimation(parcurgereAutomata ? MiscareHabitQuest.scurta : nil) {
                paginaActiva += 1
            }
        } else {
            incheieOnboarding()
        }
    }

    private func incheieOnboarding() {
        guard !aIncheiat else { return }
        aIncheiat = true
        deschideAutentificarea()
    }
}
