import SwiftUI

struct IndicatorPaginare: View {
    @Environment(\.culoriHabitQuest) private var culori

    let paginaActiva: Int
    let numarPagini: Int
    let progres: Double

    var body: some View {
        HStack(spacing: SpatiiHabitQuest.compact) {
            ForEach(0..<numarPagini, id: \.self) { index in
                if index == paginaActiva {
                    GeometryReader { geometrie in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(culori.suprafataAlternativa)

                            Capsule()
                                .fill(culori.actiune)
                                .frame(width: geometrie.size.width * progres)
                        }
                    }
                    .frame(width: 40, height: 6)
                } else {
                    Circle()
                        .fill(culori.textSecundar)
                        .frame(width: 6, height: 6)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Introducere")
        .accessibilityValue("Pagina \(paginaActiva + 1) din \(numarPagini)")
    }
}
