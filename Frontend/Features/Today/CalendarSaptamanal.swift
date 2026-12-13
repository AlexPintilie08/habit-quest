import SwiftUI

struct ZiProgresSaptamanal: Identifiable {
    let data: Date
    let numarCompletari: Int

    var id: Date { data }
}

struct CalendarSaptamanal: View {
    let zile: [ZiProgresSaptamanal]
    let ziCurenta: Date
    let ziSelectata: Date
    let selecteazaZiua: (Date) -> Void

    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.accessibilityReduceMotion) private var reduceMiscarea
    @AppStorage("animatiiActive") private var animatiiActive = true

    private let locale = Locale(identifier: "ro_RO")
    private let calendar = Calendar.autoupdatingCurrent

    var body: some View {
        HStack(spacing: SpatiiHabitQuest.mic) {
            ForEach(zile) { zi in
                butonPentru(zi)
            }
        }
        .padding(SpatiiHabitQuest.compact)
        .background(
            culori.suprafataSecundara,
            in: RoundedRectangle(cornerRadius: RazeHabitQuest.suprafata, style: .continuous)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Calendar săptămânal")
    }

    private func butonPentru(_ zi: ZiProgresSaptamanal) -> some View {
        let esteSelectata = calendar.isDate(zi.data, inSameDayAs: ziSelectata)
        let esteViitoare = calendar.startOfDay(for: zi.data) > calendar.startOfDay(for: ziCurenta)

        return Button {
            // Păstrăm schimbarea de conținut instantanee; animăm doar indicatorul selectat.
            selecteazaZiua(zi.data)
        } label: {
            VStack(spacing: SpatiiHabitQuest.mic) {
                Text(ziScurta(zi.data))
                    .font(TipografieHabitQuest.detaliu.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Text(zi.data.formatted(.dateTime.locale(locale).day()))
                    .font(.footnote.weight(esteSelectata ? .semibold : .regular).monospacedDigit())

                indicator(zi, esteSelectata: esteSelectata)
            }
            .foregroundStyle(esteSelectata ? culori.textPeAccent : culori.textPrincipal)
            .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima)
            .contentShape(RoundedRectangle(cornerRadius: RazeHabitQuest.control, style: .continuous))
            .background {
                RoundedRectangle(cornerRadius: RazeHabitQuest.control, style: .continuous)
                    .fill(esteSelectata ? culori.actiune : .clear)
                    .animation(
                        MiscareHabitQuest.permisa(animatiiActive, reduceMotion: reduceMiscarea),
                        value: esteSelectata
                    )
            }
            .opacity(esteViitoare && !esteSelectata ? 0.48 : 1)
        }
        .buttonStyle(.plain)
        .disabled(esteViitoare)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(etichetaPentru(zi.data))
        .accessibilityValue(valoareProgres(zi.numarCompletari))
        .accessibilityAddTraits(esteSelectata ? .isSelected : [])
        .accessibilityIdentifier("calendar-zi-\(zi.id.formatted(.iso8601.year().month().day().dateSeparator(.dash)))")
        .accessibilityHint(esteViitoare ? "Ziua viitoare nu este disponibilă încă." : "Afișează activitatea acestei zile.")
    }

    @ViewBuilder
    private func indicator(_ zi: ZiProgresSaptamanal, esteSelectata: Bool) -> some View {
        if zi.numarCompletari > 0 {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(esteSelectata ? culori.textPeAccent : culori.succes)
        } else {
            Circle()
                .fill(esteSelectata ? culori.textPeAccent.opacity(0.4) : culori.textSecundar.opacity(0.35))
                .frame(width: 5, height: 5)
        }
    }

    private func ziScurta(_ data: Date) -> String {
        switch calendar.component(.weekday, from: data) {
        case 1: "D"
        case 2: "L"
        case 3: "Ma"
        case 4: "Mi"
        case 5: "J"
        case 6: "V"
        default: "S"
        }
    }

    private func etichetaPentru(_ data: Date) -> String {
        let zi = data.formatted(.dateTime.locale(locale).weekday(.wide))
        let data = data.formatted(.dateTime.locale(locale).day().month(.wide))
        return "\(zi.localizedCapitalized), \(data)"
    }

    private func valoareProgres(_ numarCompletari: Int) -> String {
        switch numarCompletari {
        case 0: "Niciun rezultat pozitiv înregistrat"
        case 1: "1 obicei realizat sau evitat"
        default: "\(numarCompletari) obiceiuri realizate sau evitate"
        }
    }
}
