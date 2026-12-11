import RealityKit
import SwiftUI
import UIKit
import simd

struct ScenaLumeRealityKit: UIViewRepresentable {
    let configuratie: ConfiguratieScenaLume3D
    var resetareCamera = 0
    var selecteazaObicei: ((UUID) -> Void)?
    var selecteazaZi: ((Date) -> Void)?

    func makeCoordinator() -> Coordonator {
        Coordonator()
    }

    func makeUIView(context: Context) -> ARView {
        let vedere = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        vedere.environment.background = .color(configuratie.paleta.fundal.uiColor)
        vedere.isOpaque = true
        vedere.contentScaleFactor = UIScreen.main.scale
        context.coordinator.configureaza(vedere, cu: configuratie)
        context.coordinator.selecteazaObicei = selecteazaObicei
        context.coordinator.selecteazaZi = selecteazaZi
        context.coordinator.proceseazaResetare(resetareCamera, mod: configuratie.mod)
        return vedere
    }

    func updateUIView(_ vedere: ARView, context: Context) {
        context.coordinator.selecteazaObicei = selecteazaObicei
        context.coordinator.selecteazaZi = selecteazaZi
        context.coordinator.actualizeaza(vedere, cu: configuratie)
        context.coordinator.proceseazaResetare(resetareCamera, mod: configuratie.mod)
        vedere.environment.background = .color(configuratie.paleta.fundal.uiColor)
    }

    static func dismantleUIView(_ vedere: ARView, coordinator: Coordonator) {
        vedere.session.pause()
    }

    @MainActor
    final class Coordonator: NSObject, UIGestureRecognizerDelegate {
        var selecteazaObicei: ((UUID) -> Void)?
        var selecteazaZi: ((Date) -> Void)?

        private weak var vedere: ARView?
        private let ancora = AnchorEntity(world: .zero)
        private let radacina = Entity()
        private let camera = PerspectiveCamera()
        private let luminaDirecta = DirectionalLight()
        private let luminaUmplere = PointLight()
        private var configuratieAnterioara: ConfiguratieScenaLume3D?
        private var ultimaResetare = 0
        private var distantaCamera: Float = 8
        private var azimut: Float = 0.3
        private var elevatie: Float = 0.55
        private var inceputMagnificare: Float = 1
        private var focar = SIMD3<Float>(0, 0, 0)
        private var distantaAutomata: Float = 8
        private var cacheConuri: [String: MeshResource] = [:]
        private var cacheCilindri: [String: MeshResource] = [:]

        func configureaza(_ vedere: ARView, cu configuratie: ConfiguratieScenaLume3D) {
            self.vedere = vedere
            vedere.scene.anchors.append(ancora)
            ancora.addChild(radacina)
            ancora.addChild(camera)
            adaugaGesturi(la: vedere)
            reconstruieste(configuratie, in: vedere, initial: true)
        }

        func actualizeaza(_ vedere: ARView, cu configuratie: ConfiguratieScenaLume3D) {
            guard configuratieAnterioara != configuratie else { return }
            reconstruieste(configuratie, in: vedere, initial: false)
        }

        func proceseazaResetare(_ valoare: Int, mod: ModScenaLume3D) {
            guard valoare != ultimaResetare else { return }
            ultimaResetare = valoare
            switch mod {
            case .sat: apropieDeSat()
            case .journey: apropieDeJourney()
            }
        }

        private func reconstruieste(
            _ configuratie: ConfiguratieScenaLume3D,
            in vedere: ARView,
            initial: Bool
        ) {
            let razaVeche = configuratieAnterioara?.razaSatului
            configuratieAnterioara = configuratie
            radacina.children.removeAll()

            switch configuratie.mod {
            case .sat:
                construiesteSat(configuratie, in: radacina)
                focar = SIMD3<Float>(0, 0, 0)
                distantaAutomata = max(7.5, configuratie.razaSatului * 2.5)
                if initial { azimut = 0.34; elevatie = 0.62 }
                if let idSelectat = configuratie.idConstructieSelectata,
                   let constructie = configuratie.cladiri.first(where: { $0.id == idSelectat }) {
                    focar = SIMD3<Float>(constructie.pozitie.x, 0.55, constructie.pozitie.z)
                    if initial { distantaCamera = max(4.5, distantaAutomata * 0.72) }
                }
            case .journey:
                construiesteJourney(configuratie, in: radacina)
                focar = SIMD3<Float>(0, 0.72, 0)
                distantaAutomata = 5.8
                if initial { azimut = 0; elevatie = 0.12 }
            }

            if initial {
                adaugaLumina(in: ancora, paleta: configuratie.paleta)
                distantaCamera = distantaAutomata
            } else {
                adaugaLumina(in: ancora, paleta: configuratie.paleta)
                let satulSaExtins = configuratie.mod == .sat
                    && razaVeche.map { configuratie.razaSatului > $0 } == true
                if satulSaExtins {
                    distantaCamera = distantaAutomata
                } else {
                    distantaCamera = min(distantaAutomata * 1.8, max(distantaAutomata * 0.58, distantaCamera))
                }
            }
            actualizeazaCamera()
        }

