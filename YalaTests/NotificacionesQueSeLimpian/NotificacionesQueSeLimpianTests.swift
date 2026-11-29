//
//  NotificacionesQueSeLimpianTests.swift
//  YalaTests
//
//  Avisos que se limpian solos (2.3, pedido de Jürgen del 29-nov). Lo que fija, por gravedad si se rompiera:
//  - lo general entregado se retira al abrir Yala; lo general agendado se queda (los recordatorios siguen saliendo);
//  - el aviso de un borrador pendiente se queda al abrir; el de uno aprobado, rechazado, borrado, unido o resuelto en otro
//    dispositivo se retira, entregado y agendado;
//  - el push del correo se empareja por `mailDraftId`; Apple Pay y Siri, por la entrada de la cola;
//  - grupos, el aviso de la prueba de Pro, los errores del atajo y los avisos viejos sin borrador no se tocan.
//

import Foundation
import Testing
@testable import Yala

@Suite("Avisos que se limpian solos · clasificar y decidir")
struct NotificacionesQueSeLimpianTests {

    typealias L = NotificacionesQueSeLimpian
    typealias Aviso = NotificacionesQueSeLimpian.Aviso

    private let prueba = "proTrialChargeReminder"
    private let applePayID = UUID()
    private var refApplePay: String { L.referenciaApplePay(applePayID) }

    private func general(_ id: String, entregado: Bool = true, deepLink: String? = "statistics") -> Aviso {
        Aviso(id: id, deepLink: deepLink, entregado: entregado)
    }

    private func deApplePay(entregado: Bool = true) -> Aviso {
        Aviso(id: L.identificador(referencia: refApplePay), deepLink: "inbox", pendiente: refApplePay, entregado: entregado)
    }

    private func deCorreo(_ id: String) -> Aviso {
        Aviso(id: "apns-\(id)", deepLink: "inbox/mail/\(id)", correo: id, esRemoto: true, entregado: true)
    }

    // MARK: Generales

    @Test func generalEntregada_seBorraAlAbrir() {
        let avisos = [general("notification-1"), general("ab12-3", deepLink: "recordsStandalone"),
                      general("spDailySummary_20261129", deepLink: "scheduledPayments")]
        #expect(Set(L.alAbrir(avisos, pendientes: [], vinculos: .init())) == Set(avisos.map(\.id)))
    }

    @Test func generalAgendada_seQueda() {
        let agendado = general("ab12-3", entregado: false, deepLink: "recordsStandalone")
        #expect(L.alAbrir([agendado], pendientes: [], vinculos: .init()).isEmpty)
    }

    @Test func generalSinEnlace_tambienSeBorra() {
        #expect(L.alAbrir([general("notification-x", deepLink: nil)], pendientes: [], vinculos: .init()) == ["notification-x"])
    }

    @Test func trasUnCambio_lasGeneralesEsperan() {
        #expect(L.trasCambio([general("notification-1")], pendientes: [], vinculos: .init()).isEmpty)
    }

    // MARK: De un borrador

    @Test func borradorPendiente_suAvisoSeQuedaAlAbrir() {
        let vinculos = L.Vinculos(pendientes: [refApplePay: ["k1"]])
        #expect(L.alAbrir([deApplePay()], pendientes: ["k1"], vinculos: vinculos).isEmpty)
    }

    @Test(arguments: ["aprobado", "rechazado", "eliminado", "unido", "resuelto en otro dispositivo"])
    func borradorQueYaNoEstaPendiente_suAvisoSeBorra(_ motivo: String) {
        // Para la limpieza todos son lo mismo: la clave ya no está entre los pendientes.
        let vinculos = L.Vinculos(pendientes: [refApplePay: ["k1"]])
        #expect(L.alAbrir([deApplePay()], pendientes: ["k2"], vinculos: vinculos) == [deApplePay().id], "\(motivo)")
        #expect(L.trasCambio([deApplePay()], pendientes: ["k2"], vinculos: vinculos) == [deApplePay().id], "\(motivo)")
    }

    @Test func avisoAgendadoDeUnBorradorResuelto_tambienSeBorra() {
        let vinculos = L.Vinculos(pendientes: [refApplePay: ["k1"]])
        #expect(L.trasCambio([deApplePay(entregado: false)], pendientes: [], vinculos: vinculos) == [deApplePay().id])
    }

    @Test func applePayQueLaAppNoRecogio_seQueda() {
        // El pago está en la cola y el borrador aún no existe: no se sabe de qué borrador es.
        #expect(L.alAbrir([deApplePay()], pendientes: [], vinculos: .init()).isEmpty)
    }

    @Test func pushDelCorreo_seEmparejaPorMailDraftId() {
        let vinculos = L.Vinculos(correos: ["m-1": "k-mail"])
        #expect(L.alAbrir([deCorreo("M-1")], pendientes: ["k-mail"], vinculos: vinculos).isEmpty)
        #expect(L.alAbrir([deCorreo("M-1")], pendientes: [], vinculos: vinculos) == ["apns-M-1"])
        #expect(L.alAbrir([deCorreo("m-2")], pendientes: [], vinculos: vinculos).isEmpty, "correo creado en otro teléfono")
    }

    @Test func dosAvisosDelMismoBorrador_seBorranLosDos() {
        let mismo = Aviso(id: "draft-k1-otra", claveBorrador: "k1", entregado: true)
        let porClave = Aviso(id: "draft-k1", claveBorrador: "k1", entregado: true)
        #expect(Set(L.trasCambio([mismo, porClave], pendientes: [], vinculos: .init())) == ["draft-k1-otra", "draft-k1"])
        #expect(Set(L.deBorradores(["k1"], en: [mismo, porClave], vinculos: .init())) == ["draft-k1-otra", "draft-k1"])
    }

