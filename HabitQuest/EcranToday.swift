import MotorObiceiuri
import SwiftUI

struct EcranToday: View {
    let gestionar: GestionarObiceiuri

    @State private var prezintaFormular = false
    @State private var eroareAfisata: String?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            VStack(alignment: .leading, spacing: 0) {
                Text(dataAfisata(context.date))
                    .font(.subheadline)
                    .foregroundStyle(CuloriHabitQuest.textSecundar)
                    .padding(.horizontal, SpatiiHabitQuest.margineEcran)
                    .padding(.top, SpatiiHabitQuest.compact)
                    .padding(.bottom, SpatiiHabitQuest.normal)

                Group {
                    if !gestionar.poateModificaDatele {
                        ContentUnavailableView {
                            Label("Obiceiurile nu sunt disponibile", systemImage: "exclamationmark.icloud")
                                .foregroundStyle(CuloriHabitQuest.avertisment)
                        } description: {
                            Text(gestionar.mesajEroare ?? "Datele nu au putut fi citite.")
                        } actions: {
                            Button("Reîncearcă") {
                                _ = gestionar.reincearcaIncarcarea()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    } else if gestionar.obiceiuriActive.isEmpty {
                        ContentUnavailableView {
                            Label("Niciun obicei pentru azi", systemImage: "checklist")
                        } description: {
                            Text("Începe cu un obicei.")
                        } actions: {
                            Button("Adaugă primul obicei", systemImage: "plus") {
                                prezintaFormular = true
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    } else {
                        List {
                            ForEach(gestionar.obiceiuriActive) { obicei in
                                randObicei(obicei)
                            }
                        }
                        .listStyle(.insetGrouped)
                        .listRowSpacing(SpatiiHabitQuest.compact)
                        .scrollContentBackground(.hidden)
                        .background(CuloriHabitQuest.fundalPrincipal)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(CuloriHabitQuest.fundalPrincipal)
        }
        .navigationTitle("Astăzi")
        .tint(CuloriHabitQuest.actiune)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    EcranObiceiuriArhivate(gestionar: gestionar)
                } label: {
                    Image(systemName: "archivebox")
                }
                .accessibilityLabel("Obiceiuri arhivate")
                .accessibilityIdentifier("deschide-obiceiuri-arhivate")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    prezintaFormular = true
                } label: {
                    Label("Adaugă obicei", systemImage: "plus")
                }
                .disabled(!gestionar.poateModificaDatele)
            }
        }
        .sheet(isPresented: $prezintaFormular) {
            NavigationStack {
                EcranAdaugaObicei(gestionar: gestionar)
            }
        }
        .alert("Nu s-a putut salva", isPresented: Binding(
            get: { eroareAfisata != nil },
            set: { if !$0 { eroareAfisata = nil } }
        )) {
            Button("OK") { eroareAfisata = nil }
        } message: {
            Text(eroareAfisata ?? "Încearcă din nou.")
        }
    }

    private func randObicei(_ obicei: Obicei) -> some View {
        let esteCompletat = gestionar.esteCompletatAstazi(obicei.id)

        return HStack(spacing: SpatiiHabitQuest.normal) {
            NavigationLink {
                EcranDetaliiObicei(gestionar: gestionar, obiceiID: obicei.id)
            } label: {
                VStack(alignment: .leading, spacing: SpatiiHabitQuest.compact / 2) {
                    Text(obicei.nume)
                        .font(.headline)
                        .foregroundStyle(.primary)

                    Text(descriereObiectiv(obicei))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if case let .saptamanala(sesiuniTinta) = obicei.frecventa {
                        Text("Progres săptămânal: \(gestionar.progresSaptamanal(pentru: obicei))/\(sesiuniTinta)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            Spacer(minLength: 8)

            Button {
                let salvat = gestionar.seteazaCompletarea(
                    pentru: obicei.id,
                    esteCompletat: !esteCompletat
                )
                if !salvat {
                    eroareAfisata = gestionar.mesajEroare ?? "Completarea nu a putut fi salvată."
                    gestionar.curataMesajulDeEroare()
                }
            } label: {
                Image(systemName: esteCompletat ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(
                        esteCompletat ? CuloriHabitQuest.progres : Color.secondary
                    )
                    .frame(
                        width: SpatiiHabitQuest.zonaInteractivaMinima,
                        height: SpatiiHabitQuest.zonaInteractivaMinima
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                esteCompletat ? "Anulează completarea pentru \(obicei.nume)" : "Marchează \(obicei.nume) ca realizat"
            )
            .accessibilityValue(esteCompletat ? "Realizat astăzi" : "Nerealizat")
            .accessibilityIdentifier("completare-\(obicei.id.uuidString)")
        }
        .padding(.vertical, SpatiiHabitQuest.compact / 2)
        .listRowBackground(CuloriHabitQuest.suprafataSecundara)
    }

    private func dataAfisata(_ data: Date) -> String {
        data.formatted(
            .dateTime
                .locale(Locale(identifier: "ro_RO"))
                .weekday(.wide)
                .day()
                .month(.wide)
        ).localizedCapitalized
    }
}

func descriereObiectiv(_ obicei: Obicei) -> String {
    let obiectiv = "\(obicei.obiectiv) \(obicei.unitate.denumire(pentru: obicei.obiectiv))"
    switch obicei.frecventa {
    case .zilnica:
        return "\(obiectiv) pe zi"
    case let .saptamanala(sesiuniTinta):
        return "\(obiectiv) · \(sesiuniTinta) sesiuni pe săptămână"
    }
}