        private func adaugaGesturi(la vedere: ARView) {
            let rotire = UIPanGestureRecognizer(target: self, action: #selector(rotesteCamera(_:)))
            rotire.maximumNumberOfTouches = 1
            rotire.delegate = self
            rotire.cancelsTouchesInView = false
            vedere.addGestureRecognizer(rotire)

            let zoom = UIPinchGestureRecognizer(target: self, action: #selector(ajusteazaZoom(_:)))
            zoom.delegate = self
            zoom.cancelsTouchesInView = false
            vedere.addGestureRecognizer(zoom)

            let atingere = UITapGestureRecognizer(target: self, action: #selector(proceseazaAtingere(_:)))
            atingere.delegate = self
            atingere.cancelsTouchesInView = false
            vedere.addGestureRecognizer(atingere)
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }

        @objc private func rotesteCamera(_ gesture: UIPanGestureRecognizer) {
            guard let vedere else { return }
            let deplasare = gesture.translation(in: vedere)
            azimut -= Float(deplasare.x) * 0.006
            elevatie = min(1.25, max(0.12, elevatie + Float(deplasare.y) * 0.004))
            gesture.setTranslation(.zero, in: vedere)
            actualizeazaCamera()
        }

        @objc private func ajusteazaZoom(_ gesture: UIPinchGestureRecognizer) {
            switch gesture.state {
            case .began:
                inceputMagnificare = Float(gesture.scale)
            case .changed:
                let factor = Float(gesture.scale) / max(0.01, inceputMagnificare)
                distantaCamera = min(distantaAutomata * 1.8, max(distantaAutomata * 0.58, distantaCamera / factor))
                inceputMagnificare = Float(gesture.scale)
                actualizeazaCamera()
            default:
                break
            }
        }

        @objc private func proceseazaAtingere(_ gesture: UITapGestureRecognizer) {
            guard let vedere else { return }
            let punct = gesture.location(in: vedere)
            for var entity in vedere.entities(at: punct) {
                while true {
                    if entity.name.hasPrefix("habit:"),
                       let id = UUID(uuidString: String(entity.name.dropFirst("habit:".count))) {
                        selecteazaObicei?(id)
                        return
                    }
                    if entity.name.hasPrefix("journey:"),
                       let secunde = Double(entity.name.dropFirst("journey:".count)) {
                        selecteazaZi?(Date(timeIntervalSince1970: secunde))
                        return
                    }
                    guard let parinte = entity.parent else { break }
                    entity = parinte
                }
            }
        }

        func apropieDeSat() {
            azimut = 0.34
            elevatie = 0.62
            distantaCamera = distantaAutomata
            focar = .zero
            actualizeazaCamera()
        }

        func apropieDeJourney() {
            azimut = 0
            elevatie = 0.12
            distantaCamera = distantaAutomata
            focar = SIMD3<Float>(0, 0.72, 0)
            actualizeazaCamera()
        }

        private func actualizeazaCamera() {
            let cosElevatie = cos(elevatie)
            let pozitie = SIMD3<Float>(
                focar.x + sin(azimut) * distantaCamera * cosElevatie,
                focar.y + sin(elevatie) * distantaCamera,
                focar.z + cos(azimut) * distantaCamera * cosElevatie
            )
            camera.look(at: focar, from: pozitie, relativeTo: nil)
        }

        private func construiesteSat(_ configuratie: ConfiguratieScenaLume3D, in radacina: Entity) {
            let raza = configuratie.razaSatului
            adaugaInsula(raza: raza, in: radacina, paleta: configuratie.paleta)
            adaugaCopaci(pentru: configuratie.cladiri.count, raza: raza, in: radacina, paleta: configuratie.paleta)

            for cladire in configuratie.cladiri {
                let constructie = creeazaCladire(cladire, paleta: configuratie.paleta)
                constructie.name = "habit:\(cladire.id.uuidString)"
                constructie.position = SIMD3<Float>(cladire.pozitie.x, 0.16, cladire.pozitie.z)
                constructie.generateCollisionShapes(recursive: true)
                radacina.addChild(constructie)
            }
        }

        private func adaugaInsula(raza: Float, in radacina: Entity, paleta: PaletaScenaLume3D) {
            let latura = 9
            var varfuriSus: [SIMD3<Float>] = []
            varfuriSus.reserveCapacity(latura)
            for index in 0..<latura {
                let unghi = Float(index) * 2 * .pi / Float(latura)
                let variatie = 0.91 + Float((index * 17) % 7) * 0.025
                varfuriSus.append(SIMD3<Float>(cos(unghi) * raza * variatie, 0.08, sin(unghi) * raza * variatie))
            }
            let centru = SIMD3<Float>(0, 0.08, 0)
            let iarba = CuloareScenaLume3D(hex: paleta.esteIntunecata ? 0x455944 : 0x82A96E)
            for index in 0..<latura {
                let urmator = (index + 1) % latura
                adaugaTriunghi(centru, varfuriSus[urmator], varfuriSus[index], culoare: iarba, in: radacina)
            }

            let varfuriJos = varfuriSus.map { SIMD3<Float>($0.x * 0.78, -1.05, $0.z * 0.78) }
            let piatra = CuloareScenaLume3D(hex: paleta.esteIntunecata ? 0x555363 : 0x9692A3)
            let piatraLuminoasa = CuloareScenaLume3D(hex: paleta.esteIntunecata ? 0x414653 : 0xAAA1B0)
            let varfJos = SIMD3<Float>(0, -2.0, 0)

            for index in 0..<latura {
                let urmator = (index + 1) % latura
                let mijloc = SIMD3<Float>(
                    (varfuriSus[index].x + varfuriSus[urmator].x) / 2,
                    -0.82,
                    (varfuriSus[index].z + varfuriSus[urmator].z) / 2
                )
                adaugaTriunghiOrientat(varfuriSus[index], varfuriJos[index], varfuriJos[urmator], spre: mijloc, culoare: index.isMultiple(of: 2) ? piatra : piatraLuminoasa, in: radacina)
                adaugaTriunghiOrientat(varfuriSus[index], varfuriJos[urmator], varfuriSus[urmator], spre: mijloc, culoare: index.isMultiple(of: 2) ? piatraLuminoasa : piatra, in: radacina)
                adaugaTriunghiOrientat(varfuriJos[index], varfJos, varfuriJos[urmator], spre: SIMD3<Float>(0, -1, 0), culoare: piatra, in: radacina)
            }
        }

        private func adaugaCopaci(
            pentru numarCladiri: Int,
            raza: Float,
            in radacina: Entity,
            paleta: PaletaScenaLume3D
        ) {
            let numarCopaci = min(18, max(5, numarCladiri * 2 + 3))
            let lemn = material(hex: paleta.esteIntunecata ? 0x6B5548 : 0x8B6547)
            let frunze = material(hex: paleta.esteIntunecata ? 0x526B55 : 0x75A16C)
            for index in 0..<numarCopaci {
                let unghi = Float(index) * 2.3999632
                let pozitie = SIMD3<Float>(cos(unghi) * raza * 0.73, 0.16, sin(unghi) * raza * 0.73)
                let copac = Entity()
                let trunchi = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.12, 0.55, 0.12)), materials: [lemn])
                trunchi.position.y = 0.28
                copac.addChild(trunchi)
                let coroana = ModelEntity(mesh: meshCon(inaltime: 0.85, raza: 0.42), materials: [frunze])
                coroana.position.y = 0.78
                copac.addChild(coroana)
                copac.position = pozitie
                radacina.addChild(copac)
            }
        }

