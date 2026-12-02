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
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 32)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

                Group {
                    if !gestionar.poateModificaDatele {
                        ContentUnavailableView {
                            Label("Obiceiurile nu sunt disponibile", systemImage: "exclamationmark.icloud")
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
                            Text("Adaugă un obicei și începe să-ți construiești rutina.")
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
                        .scrollContentBackground(.hidden)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(CuloriHabitQuest.fundalPrincipal)
        }
        .navigationTitle("Astăzi")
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

        return HStack(spacing: 14) {
            NavigationLink {
                EcranDetaliiObicei(gestionar: gestionar, obiceiID: obicei.id)
            } label: {
                VStack(alignment: .leading, spacing: 5) {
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

                    if esteCompletat {
                        Label("Realizat astăzi", systemImage: "checkmark")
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
                        esteCompletat ? CuloriHabitQuest.accentChihlimbar : Color.secondary
                    )
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                esteCompletat ? "Anulează completarea pentru \(obicei.nume)" : "Marchează \(obicei.nume) ca realizat"
            )
            .accessibilityValue(esteCompletat ? "Realizat astăzi" : "Nerealizat")
            .accessibilityIdentifier("completare-\(obicei.id.uuidString)")
        }
        .padding(.vertical, 7)
        .listRowBackground(CuloriHabitQuest.fundalPrincipal)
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
