import Observation
import SwiftUI
import UIKit
import UserNotifications

struct EcranNotificari: View {
    @Environment(\.culoriHabitQuest) private var culori
    @Environment(\.openURL) private var deschideURL
    @Environment(\.scenePhase) private var fazaScenei
    @AppStorage("mementoZilnicActiv") private var mementoActiv = false
    @AppStorage("mementoZilnicMinute") private var mementoMinute = 20 * 60
    @State private var memento: MementoZilnic

    init(defaults: UserDefaults = .standard) {
        _mementoActiv = AppStorage(wrappedValue: false, "mementoZilnicActiv", store: defaults)
        _mementoMinute = AppStorage(wrappedValue: 20 * 60, "mementoZilnicMinute", store: defaults)
        _memento = State(initialValue: MementoZilnic(defaults: defaults))
    }

    var body: some View {
        Form {
            Section {
                Toggle("Memento zilnic", isOn: $mementoActiv)
                    .disabled(memento.proceseaza)
                    .onChange(of: mementoActiv) { _, _ in actualizeazaProgramarea(solicitaPermisiune: true) }

                DatePicker("Ora mementoului", selection: Binding(
                    get: { dataPentruOra },
                    set: { data in
                        let ora = Calendar.current.dateComponents([.hour, .minute], from: data)
                        mementoMinute = (ora.hour ?? 0) * 60 + (ora.minute ?? 0)
                    }
                ), displayedComponents: .hourAndMinute)
                .disabled(memento.proceseaza)
                .onChange(of: mementoMinute) { _, _ in actualizeazaProgramarea() }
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
            bySettingHour: mementoMinute / 60,
            minute: mementoMinute % 60,
            second: 0,
            of: .now
        ) ?? .now
    }

    private func actualizeazaProgramarea(solicitaPermisiune: Bool = false) {
        Task { await memento.sincronizeaza(solicitaPermisiune: solicitaPermisiune) }
    }
}

@MainActor
@Observable
final class MementoZilnic {
    private let centru = UNUserNotificationCenter.current()
    private let defaults: UserDefaults
    private let identificator = "habitquest.memento.zilnic"

    private(set) var autorizare: UNAuthorizationStatus?
    private(set) var proceseaza = false
    var mesajEroare: String?

    init(defaults: UserDefaults) {
        self.defaults = defaults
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

    func sincronizeaza(solicitaPermisiune: Bool = false) async {
        guard !proceseaza else { return }
        proceseaza = true
        defer { proceseaza = false }

        let setari = await centru.notificationSettings()
        guard !Task.isCancelled else { return }
        autorizare = setari.authorizationStatus

        if defaults.bool(forKey: "mementoZilnicActiv"), solicitaPermisiune, autorizare == .notDetermined {
            do {
                _ = try await centru.requestAuthorization(options: [.alert, .sound])
                autorizare = await centru.notificationSettings().authorizationStatus
            } catch {
                mesajEroare = "Verifică permisiunea pentru notificări și încearcă din nou."
                return
            }
        }

        guard defaults.bool(forKey: "mementoZilnicActiv"), arePermisiune else {
            centru.removePendingNotificationRequests(withIdentifiers: [identificator])
            return
        }

        do {
            let minuteSalvate = defaults.object(forKey: "mementoZilnicMinute") as? Int ?? 20 * 60
            try await programeaza(la: min(max(minuteSalvate, 0), 23 * 60 + 59))
            mesajEroare = nil
        } catch {
            mesajEroare = "Încearcă să activezi mementoul din nou."
        }
    }

    static func sincronizeazaConfiguratiaCloud(defaults: UserDefaults) async {
        await MementoZilnic(defaults: defaults).sincronizeaza()
    }

    static func eliminaProgramareaLocala() async {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: ["habitquest.memento.zilnic"])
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
}