        private func creeazaCladire(_ cladire: CladireLume3D, paleta: PaletaScenaLume3D) -> Entity {
            let grup = Entity()
            let nivel = cladire.nivel
            let materialPiatra = material(hex: nivel == 0 ? 0x777A80 : (paleta.esteIntunecata ? 0xC5B6A2 : 0xE2D3BF))
            let materialAcoperis = material(hex: nivel == 0 ? 0x565960 : 0xB45E45)
            let materialLemn = material(hex: nivel == 0 ? 0x5E4B40 : 0x8B6547)
            let materialAccent = material(color: paleta.actiune.uiColor)
            let materialSticla = material(hex: paleta.esteIntunecata ? 0x94B5CE : 0x7DAFCB)

            let baza = ModelEntity(mesh: meshCilindru(inaltime: 0.12, raza: 0.57), materials: [material(hex: 0xAAA18E)])
            baza.position.y = 0.06
            grup.addChild(baza)

            switch cladire.tip {
            case .casa:
                adaugaCasa(in: grup, nivel: nivel, piatra: materialPiatra, acoperis: materialAcoperis, accent: materialAccent)
            case .fantana:
                let corp = ModelEntity(mesh: meshCilindru(inaltime: 0.4, raza: 0.36), materials: [materialPiatra])
                corp.position.y = 0.34
                grup.addChild(corp)
                let apa = ModelEntity(mesh: meshCilindru(inaltime: 0.04, raza: 0.27), materials: [materialSticla])
                apa.position.y = 0.56
                grup.addChild(apa)
                if nivel > 0 {
                    let stalp = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.08, 0.58, 0.08)), materials: [materialLemn])
                    stalp.position = SIMD3<Float>(0, 0.75, -0.35)
                    grup.addChild(stalp)
                    let acoperis = ModelEntity(mesh: meshCon(inaltime: 0.3, raza: 0.42), materials: [materialAcoperis])
                    acoperis.position = SIMD3<Float>(0, 1.15, -0.35)
                    grup.addChild(acoperis)
                }
            case .atelier:
                adaugaCasa(in: grup, nivel: nivel, piatra: materialPiatra, acoperis: materialAcoperis, accent: materialAccent)
                let cos = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.14, 0.42, 0.14)), materials: [materialLemn])
                cos.position = SIMD3<Float>(0.22, 0.84 + Float(nivel) * 0.08, -0.18)
                grup.addChild(cos)
                let nicovala = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.36, 0.16, 0.24)), materials: [materialAccent])
                nicovala.position = SIMD3<Float>(0.52, 0.18, 0.38)
                grup.addChild(nicovala)
            case .biblioteca:
                adaugaCasa(in: grup, nivel: nivel, piatra: materialPiatra, acoperis: materialAcoperis, accent: materialAccent)
                for index in 0..<min(3, nivel + 1) {
                    let raft = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.48, 0.08, 0.08)), materials: [material(hex: 0x956A4F)])
                    raft.position = SIMD3<Float>(0, 0.34 + Float(index) * 0.18, 0.405)
                    grup.addChild(raft)
                }
            case .sanctuar:
                let coloana = ModelEntity(mesh: meshCilindru(inaltime: 0.62 + Float(nivel) * 0.12, raza: 0.3), materials: [materialPiatra])
                coloana.position.y = 0.43 + Float(nivel) * 0.06
                grup.addChild(coloana)
                let acoperis = ModelEntity(mesh: meshCon(inaltime: 0.5, raza: 0.48), materials: [materialAcoperis])
                acoperis.position.y = 0.92 + Float(nivel) * 0.12
                grup.addChild(acoperis)
                let cristal = ModelEntity(mesh: .generateSphere(radius: 0.13), materials: [materialAccent])
                cristal.position.y = 1.22 + Float(nivel) * 0.12
                grup.addChild(cristal)
            case .gradina:
                for index in 0..<4 {
                    let floare = ModelEntity(mesh: .generateSphere(radius: 0.11), materials: [materialAccent])
                    floare.position = SIMD3<Float>(index.isMultiple(of: 2) ? -0.27 : 0.27, 0.28, index < 2 ? -0.22 : 0.22)
                    grup.addChild(floare)
                }
                if nivel > 0 {
                    let copac = ModelEntity(mesh: meshCon(inaltime: 0.65 + Float(nivel) * 0.08, raza: 0.28), materials: [material(hex: 0x6E9A60)])
                    copac.position.y = 0.53
                    grup.addChild(copac)
                }
            }

            if nivel == 0 {
                let scandura = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.52, 0.1, 0.1)), materials: [materialLemn])
                scandura.position = SIMD3<Float>(0, 0.18, 0.54)
                scandura.orientation = simd_quatf(angle: 0.22, axis: SIMD3<Float>(0, 0, 1))
                grup.addChild(scandura)
            } else if nivel >= 2 {
                let turn = ModelEntity(mesh: meshCilindru(inaltime: 0.72, raza: 0.16), materials: [materialPiatra])
                turn.position = SIMD3<Float>(0.35, 0.62, -0.25)
                grup.addChild(turn)
                let flecha = ModelEntity(mesh: meshCon(inaltime: 0.42, raza: 0.24), materials: [materialAcoperis])
                flecha.position = SIMD3<Float>(0.35, 1.14, -0.25)
                grup.addChild(flecha)
            }

            return grup
        }

        private func adaugaCasa(
            in grup: Entity,
            nivel: Int,
            piatra: SimpleMaterial,
            acoperis: SimpleMaterial,
            accent: SimpleMaterial
        ) {
            let inaltime: Float = 0.54 + Float(max(0, nivel - 1)) * 0.12
            let corp = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.68, inaltime, 0.58)), materials: [piatra])
            corp.position.y = 0.12 + inaltime / 2
            grup.addChild(corp)
            if nivel > 0 {
                let acoperisModel = ModelEntity(mesh: meshCon(inaltime: 0.42, raza: 0.56), materials: [acoperis])
                acoperisModel.position.y = inaltime + 0.31
                grup.addChild(acoperisModel)
                let usa = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.18, 0.28, 0.04)), materials: [accent])
                usa.position = SIMD3<Float>(0, 0.28, 0.31)
                grup.addChild(usa)
            }
        }

        private func construiesteJourney(_ configuratie: ConfiguratieScenaLume3D, in radacina: Entity) {
            let toate = configuratie.noduri.sorted { $0.data < $1.data }
            guard !toate.isEmpty else {
                adaugaAvatar(configuratie.personaj, in: radacina)
                return
            }
            let calendar = Calendar.autoupdatingCurrent
            let selectie = toate.firstIndex(where: { calendar.isDate($0.data, inSameDayAs: configuratie.dataSelectata) }) ?? max(0, toate.count - 1)
            let inceput = max(0, selectie - 7)
            let final = min(toate.count - 1, selectie + 7)
            let vizibile = Array(toate[inceput...final])
            let selectieVizibila = selectie - inceput

            let stanca = material(hex: configuratie.paleta.esteIntunecata ? 0x51566B : 0xA7A0B4)
            let drum = material(hex: configuratie.paleta.esteIntunecata ? 0xA5A9B6 : 0xDED5C8)
            let vegetatie = material(hex: configuratie.paleta.esteIntunecata ? 0x485B52 : 0x83A57D)

            for index in -2...2 {
                let munte = ModelEntity(mesh: meshCon(inaltime: 3.8 + Float(abs(index)) * 0.45, raza: 1.7), materials: [stanca])
                munte.position = SIMD3<Float>(Float(index) * 1.5, Float(index % 2) * 0.25, -2.4 - Float(abs(index)) * 0.7)
                radacina.addChild(munte)
            }

            let lateralitate = calculeazaAbateri(vizibile)
            for index in vizibile.indices {
                let zi = vizibile[index]
                let relativ = index - selectieVizibila
                let x = lateralitate[index] - lateralitate[selectieVizibila]
                let y = Float(relativ) * 0.95
                let punct = SIMD3<Float>(x, y, -0.65)

                let platforma = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.95, 0.16, 0.72)), materials: [drum])
                platforma.position = punct
                platforma.name = "journey:\(zi.data.timeIntervalSince1970)"
                platforma.components.set(CollisionComponent(shapes: [.generateBox(size: SIMD3<Float>(1.05, 0.3, 0.8))]))
                radacina.addChild(platforma)

                let culoareNod: UIColor
                if zi.esteViitor {
                    culoareNod = configuratie.paleta.esteIntunecata ? UIColor(white: 0.52, alpha: 1) : UIColor(white: 0.68, alpha: 1)
                } else if zi.estePrezent {
                    culoareNod = configuratie.paleta.actiune.uiColor
                } else if zi.completari > 0 {
                    culoareNod = configuratie.paleta.progres.uiColor
                } else if zi.areAbatere {
                    culoareNod = UIColor(hex: 0xC77961)
                } else {
                    culoareNod = UIColor(hex: configuratie.paleta.esteIntunecata ? 0x51566B : 0xA7A0B4)
                }
                let marker = ModelEntity(mesh: .generateSphere(radius: zi.estePrezent ? 0.2 : 0.12), materials: [SimpleMaterial(color: culoareNod, roughness: 0.8, isMetallic: false)])
                marker.position = SIMD3<Float>(0, 0.18, 0.38)
                marker.name = "journey:\(zi.data.timeIntervalSince1970)"
                marker.components.set(CollisionComponent(shapes: [.generateSphere(radius: 0.3)]))
                platforma.addChild(marker)

                if index + 1 < vizibile.count {
                    let delta = SIMD3<Float>(
                        lateralitate[index + 1] - lateralitate[index],
                        0.95,
                        0
                    )
                    let lungime = simd_length(delta)
                    let segment = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.16, lungime, 0.2)), materials: [vegetatie])
                    segment.position = SIMD3<Float>(
                        x + delta.x / 2,
                        y + delta.y / 2,
                        -0.65
                    )
                    segment.orientation = simd_quatf(from: SIMD3<Float>(0, 1, 0), to: simd_normalize(delta))
                    radacina.addChild(segment)
                }
            }

            adaugaAvatar(configuratie.personaj, in: radacina)
        }

        private func calculeazaAbateri(_ noduri: [NodJourneyLume3D]) -> [Float] {
            var abatere: Float = 0
            return noduri.enumerated().map { index, nod in
                if nod.areAbatere {
                    let directie: Float = index.isMultiple(of: 2) ? 0.7 : -0.7
                    abatere = min(1.4, max(-1.4, abatere + directie))
                }
                return abatere
            }
        }

        private func adaugaAvatar(_ personaj: Personaj, in radacina: Entity) {
            let avatar = Entity()
            avatar.name = "aventurier"
            let culoareHaina = UIColor(hex: personaj.paleta.primaraActiva ? personaj.paleta.primara.hexValue : 0xE9DDC7)
            let culoarePiele = UIColor(hex: personaj.trasaturi.nuantaPiele?.hexValue ?? 0xDFAE83)
            let culoarePar = personaj.aspect.culoarePrincipalaPar
                .map { UIColor(hex: $0.hexValue) }
                ?? UIColor(personaj.aspect.nuantaPar.culoareSwatch)
            let culoareMantie = UIColor(hex: personaj.paleta.accentActiva ? personaj.paleta.accent.hexValue : 0xB8473F)
            let culoarePantaloni = UIColor(hex: personaj.paleta.secundaraActiva ? personaj.paleta.secundara.hexValue : 0x554A47)
            let culoareLama = UIColor(personaj.aspect.nuantaLama.culoareSwatch)

            let corp = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.56, 0.74, 0.34)), materials: [material(color: culoareHaina)])
            corp.position.y = 0.9
            avatar.addChild(corp)

            let cap = ModelEntity(mesh: .generateSphere(radius: 0.24), materials: [material(color: culoarePiele)])
            cap.position.y = 1.48
            avatar.addChild(cap)

            let par = ModelEntity(mesh: .generateSphere(radius: 0.255), materials: [material(color: culoarePar)])
            par.scale = SIMD3<Float>(1, 0.52, 1)
            par.position = SIMD3<Float>(0, 1.66, 0)
            avatar.addChild(par)

            let mantie = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.66, 0.98, 0.12)), materials: [material(color: culoareMantie)])
            mantie.position = SIMD3<Float>(0, 0.94, 0.23)
            avatar.addChild(mantie)

            for semn in [-1.0, 1.0] {
                let picior = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.18, 0.52, 0.22)), materials: [material(color: culoarePantaloni)])
                picior.position = SIMD3<Float>(Float(semn) * 0.16, 0.29, 0)
                avatar.addChild(picior)
                let cizma = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.22, 0.2, 0.32)), materials: [material(color: UIColor(hex: 0x624936))])
                cizma.position = SIMD3<Float>(Float(semn) * 0.16, 0.08, -0.03)
                avatar.addChild(cizma)
            }

            if personaj.echipament.obiect(in: .armaPrincipala) != nil {
                let maner = ModelEntity(mesh: meshCilindru(inaltime: 0.38, raza: 0.055), materials: [material(color: UIColor(hex: 0x63472F))])
                maner.position = SIMD3<Float>(0.43, 0.72, -0.03)
                avatar.addChild(maner)
                let lama = ModelEntity(mesh: .generateBox(size: SIMD3<Float>(0.09, 0.72, 0.035)), materials: [material(color: culoareLama)])
                lama.position = SIMD3<Float>(0.43, 1.22, -0.03)
                avatar.addChild(lama)
            }

            avatar.position = SIMD3<Float>(0, 0.03, 0.78)
            radacina.addChild(avatar)
        }

        private func adaugaLumina(in ancora: Entity, paleta: PaletaScenaLume3D) {
            luminaDirecta.light.color = paleta.esteIntunecata ? UIColor(hex: 0xD8D6F0) : .white
            luminaDirecta.light.intensity = paleta.esteIntunecata ? 1800 : 2600
            luminaUmplere.light.color = paleta.actiune.uiColor
            luminaUmplere.light.intensity = 350
            luminaUmplere.position = SIMD3<Float>(0, 4, 3)
            if luminaDirecta.parent == nil { ancora.addChild(luminaDirecta) }
            if luminaUmplere.parent == nil { ancora.addChild(luminaUmplere) }
        }

        private func meshCon(inaltime: Float, raza: Float, laturi: Int = 6) -> MeshResource {
            let cheie = "\(inaltime)-\(raza)-\(laturi)"
            if let mesh = cacheConuri[cheie] { return mesh }

            let varf = SIMD3<Float>(0, inaltime / 2, 0)
            let centruBaza = SIMD3<Float>(0, -inaltime / 2, 0)
            let puncte = (0..<laturi).map { index -> SIMD3<Float> in
                let unghi = Float(index) * 2 * .pi / Float(laturi)
                return SIMD3<Float>(cos(unghi) * raza, -inaltime / 2, sin(unghi) * raza)
            }
            var pozitii: [SIMD3<Float>] = []
            var normale: [SIMD3<Float>] = []
            var indexuri: [UInt32] = []

            for index in 0..<laturi {
                let urmator = (index + 1) % laturi
                let centruFata = SIMD3<Float>(
                    (puncte[index].x + puncte[urmator].x) / 3,
                    0,
                    (puncte[index].z + puncte[urmator].z) / 3
                )
                adaugaTriunghiMesh(puncte[index], varf, puncte[urmator], spre: centruFata, in: &pozitii, normale: &normale, indexuri: &indexuri)
                adaugaTriunghiMesh(centruBaza, puncte[urmator], puncte[index], spre: SIMD3<Float>(0, -1, 0), in: &pozitii, normale: &normale, indexuri: &indexuri)
            }

            let mesh = mesh(pozitii: pozitii, normale: normale, indexuri: indexuri, dimensiuneFallback: SIMD3<Float>(raza * 2, inaltime, raza * 2))
            cacheConuri[cheie] = mesh
            return mesh
        }

        private func meshCilindru(inaltime: Float, raza: Float, laturi: Int = 8) -> MeshResource {
            let cheie = "\(inaltime)-\(raza)-\(laturi)"
            if let mesh = cacheCilindri[cheie] { return mesh }

            let puncteJos = (0..<laturi).map { index -> SIMD3<Float> in
                let unghi = Float(index) * 2 * .pi / Float(laturi)
                return SIMD3<Float>(cos(unghi) * raza, -inaltime / 2, sin(unghi) * raza)
            }
            let puncteSus = puncteJos.map { SIMD3<Float>($0.x, inaltime / 2, $0.z) }
            var pozitii: [SIMD3<Float>] = []
            var normale: [SIMD3<Float>] = []
            var indexuri: [UInt32] = []

            for index in 0..<laturi {
                let urmator = (index + 1) % laturi
                let centruFata = SIMD3<Float>(
                    (puncteJos[index].x + puncteJos[urmator].x) / 2,
                    0,
                    (puncteJos[index].z + puncteJos[urmator].z) / 2
                )
                adaugaTriunghiMesh(puncteJos[index], puncteSus[index], puncteSus[urmator], spre: centruFata, in: &pozitii, normale: &normale, indexuri: &indexuri)
                adaugaTriunghiMesh(puncteJos[index], puncteSus[urmator], puncteJos[urmator], spre: centruFata, in: &pozitii, normale: &normale, indexuri: &indexuri)

                let centruSus = SIMD3<Float>(0, inaltime / 2, 0)
                adaugaTriunghiMesh(centruSus, puncteSus[index], puncteSus[urmator], spre: SIMD3<Float>(0, 1, 0), in: &pozitii, normale: &normale, indexuri: &indexuri)
                let centruJos = SIMD3<Float>(0, -inaltime / 2, 0)
                adaugaTriunghiMesh(centruJos, puncteJos[urmator], puncteJos[index], spre: SIMD3<Float>(0, -1, 0), in: &pozitii, normale: &normale, indexuri: &indexuri)
            }

            let mesh = mesh(pozitii: pozitii, normale: normale, indexuri: indexuri, dimensiuneFallback: SIMD3<Float>(raza * 2, inaltime, raza * 2))
            cacheCilindri[cheie] = mesh
            return mesh
        }

        private func adaugaTriunghiMesh(
            _ primul: SIMD3<Float>,
            _ alDoilea: SIMD3<Float>,
            _ alTreilea: SIMD3<Float>,
            spre directie: SIMD3<Float>,
            in pozitii: inout [SIMD3<Float>],
            normale: inout [SIMD3<Float>],
            indexuri: inout [UInt32]
        ) {
            var fata = [primul, alDoilea, alTreilea]
            var normala = simd_cross(fata[1] - fata[0], fata[2] - fata[0])
            if simd_dot(normala, directie) < 0 {
                fata.swapAt(1, 2)
                normala = -normala
            }
            let lungime = simd_length(normala)
            guard lungime > 0 else { return }
            let start = UInt32(pozitii.count)
            let normalaUnitara = normala / lungime
            pozitii.append(contentsOf: fata)
            normale.append(contentsOf: [normalaUnitara, normalaUnitara, normalaUnitara])
            indexuri.append(contentsOf: [start, start + 1, start + 2])
        }

        private func mesh(
            pozitii: [SIMD3<Float>],
            normale: [SIMD3<Float>],
            indexuri: [UInt32],
            dimensiuneFallback: SIMD3<Float>
        ) -> MeshResource {
            var descriptor = MeshDescriptor(name: "geometrie low-poly")
            descriptor.positions = MeshBuffers.Positions(pozitii)
            descriptor.normals = MeshBuffers.Normals(normale)
            descriptor.primitives = .triangles(indexuri)
            descriptor.materials = .allFaces(0)
            return (try? MeshResource.generate(from: [descriptor])) ?? .generateBox(size: dimensiuneFallback)
        }

        private func adaugaTriunghi(
            _ primul: SIMD3<Float>,
            _ alDoilea: SIMD3<Float>,
            _ alTreilea: SIMD3<Float>,
            culoare: CuloareScenaLume3D,
            in parinte: Entity
        ) {
            adaugaTriunghiMesh(primul, alDoilea, alTreilea, culoare: culoare, in: parinte)
        }

        private func adaugaTriunghiOrientat(
            _ primul: SIMD3<Float>,
            _ alDoilea: SIMD3<Float>,
            _ alTreilea: SIMD3<Float>,
            spre directie: SIMD3<Float>,
            culoare: CuloareScenaLume3D,
            in parinte: Entity
        ) {
            let normala = simd_cross(alDoilea - primul, alTreilea - primul)
            if simd_dot(normala, directie) < 0 {
                adaugaTriunghiMesh(primul, alTreilea, alDoilea, culoare: culoare, in: parinte)
            } else {
                adaugaTriunghiMesh(primul, alDoilea, alTreilea, culoare: culoare, in: parinte)
            }
        }

        private func adaugaTriunghiMesh(
            _ primul: SIMD3<Float>,
            _ alDoilea: SIMD3<Float>,
            _ alTreilea: SIMD3<Float>,
            culoare: CuloareScenaLume3D,
            in parinte: Entity
        ) {
            let normala = simd_normalize(simd_cross(alDoilea - primul, alTreilea - primul))
            var descriptor = MeshDescriptor(name: "fațetă")
            descriptor.positions = MeshBuffers.Positions([primul, alDoilea, alTreilea])
            descriptor.normals = MeshBuffers.Normals([normala, normala, normala])
            descriptor.primitives = .triangles([0, 1, 2])
            descriptor.materials = .allFaces(0)
            guard let mesh = try? MeshResource.generate(from: [descriptor]) else { return }
            parinte.addChild(ModelEntity(mesh: mesh, materials: [material(color: culoare.uiColor)]))
        }

        private func material(hex: UInt32) -> SimpleMaterial {
            material(color: UIColor(hex: hex))
        }

        private func material(color: UIColor) -> SimpleMaterial {
            SimpleMaterial(color: color, roughness: 0.9, isMetallic: false)
        }
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }

    convenience init(hex: String) {
        let valoare = UInt32(hex, radix: 16) ?? 0x777777
        self.init(hex: valoare)
    }
}

private extension CodCuloare {
    var hexValue: UInt32 { UInt32(hex, radix: 16) ?? 0x777777 }
}
