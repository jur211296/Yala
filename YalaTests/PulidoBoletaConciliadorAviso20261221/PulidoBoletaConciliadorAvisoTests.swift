//
//  PulidoBoletaConciliadorAvisoTests.swift
//  YalaTests
//
//  Tanda del 21-dic-2026: tres detalles de la hoja de la línea de «Dividir una boleta» (YAL-667), la deuda en positivo al
//  cerrar el conciliador de una tarjeta (YAL-617) y el aviso propio de los préstamos con personas (YAL-127). Cada regla
//  nombra el mutante que la pone en rojo.
//

import Foundation
import Testing
import UserNotifications

@testable import Yala

private enum Repo {
    static let raiz: URL = {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<3 { url.deleteLastPathComponent() }
        return url
    }()

    static func texto(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appending(path: ruta), encoding: .utf8)
    }

    static let idiomas = ["de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl", "pt",
                          "pt-BR", "pt-PT", "zh-Hans"]

    static func tabla(_ nombre: String, _ idioma: String) throws -> [String: String] {
        let url = raiz.appending(path: "Yala/Resources/\(idioma).lproj/\(nombre).strings")
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
        return try #require(plist as? [String: String])
    }
}

// MARK: - Boleta (YAL-667)

struct PulidoBoletaHojaLineaTests {

    /// Mutante: volver a `lineCents / portions` → S/ 48.00 entre 7 dice 6.85.
    @Test func porPorcion_redondeaAlCentimoMasCercano() {
        #expect(DividirBoletaLineaTexto.centsPerPortion(lineCents: 4_800, portions: 7) == 686)
        #expect(DividirBoletaLineaTexto.centsPerPortion(lineCents: 1_000, portions: 3) == 333)
        #expect(DividirBoletaLineaTexto.centsPerPortion(lineCents: 2_400, portions: 4) == 600)
        #expect(DividirBoletaLineaTexto.centsPerPortion(lineCents: 4_800, portions: 0) == 0)
    }

    @Test func porcentaje_vaSegunElIdioma() {
        #expect(DividirBoletaLineaTexto.percent(units: 10_000, locale: Locale(identifier: "en_US")) == "100%")
        #expect(DividirBoletaLineaTexto.percent(units: 10_000, locale: Locale(identifier: "es_ES")) == "100\u{00A0}%")
        #expect(DividirBoletaLineaTexto.percent(units: 3_333, locale: Locale(identifier: "en_US")) == "33.33%")
        #expect(DividirBoletaLineaTexto.percent(units: 1_250, locale: Locale(identifier: "de_DE")) == "12,5\u{00A0}%")
    }

    /// Mutante: volver a `"\(número) %"` → el «%» puede caer solo a la línea siguiente.
    @Test func porcentaje_nuncaLlevaUnEspacioQueSeParta() {
        for idioma in Repo.idiomas {
            let texto = DividirBoletaLineaTexto.percent(units: 10_000, locale: Locale(identifier: idioma))
            #expect(!texto.contains(" "), "\(idioma): «\(texto)»")
            #expect(texto.contains("100"), "\(idioma): «\(texto)»")
        }
    }

    /// La hoja usa las dos cifras de arriba, y el botón de repartir se alinea a la izquierda en dos líneas.
    @Test func laHoja_usaEsasCifrasYAlineaElBoton() throws {
        let codigo = try Repo.texto("Yala/App/Views/DividirBoleta/DividirBoletaLineaSheet.swift")
        #expect(codigo.contains("DividirBoletaLineaTexto.centsPerPortion(lineCents: lineCents, portions: total)"))
        #expect(codigo.contains("DividirBoletaLineaTexto.percent(units: units, locale:"))
        let desde = try #require(codigo.range(of: "Label(L10n.DividirBoleta.lineFillEmpty"))
        let hasta = try #require(codigo.range(of: "dividir_boleta_linea_repartir_vacios"))
        #expect(codigo[desde.lowerBound..<hasta.lowerBound].contains(".multilineTextAlignment(.leading)"))
    }
}

// MARK: - Conciliador (YAL-617)

struct PulidoConciliadorDeudaTests {

    private func quedo(_ saldo: Double, tarjeta: Bool, bandeja: Bool = false) -> String {
        ConciliadorTexto.listoComoQuedo(saldo, esTarjeta: tarjeta, aBandeja: bandeja) { String(format: "S/ %.2f", $0) }
    }

    /// Mutante: quitar la rama de la deuda → la tarjeta vuelve a decir «Saldo en Yala: S/ -584.90».
    @Test func laTarjetaQueDebe_diceSuDeudaEnPositivo() {
        #expect(quedo(-584.90, tarjeta: true) == ConciliadorTexto.listoDeuda("S/ 584.90"))
        #expect(quedo(-584.90, tarjeta: true, bandeja: true) == ConciliadorTexto.listoDeudaBandeja("S/ 584.90"))
        #expect(ConciliadorTexto.listoDeuda("X") != ConciliadorTexto.listoSaldo("X"))
    }

