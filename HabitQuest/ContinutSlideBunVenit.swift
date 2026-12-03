import SwiftUI

struct SlideBunVenit: Identifiable {
    let id: Int
    let titlu: String
    let descriere: String
    let ilustratie: String
}

struct ContinutSlideBunVenit: View {
    @Environment(\.culoriHabitQuest) private var culori

    let slide: SlideBunVenit

    var body: some View {
        GeometryReader { geometrie in
            let dimensiuneImagine = min(
                min(geometrie.size.height * 0.44, 380),
                max(0, geometrie.size.width - SpatiiHabitQuest.margineEcran * 2)
            )

            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)

                    Image(slide.ilustratie)
                        .resizable()
                        .scaledToFit()
                        .frame(width: dimensiuneImagine * 1122 / 1402, height: dimensiuneImagine)
                        .accessibilityHidden(true)

                    VStack(spacing: SpatiiHabitQuest.normal) {
                        Text(slide.titlu)
                            .font(TipografieHabitQuest.titlu)
                            .foregroundStyle(culori.textPrincipal)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)

                        Text(slide.descriere)
                            .font(TipografieHabitQuest.corp)
                            .foregroundStyle(culori.textSecundar)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .lineSpacing(3)
                    }
                    .padding(.top, SpatiiHabitQuest.normal)

                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                .frame(minHeight: geometrie.size.height)
            }
            .scrollIndicators(.hidden)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(culori.fundalPrincipal)
    }
}