    @Test func siriConVariosBorradores_seQuedaMientrasQuedeUnoPendiente() {
        let ref = L.referenciaSiri(UUID())
        let siri = Aviso(id: L.identificador(referencia: ref), deepLink: "inbox", pendiente: ref, entregado: true)
        let vinculos = L.Vinculos(pendientes: [ref: ["k1", "k2"]])
        #expect(L.alAbrir([siri], pendientes: ["k2"], vinculos: vinculos).isEmpty)
        #expect(L.alAbrir([siri], pendientes: [], vinculos: vinculos) == [siri.id])
    }

    @Test func alTocarUnBorrador_seBorraSuAvisoAunqueSigaPendiente() {
        // Guardarlo editado: sigue pendiente, pero ya se interactuó con él.
        let vinculos = L.Vinculos(pendientes: [refApplePay: ["k1"]])
        #expect(L.deBorradores(["k1"], en: [deApplePay(), general("notification-1")], vinculos: vinculos)
            == [deApplePay().id])
        #expect(L.deBorradores(["k9"], en: [deApplePay()], vinculos: vinculos).isEmpty)
    }

    // MARK: Intocables

    @Test func gruposPruebaDeProErroresDelAtajoYViejos_noSeTocan() {
        let avisos = [
            Aviso(id: "notification-g", deepLink: "groups/\(UUID().uuidString)", entregado: true),
            Aviso(id: prueba, entregado: true),
            Aviso(id: "notification-e", tipo: L.tipoErrorAtajo, entregado: true),
            Aviso(id: "notification-a", deepLink: "activate-full", entregado: true),
            Aviso(id: "bank-notice-test-1", entregado: true),
            Aviso(id: "notification-viejo", deepLink: "inbox", entregado: true),
            Aviso(id: "apns-grupos", esRemoto: true, entregado: true),
        ]
        #expect(L.alAbrir(avisos, pendientes: [], vinculos: .init(), intocables: [prueba]).isEmpty)
        #expect(L.trasCambio(avisos, pendientes: [], vinculos: .init(), intocables: [prueba]).isEmpty)
        #expect(L.deBorradores(["k1"], en: avisos, vinculos: .init(), intocables: [prueba]).isEmpty)
    }

    @Test func grupoDeBorrador_conEnlaceDeGrupos_ganaGrupos() {
        let aviso = Aviso(id: "x", deepLink: "groups/abc", claveBorrador: "k1", entregado: true)
        #expect(L.clasificar(aviso) == .intocable)
    }
}

@Suite("Avisos que se limpian solos · claves y vínculos", .serialized)
struct NotificacionesQueSeLimpianVinculosTests {

    @Test func claveDeBorrador_esExactaYEstable() {
        let fecha = Date(timeIntervalSinceReferenceDate: 786_000_123.456789)
        #expect(ClaveBorrador.de(fecha) == ClaveBorrador.de(Date(timeIntervalSinceReferenceDate: 786_000_123.456789)))
        #expect(ClaveBorrador.de(fecha) != ClaveBorrador.de(fecha.addingTimeInterval(0.000001)))
    }

    @Test func claveDelCorreo_casaConElLocalizador() {
        // `NotificationService` traduce el Localizador del aviso del banco a claves: el mismo instante, la misma clave.
        let defaults = testDefaults(suiteName: "test.avisosLimpian.\(UUID().uuidString)")!
        let creado = Date(timeIntervalSinceReferenceDate: 786_000_000.25)
        AvisoBancoPush.Localizador.apuntar(mailDraftID: "ABC", createdAt: creado, defaults: defaults)
        let guardado = AvisoBancoPush.Localizador.createdAt(mailDraftID: "abc", defaults: defaults)
        #expect(guardado.map(ClaveBorrador.de) == ClaveBorrador.de(creado))
    }

    @Test func vinculos_seAcumulanPorEntradaYSeBorran() {
        let defaults = testDefaults(suiteName: "test.avisosLimpian.\(UUID().uuidString)")!
        VinculosDeAvisos.apuntar(referencia: "Siri:AB", claves: ["k1"], defaults: defaults)
        VinculosDeAvisos.apuntar(referencia: "siri:ab", claves: ["k2", "k1"], defaults: defaults)
        #expect(VinculosDeAvisos.pendientes(defaults: defaults)["siri:ab"] == ["k1", "k2"])
        VinculosDeAvisos.borrar(defaults: defaults)
        #expect(VinculosDeAvisos.pendientes(defaults: defaults).isEmpty)
    }

    @Test func vinculos_guardanComoMuchoElLimite() {
        let defaults = testDefaults(suiteName: "test.avisosLimpian.\(UUID().uuidString)")!
        for i in 0..<(VinculosDeAvisos.limite + 5) {
            VinculosDeAvisos.apuntar(referencia: "applePay:\(i)", claves: ["k\(i)"], defaults: defaults)
        }
        #expect(VinculosDeAvisos.pendientes(defaults: defaults).count == VinculosDeAvisos.limite)
    }

    @Test func tarjetasConocidas_normalizanYSeBorran() {
        let defaults = testDefaults(suiteName: "test.avisosLimpian.\(UUID().uuidString)")!
        let cuenta = UUID()
        TarjetasConocidas.apuntar(tarjeta: "  Interbank   Visa ", cuenta: cuenta, defaults: defaults)
        #expect(TarjetasConocidas.cuenta(de: "interbank visa", defaults: defaults) == cuenta)
        #expect(TarjetasConocidas.cuenta(de: "BCP", defaults: defaults) == nil)
        TarjetasConocidas.borrar(defaults: defaults)
        #expect(TarjetasConocidas.cuenta(de: "interbank visa", defaults: defaults) == nil)
    }
}