    /// Mutante: aplicar la deuda a cualquier cuenta en negativo → la de débito deja de decir su saldo.
    @Test func laCuentaDeDebito_yLaTarjetaAFavorOACero_dicenSuSaldo() {
        #expect(quedo(-20, tarjeta: false) == ConciliadorTexto.listoSaldo("S/ -20.00"))
        #expect(quedo(1_250, tarjeta: false, bandeja: true) == ConciliadorTexto.listoSaldoBandeja("S/ 1250.00"))
        #expect(quedo(35, tarjeta: true) == ConciliadorTexto.listoSaldo("S/ 35.00"))
        #expect(quedo(0, tarjeta: true) == ConciliadorTexto.listoSaldo("S/ 0.00"))
    }

    @Test func losTextosEnEspanol_ySuHuecoEnLosDieciseisIdiomas() throws {
        let es = try Repo.tabla("Localizable", "es")
        #expect(es["conciliador.done.debt"] == "Tu deuda en Yala: %@.")
        #expect(es["conciliador.done.balance"] == "Saldo en Yala: %@.")
        for idioma in Repo.idiomas {
            let tabla = try Repo.tabla("Localizable", idioma)
            for clave in ["conciliador.done.debt", "conciliador.done.debtInbox"] {
                let texto = try #require(tabla[clave], "\(idioma): falta \(clave)")
                #expect(texto.components(separatedBy: "%@").count == 2, "\(idioma): «\(texto)»")
            }
        }
    }

    /// El cierre por moneda y el de una sola moneda pasan por la misma frase.
    @Test func elCierre_noEscribeElSaldoPorSuCuenta() throws {
        let codigo = try Repo.texto("Yala/App/Views/Accounts/Conciliador/ConciliadorListoView.swift")
        #expect(!codigo.contains("ConciliadorTexto.listoSaldo("))
        #expect(!codigo.contains("ConciliadorTexto.listoSaldoBandeja("))
        #expect(codigo.components(separatedBy: "comoQuedo(").count == 4)
    }
}

// MARK: - Aviso de préstamo con una persona (YAL-127)

@MainActor
struct AvisoPrestamoPersonaTests {

    private let ahora = Date(timeIntervalSinceReferenceDate: 820_000_000)

    private func prestamo(diasHastaLaFecha dias: Int) -> PrestamosLogic.Prestamo {
        PrestamosLogic.Prestamo(
            id: UUID(), sentido: .lePreste, montoCentimos: 50_000, abonadoCentimos: 15_000, divisa: "PEN",
            fecha: ahora.addingTimeInterval(-86_400), fechaAcordada: ahora.addingTimeInterval(Double(dias) * 86_400),
            recordarme: true, nota: nil, abonos: [])
    }

    private func ajustes(prestamos: Bool = true, grupos: Bool = true, general: Bool = true) -> Ajustes24 {
        var a = Ajustes24.deFabrica
        a.general = general
        a.interruptores[.prestamos] = prestamos
        a.interruptores[.grupos] = grupos
        return a
    }

    @Test func tieneSuTipo_conSuInterruptor_yNoSuena() {
        #expect(TipoAviso24.prestamoPersona.interruptor == .prestamos)
        #expect(TipoAviso24.allCases.filter { $0.interruptor == .prestamos } == [.prestamoPersona])
        #expect(TipoAviso24.prestamoPersona.nivel == .saber)
        #expect(!TipoAviso24.prestamoPersona.suena)
        #expect(TipoAviso24.prestamoPersona.seGuardaEnAvisos)
        #expect(!TipoAviso24.prestamoPersona.vaEnPendientes)
    }

    /// Mutante: programarlo como `.grupoTePagaron` → apagarlo no lo quita.
    @Test func apagarLosPrestamos_losRetira_yApagarGruposNo() {
        let servicio = GroupSettlementReminderService(tracker: .shared)
        var ultimo: (programar: [String], retirar: [String]) = ([], [])
        servicio.prestamosOverride = { ultimo = ($0.map(\.id), $1) }
        let uno = prestamo(diasHastaLaFecha: 5)
        let id = GroupSettlementReminderService.idPrestamo(uno.id)

        servicio.sincronizarPrestamos([uno], persona: "Diego", grupoID: UUID(), ahora: ahora, ajustes: ajustes())
        #expect(ultimo.programar == [id])
        servicio.sincronizarPrestamos([uno], persona: "Diego", grupoID: UUID(), ahora: ahora,
                                      ajustes: ajustes(grupos: false))
        #expect(ultimo.programar == [id])
        servicio.sincronizarPrestamos([uno], persona: "Diego", grupoID: UUID(), ahora: ahora,
                                      ajustes: ajustes(prestamos: false))
        #expect(ultimo.programar.isEmpty)
        #expect(ultimo.retirar == [id])
        servicio.sincronizarPrestamos([uno], persona: "Diego", grupoID: UUID(), ahora: ahora,
                                      ajustes: ajustes(general: false))
        #expect(ultimo.programar.isEmpty)
    }

