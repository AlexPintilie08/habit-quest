import SwiftUI

struct ElementTraseuJourney: Identifiable {
    enum Stare: Equatable {
        case viitor
        case progres
        case neutru
    }

    let data: Date
    let etichetaAccesibilitate: String
    let stare: Stare
    let numarRezultate: Int?
    let esteAzi: Bool
    let esteSelectat: Bool
    let marcatorEsteSelectat: Bool
    let butonEsteInStanga: Bool
    let deplasareMarcator: CGFloat

    var id: Date { data }
}

struct TraseuJourney: View {
    let elemente: [ElementTraseuJourney]
    let azi: Date
    let personaj: Personaj
    let animatiePermisa: Bool
    let selecteazaZiua: (Date) -> Void

    @Environment(\.culoriHabitQuest) private var culori
    var body: some View {
        ScrollViewReader { cititor in
            ScrollView {
                LazyVStack(spacing: SpatiiHabitQuest.compact) {
                    ForEach(elemente) { element in
                        randNod(element)
                            .id(element.data)
                    }
                }
                .padding(.vertical, SpatiiHabitQuest.sectiune)
                .background {
                    Canvas { context, size in
                        guard elemente.count > 1 else { return }
                        let pas = size.height / CGFloat(elemente.count)
                        let puncte = elemente.enumerated().map { index, _ in
                            CGPoint(
                                x: size.width / 2 + (index.isMultiple(of: 2) ? -size.width * 0.06 : size.width * 0.06),
                                y: pas * (CGFloat(index) + 0.5)
                            )
                        }
                        for index in 0..<(puncte.count - 1) {
                            let inceput = puncte[index]
                            let final = puncte[index + 1]
                            var drum = Path()
                            drum.move(to: inceput)
                            drum.addCurve(
                                to: final,
                                control1: CGPoint(x: inceput.x, y: (inceput.y + final.y) / 2),
                                control2: CGPoint(x: final.x, y: (inceput.y + final.y) / 2)
                            )
                            let segmentViitor = elemente[index].data > azi && elemente[index + 1].data > azi
                            context.stroke(
                                drum,
                                with: .color(culori.actiune.opacity(segmentViitor ? 0.35 : 0.55)),
                                style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: segmentViitor ? [5, 5] : [])
                            )
                        }
                    }
                }
            }
            .frame(maxHeight: 340)
            .background(culori.suprafataSecundara, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(culori.suprafataAlternativa, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .onAppear {
                cititor.scrollTo(azi, anchor: .center)
            }
        }
        .accessibilityLabel("Traseul zilelor, cu viitorul deasupra și trecutul dedesubt")
    }

    private func randNod(_ element: ElementTraseuJourney) -> some View {
        HStack(spacing: SpatiiHabitQuest.compact) {
            if element.butonEsteInStanga {
                butonNod(element)
                Spacer(minLength: 0)
                reper(element)
                Spacer(minLength: 0)
                Color.clear.frame(maxWidth: .infinity)
            } else {
                Color.clear.frame(maxWidth: .infinity)
                Spacer(minLength: 0)
                reper(element)
                Spacer(minLength: 0)
                butonNod(element)
            }
        }
        .padding(.horizontal, SpatiiHabitQuest.normal)
        .frame(minHeight: 68)
    }

    private func reper(_ element: ElementTraseuJourney) -> some View {
        Group {
            if element.esteAzi {
                RandarePersonaj(personaj: personaj, animatiePermisa: animatiePermisa, incadrare: .completa)
                    .frame(width: 48, height: 66)
                    .background(culori.suprafataSecundara, in: Circle())
                    .overlay(Circle().stroke(culori.actiune, lineWidth: 2))
            } else {
                Circle()
                    .fill(element.stare == .viitor ? culori.suprafataAlternativa : culoareNod(element.stare))
                    .frame(
                        width: element.marcatorEsteSelectat ? 18 : 12,
                        height: element.marcatorEsteSelectat ? 18 : 12
                    )
                    .overlay(Circle().stroke(culori.fundalPrincipal, lineWidth: 3))
            }
        }
        .frame(width: 50)
        .offset(x: element.deplasareMarcator)
        .accessibilityHidden(true)
    }

    private func butonNod(_ element: ElementTraseuJourney) -> some View {
        Button {
            selecteazaZiua(element.data)
        } label: {
            HStack(spacing: SpatiiHabitQuest.compact) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(element.data.formatted(Date.FormatStyle(locale: Locale(identifier: "ro_RO")).weekday(.abbreviated)))
                        .font(TipografieHabitQuest.detaliu.weight(.semibold))
                    Text(element.data.formatted(.dateTime.day().month(.abbreviated)))
                        .font(TipografieHabitQuest.secundar.weight(.medium))
                }
                if let numarRezultate = element.numarRezultate {
                    Text("\(numarRezultate)")
                        .font(TipografieHabitQuest.detaliu.monospacedDigit().weight(.semibold))
                        .foregroundStyle(culori.progres)
                } else if element.esteAzi {
                    Text("Azi").font(TipografieHabitQuest.detaliu.weight(.semibold))
                }
            }
            .foregroundStyle(element.esteSelectat ? culori.textPeAccent : culori.textPrincipal)
            .padding(.horizontal, SpatiiHabitQuest.normal)
            .padding(.vertical, SpatiiHabitQuest.compact)
            .frame(maxWidth: .infinity, minHeight: SpatiiHabitQuest.zonaInteractivaMinima, alignment: .leading)
            .background(
                element.esteSelectat ? culori.actiune : culori.suprafataSecundara,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(element.etichetaAccesibilitate)
        .accessibilityAddTraits(element.esteSelectat ? .isSelected : [])
    }

    private func culoareNod(_ stare: ElementTraseuJourney.Stare) -> Color {
        stare == .progres ? culori.progres : culori.textSecundar
    }
}
