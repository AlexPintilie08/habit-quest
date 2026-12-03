import SwiftUI

struct ZiProgresSaptamanal: Identifiable {
    let data: Date
    let numarCompletari: Int

    var id: Date { data }
}

struct CalendarSaptamanal: View {
    let zile: [ZiProgresSaptamanal]
    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("animatiiActive") private var animatiiActive = true
    @State private var ziSelectata: Date

    private let locale = Locale(identifier: "ro_RO")

    init(zile: [ZiProgresSaptamanal], ziCurenta: Date) {
        self.zile = zile
        _ziSelectata = State(initialValue: Calendar.autoupdatingCurrent.startOfDay(for: ziCurenta))
    }

    var body: some View {
        HStack(spacing: SpatiiHabitQuest.mic) {
            ForEach(zile) { zi in
                butonPentru(zi)
            }
        }
        .padding(SpatiiHabitQuest.compact)
        .background(
            culori.suprafataSecundara,
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Calendar săptămânal")
        .onChange(of: zile.first?.id) { _, _ in
            if !zile.contains(where: { esteAceeasiZi($0.data, ca: ziSelectata) }) {
                ziSelectata = zile.first(where: { Calendar.autoupdatingCurrent.isDateInToday($0.data) })?.data
                    ?? zile.first?.data
                    ?? ziSelectata
            }
        }
    }

    private func butonPentru(_ zi: ZiProgresSaptamanal) -> some View {
        let esteSelectata = esteAceeasiZi(zi.data, ca: ziSelectata)

        return Button {
            withAnimation(animatiiActive && !reduceMiscarea ? MiscareHabitQuest.scurta : nil) {
                ziSelectata = zi.data
            }
        } label: {
            VStack(spacing: SpatiiHabitQuest.mic) {
                Text(zi.data.formatted(.dateTime.locale(locale).weekday(.abbreviated)).localizedCapitalized)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(zi.data.formatted(.dateTime.locale(locale).day()))
                    .font(.footnote.weight(esteSelectata ? .semibold : .regular).monospacedDigit())

                indicator(zi, esteSelectata: esteSelectata)
            }
            .foregroundStyle(esteSelectata ? culori.textPeAccent : culori.textPrincipal)
            .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .background {
                if esteSelectata {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(culori.actiune)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(etichetaPentru(zi.data))
        .accessibilityValue(valoareProgres(zi.numarCompletari))
        .accessibilityAddTraits(esteSelectata ? .isSelected : [])
        .accessibilityIdentifier("calendar-zi-\(zi.id.formatted(.iso8601.year().month().day().dateSeparator(.dash)))")
    }

    @ViewBuilder
    private func indicator(_ zi: ZiProgresSaptamanal, esteSelectata: Bool) -> some View {
        if zi.numarCompletari > 0 {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(esteSelectata ? culori.textPeAccent : culori.progres)
        } else {
            Circle()
                .fill(esteSelectata ? culori.textPeAccent.opacity(0.4) : culori.textSecundar.opacity(0.35))
                .frame(width: 5, height: 5)
        }
    }

    private func esteAceeasiZi(_ primaData: Date, ca aDouaData: Date) -> Bool {
        Calendar.autoupdatingCurrent.isDate(primaData, inSameDayAs: aDouaData)
    }

    private func etichetaPentru(_ data: Date) -> String {
        let zi = data.formatted(.dateTime.locale(locale).weekday(.wide))
        let data = data.formatted(.dateTime.locale(locale).day().month(.wide))
        return "\(zi.localizedCapitalized), \(data)"
    }

    private func valoareProgres(_ numarCompletari: Int) -> String {
        switch numarCompletari {
        case 0: "Niciun obicei completat"
        case 1: "1 obicei completat"
        default: "\(numarCompletari) obiceiuri completate"
        }
    }
}