    /// Mutante: dejar `"deepLink": "compartido"` → el toque no lleva a la persona.
    @Test func laNotificacion_llevaSuTipoYAbreLaFichaDeLaPersona() throws {
        let grupoID = UUID()
        let item = GroupSettlementReminderService.ProgramacionPrestamo(
            id: "prestamo-x", fecha: ahora, titulo: "Diego", cuerpo: "Te debe")
        let content = GroupSettlementReminderService.contenidoPrestamo(item, grupoID: grupoID, interrupcion: .pasivo)
        #expect(content.sound == nil)
        #expect(content.userInfo.values.contains { ($0 as? String) == TipoAviso24.prestamoPersona.rawValue })
        let enlace = try #require(content.userInfo["deepLink"] as? String)
        #expect(AlertDeepLink.person.id(fromDeepLink: enlace) == grupoID)
        #expect(NotificationService.parseDestination(enlace) == .groups)
    }

    /// Los avisos ya programados o guardados con el enlace viejo abren Compartido; antes no abrían nada.
    @Test func elEnlaceViejo_abreCompartido() {
        #expect(NotificationService.parseDestination("compartido") == .groups)
        #expect(AlertDeepLink.person.id(fromDeepLink: "compartido") == nil)
        #expect(NotificationService.parseDestination("compartido/no-es-un-id") == nil)
    }

    /// La ficha se busca por la fila de persona, también a mano, y nunca por un grupo normal donde esté.
    @Test func laPersona_seEncuentraPorSuGrupoPersona() {
        let diego = CompartidoPersonasLogic.Person(
            id: "d", name: "Diego", groupNames: [], netByCurrency: [:],
            memberships: [.init(groupKey: "viaje", memberID: "1", isPerson: false),
                          .init(groupKey: "zona-diego", memberID: "2", isPerson: true)])
        let gente = CompartidoPersonasLogic.Result(active: [], settled: [diego])
        #expect(gente.person(groupKey: "zona-diego") == diego)
        #expect(gente.person(groupKey: "viaje") == nil)
        #expect(gente.person(groupKey: "otra") == nil)
    }

    @Test func elAjuste_seGuarda_yNaceEncendido() throws {
        let suite = "PulidoAvisoPrestamo-\(UUID().uuidString)"
        let defaults = try #require(testDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(Ajustes24Almacen.leer(defaults).estaEncendido(.prestamos))
        Ajustes24Almacen.guardar(.prestamos, false, defaults)
        #expect(!Ajustes24Almacen.leer(defaults).estaEncendido(.prestamos))
        #expect(Ajustes24Almacen.leer(defaults).estaEncendido(.tarjeta))
    }

    @Test func elInterruptor_tieneSuTextoEnLosDieciseisIdiomas() throws {
        for idioma in Repo.idiomas {
            let tabla = try Repo.tabla("Avisos24", idioma)
            for clave in ["avisos24.ajustes.prestamos", "avisos24.ajustes.prestamos.detalle"] {
                #expect(tabla[clave]?.isEmpty == false, "\(idioma): falta \(clave)")
            }
        }
    }

    /// Cambiar el ajuste vuelve a sincronizar lo programado, y volver a la app también.
    @Test func cambiarElAjuste_yVolverALaApp_resincronizan() throws {
        let ajustes = try Repo.texto("Yala/App/ViewModels/NotificationsSettingsViewModel.swift")
        #expect(ajustes.contains("reprogramarPorAjustes24(items: items, context: modelContext)"))
        let avisos = try Repo.texto("Yala/Services/NotificationService.swift")
        let desde = try #require(avisos.range(of: "func reprogramarPorAjustes24(")).upperBound
        let hasta = try #require(avisos.range(of: "\n    }\n", range: desde..<avisos.endIndex)).lowerBound
        #expect(avisos[desde..<hasta].contains("sincronizarTodosLosPrestamos(context: context)"))
        let servicio = try Repo.texto("Yala/Services/Groups/GroupSettlementReminderService.swift")
        #expect(servicio.contains("sincronizarTodosLosPrestamos(context: modelContext, now: now)"))
    }
}
