//
//  AvisosDesdeNubeTests.swift
//  YalaTests
//
//  YAL-599: la hora o el encendido de un aviso que cambian en la web o en otro iPhone llegan por la nube y se
//  reprograman sin abrir Ajustes › Notificaciones. Qué se reprograma lo decide `AvisosDesdeNube.plan`, sobre la huella.
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct AvisosDesdeNubeTests {

    private static func huella(activo: Bool = true, hora: Int = 20, minuto: Int = 0, dias: String? = nil,
                               nombre: String = "Fin del día") -> HuellaAvisoProgramado {
        HuellaAvisoProgramado(isActive: activo, hour: hora, minute: minuto, typeRaw: "custom", weekdaysRaw: dias,
                              configurationData: nil, name: nombre, text: "¿Anotaste todo?")
    }

    private let a = UUID()
    private let b = UUID()

    // MARK: - El plan

    @Test func sinHuellaPrevia_reprogramaTodos() {
        let plan = AvisosDesdeNube.plan(antes: nil, ahora: [a: Self.huella(), b: Self.huella(activo: false)])
        #expect(plan.reprogramar == [a, b])
        #expect(plan.retirar.isEmpty)
    }

    @Test func sinCambios_noHaceNada() {
        let mismas = [a: Self.huella(), b: Self.huella(hora: 13)]
        #expect(AvisosDesdeNube.plan(antes: mismas, ahora: mismas).estaVacio)
    }

    @Test func cambioDeHora_reprogramaSoloEseAviso() {
        let plan = AvisosDesdeNube.plan(antes: [a: Self.huella(), b: Self.huella(hora: 13)],
                                        ahora: [a: Self.huella(hora: 21, minuto: 30), b: Self.huella(hora: 13)])
        #expect(plan.reprogramar == [a])
        #expect(plan.retirar.isEmpty)
    }

    @Test func apagadoDesdeLaNube_entraParaCancelarlo() {
        let plan = AvisosDesdeNube.plan(antes: [a: Self.huella()], ahora: [a: Self.huella(activo: false)])
        #expect(plan.reprogramar == [a])
    }

    @Test func cambioDeDiasOTexto_tambienReprograma() {
        let antes = [a: Self.huella(), b: Self.huella()]
        let ahora = [a: Self.huella(dias: "2,3"), b: Self.huella(nombre: "Almuerzo")]
        #expect(AvisosDesdeNube.plan(antes: antes, ahora: ahora).reprogramar == [a, b])
    }

    @Test func avisoBorradoEnOtroDispositivo_seRetira() {
        let plan = AvisosDesdeNube.plan(antes: [a: Self.huella(), b: Self.huella()], ahora: [a: Self.huella()])
        #expect(plan.reprogramar.isEmpty)
        #expect(plan.retirar == [b])
    }

    @Test func avisoNuevoDesdeLaNube_seProgramaAunqueHubieraHuella() {
        let plan = AvisosDesdeNube.plan(antes: [a: Self.huella()], ahora: [a: Self.huella(), b: Self.huella()])
        #expect(plan.reprogramar == [b])
    }

    // MARK: - La huella sale del modelo

    @Test func laHuellaDelModeloCambiaConHoraYEncendido() {
        let item = NotificationItem(name: "Fin del día", text: "x", hour: 20, minute: 0, type: .custom)
        let antes = item.huellaProgramada
        item.hour = 21
        #expect(item.huellaProgramada != antes)
        item.hour = 20
        #expect(item.huellaProgramada == antes)
        item.isActive = false
        #expect(item.huellaProgramada != antes)
    }

    // MARK: - Cableado: los dos caminos por los que baja un cambio reprograman

    private static let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    private static func fuente(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appending(path: ruta), encoding: .utf8)
    }

    @Test func modoNubeYEspejoDeICloud_reprogramanTrasAplicar() throws {
        let boot = try Self.fuente("Yala/App/AppBootstrapper.swift")
        // Modo Nube: observador propio de `.cloudSyncAppliedRemoteChanges`, instalado con los del ciclo de vida.
        let nube = try #require(boot.range(of: "private func observeCloudChangesForReminders()"))
        let trasNube = boot[nube.upperBound...].prefix(400)
        #expect(trasNube.contains("forName: .cloudSyncAppliedRemoteChanges"))
        #expect(trasNube.contains("reprogramarAvisosTrasCambioRemoto()"))
        let instalacion = try #require(boot.range(of: "observeTransactionsImportedFromSync()\n"))
        #expect(boot[instalacion.upperBound...].prefix(300).contains("observeCloudChangesForReminders()"))
        // Espejo de iCloud: el borde final del aviso de cambio remoto.
        let espejo = try #require(boot.range(of: "forName: .NSPersistentStoreRemoteChange"))
        let trasEspejo = boot[espejo.upperBound...].prefix(4000)
        #expect(trasEspejo.contains("reprogramarAvisosTrasCambioRemoto()"))
    }

    @Test func laReprogramacionVaAvisoPorAviso_noBorraLosPagosNiLosGrupos() throws {
        let servicio = try Self.fuente("Yala/Services/NotificationService.swift")
        let inicio = try #require(servicio.range(of: "func reprogramarAvisosCambiadosDesdeLaNube"))
        let cuerpo = servicio[inicio.upperBound...].prefix(2500)
        #expect(cuerpo.contains("await scheduleNotification(for: item)"))
        #expect(!cuerpo.contains("rescheduleAllNotifications"))
        #expect(!cuerpo.contains("removeAllPendingNotificationRequests"))
    }
}
