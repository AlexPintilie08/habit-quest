import Observation
import SwiftUI
import UIKit
import UserNotifications

struct EcranNotificari: View {
    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.openURL) private var deschideURL
    @Environment(\.scenePhase) private var fazaScenei
    private let memento = MementoZilnic.comun

    var body: some View {
        Form {
            Section {
                Toggle("Memento zilnic", isOn: Binding(
                    get: { memento.esteActiv },
                    set: { activ in Task { await memento.seteazaActiv(activ) } }
                ))
                .disabled(memento.proceseaza)

                DatePicker("Ora mementoului", selection: Binding(
                    get: { dataPentruOra },
                    set: { data in
                        let ora = Calendar.current.dateComponents([.hour, .minute], from: data)
                        let minute = (ora.hour ?? 0) * 60 + (ora.minute ?? 0)
                        Task { await memento.schimbaOra(minute) }
                    }
                ), displayedComponents: .hourAndMinute)
                .disabled(memento.proceseaza)
            } header: {
                Text("Memento")
            } footer: {
                Text("Primești o notificare locală în fiecare zi, la ora aleasă.")
                    .foregroundStyle(culori.textSecundar)
            }
            .listRowBackground(culori.suprafataSecundara)

            Section("Permisiune iOS") {
                LabeledContent("Notificări", value: memento.starePermisiune)

                if memento.autorizare == .denied {
                    Button("Deschide configurările iOS") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                            deschideURL(url)
                        }
                    }
                }
            }
            .listRowBackground(culori.suprafataSecundara)
        }
        .fundalListaHabitQuest()
        .navigationTitle("Notificări")
        .task(id: fazaScenei) {
            guard fazaScenei == .active else { return }
            await memento.sincronizeaza()
        }
        .alertaOperatie("Mementoul nu a putut fi programat", mesaj: Binding(
            get: { memento.mesajEroare },
            set: { memento.mesajEroare = $0 }
        ))
    }

    private var dataPentruOra: Date {
        Calendar.current.date(
            bySettingHour: memento.minute / 60,
            minute: memento.minute % 60,
            second: 0,
            of: .now
        ) ?? .now
    }
}

@MainActor
@Observable
private final class MementoZilnic {
    static let comun = MementoZilnic()

    private let centru = UNUserNotificationCenter.current()
    private let preferinte = UserDefaults.standard
    private let identificator = "habitquest.memento.zilnic"

    private(set) var esteActiv: Bool
    private(set) var minute: Int
    private(set) var autorizare: UNAuthorizationStatus?
    private(set) var proceseaza = false
    var mesajEroare: String?

    private init() {
        let preferinte = UserDefaults.standard
        esteActiv = preferinte.bool(forKey: "mementoZilnicActiv")
        let minuteSalvate = preferinte.object(forKey: "mementoZilnicMinute") as? Int ?? 20 * 60
        minute = min(max(minuteSalvate, 0), 23 * 60 + 59)
    }

    var starePermisiune: String {
        switch autorizare {
        case .some(.authorized), .some(.provisional), .some(.ephemeral): "Permise"
        case .some(.denied): "Blocate"
        case .some(.notDetermined): "Nesolicitate"
        default: "Necunoscută"
        }
    }

    private var arePermisiune: Bool {
        autorizare == .authorized || autorizare == .provisional || autorizare == .ephemeral
    }

    func sincronizeaza() async {
        guard !proceseaza else { return }
        proceseaza = true
        defer { proceseaza = false }

        let setari = await centru.notificationSettings()
        guard !Task.isCancelled else { return }
        autorizare = setari.authorizationStatus

        guard esteActiv else { return }
        guard arePermisiune else {
            dezactiveaza()
            return
        }

        let cereri = await centru.pendingNotificationRequests()
        guard !Task.isCancelled, !cereri.contains(where: { $0.identifier == identificator }) else { return }

        do {
            try await programeaza(la: minute)
        } catch {
            dezactiveaza()
            mesajEroare = "Încearcă să activezi mementoul din nou."
        }
    }

    func seteazaActiv(_ activ: Bool) async {
        guard !proceseaza, activ != esteActiv else { return }
        if !activ {
            dezactiveaza()
            return
        }

        proceseaza = true
        defer { proceseaza = false }

        do {
            let setari = await centru.notificationSettings()
            autorizare = setari.authorizationStatus
            if autorizare == .notDetermined {
                _ = try await centru.requestAuthorization(options: [.alert, .sound])
                let setariActuale = await centru.notificationSettings()
                autorizare = setariActuale.authorizationStatus
            }
            guard arePermisiune else { return }

            try await programeaza(la: minute)
            preferinte.set(true, forKey: "mementoZilnicActiv")
            esteActiv = true
        } catch {
            mesajEroare = "Verifică permisiunea pentru notificări și încearcă din nou."
        }
    }

    func schimbaOra(_ valoare: Int) async {
        guard !proceseaza, valoare != minute else { return }
        proceseaza = true
        defer { proceseaza = false }

        do {
            if esteActiv {
                try await programeaza(la: valoare)
            }
            preferinte.set(valoare, forKey: "mementoZilnicMinute")
            minute = valoare
        } catch {
            mesajEroare = "Ora mementoului a rămas neschimbată. Încearcă din nou."
        }
    }

    private func programeaza(la minute: Int) async throws {
        let continut = UNMutableNotificationContent()
        continut.title = "Memento zilnic"
        continut.body = "Un moment pentru obiceiurile de azi."
        continut.sound = .default

        let ora = DateComponents(hour: minute / 60, minute: minute % 60)
        let declansator = UNCalendarNotificationTrigger(dateMatching: ora, repeats: true)
        try await centru.add(UNNotificationRequest(
            identifier: identificator,
            content: continut,
            trigger: declansator
        ))
    }

    private func dezactiveaza() {
        centru.removePendingNotificationRequests(withIdentifiers: [identificator])
        preferinte.set(false, forKey: "mementoZilnicActiv")
        esteActiv = false
    }
}
