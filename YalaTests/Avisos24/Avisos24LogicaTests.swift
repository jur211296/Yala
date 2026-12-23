//
//  Avisos24LogicaTests.swift
//  YalaTests
//
//  Notificaciones 2.4, parte 1: qué suena, qué va a la Bandeja, el silencio con sus bordes, la migración y «Aprobar»
//  solo con el borrador completo.
//

import Foundation
import Testing
@testable import Yala

struct Avisos24LogicaTests {

    /// Lima: sin horario de verano, así las horas del día son las del reloj.
    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    private static func hora(_ h: Int, _ m: Int, dia: Int = 8) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: 12, day: dia, hour: h, minute: m)) ?? .now
    }

    private static func suena(_ d: DecisionAviso24) -> Bool {
        if case .ahora(let i) = d { return i != .pasivo }
        return false
    }

    // MARK: - El día del artifact: suenan 8, no 14

    /// Los 15 eventos del día de la propuesta (`docs/propuestas/notificaciones-2-4/index.html`, `DAY`). Hasta 2.3 sonaban
    /// 14; con B1 y los ajustes de fábrica, 8. Grupos y deudas encendidos: es lo que trae una instalación nueva.
    @Test func elDiaDelArtifact_suenanOcho() {
        let eventos: [(TipoAviso24, Date)] = [
            (.captura, Self.hora(8, 42)),
            (.resumenPagos, Self.hora(9, 0)),
            (.pagoAutomatico, Self.hora(9, 15)),
            (.venceHoy, Self.hora(9, 16)),
            (.tarjeta, Self.hora(10, 0)),
            (.banco, Self.hora(13, 5)),
            (.recordatorioLibre, Self.hora(13, 30)), // «Hora de comer»
            (.grupoTeToca, Self.hora(16, 20)),
            (.presupuestoParcial, Self.hora(18, 0)),
            (.grupoSolicitud, Self.hora(19, 10)),
            (.recordatorio, Self.hora(20, 0)), // «Si hoy no anotaste nada»
            (.informe, Self.hora(21, 0)),
            (.deuda, Self.hora(22, 10)),
            (.grupoTePagaron, Self.hora(23, 40)),
            (.grupoActividad, Self.hora(1, 15, dia: 9)),
        ]
        let decisiones = eventos.map {
            DecidirAviso24.decidir($0.0, ajustes: .deFabrica, ahora: $0.1, calendar: Self.calendario)
        }
        #expect(eventos.count == 15)
        #expect(decisiones.filter(Self.suena).count == 8)
        // La deuda de las 22:10 no se pierde: espera a las 7:00 y llega sin sonar.
        #expect(decisiones[12] == .aplazado(hasta: Self.hora(7, 0, dia: 9)))
    }

    @Test func loInformativo_vaALaBandejaSinSonar() {
        for tipo in [TipoAviso24.informe, .presupuestoParcial, .grupoActividad, .grupoTePagaron, .venceProximo,
                     .resumenPagos, .recordatorioLibre, .grupoPresupuesto, .prestamoPersona] {
            #expect(DecidirAviso24.decidir(tipo, ajustes: .deFabrica, ahora: Self.hora(12, 0),
                                           calendar: Self.calendario) == .ahora(.pasivo), "\(tipo)")
        }
    }

    @Test func loQuePideAlgo_suena_yLoQueVencePasaElEnfoque() {
        for tipo in [TipoAviso24.captura, .banco, .pagoAutomatico, .tarjeta, .grupoSolicitud, .grupoTeToca, .deuda,
                     .presupuestoSuperado, .pruebaPro, .errorAtajo] {
            #expect(DecidirAviso24.decidir(tipo, ajustes: .deFabrica, ahora: Self.hora(12, 0),
                                           calendar: Self.calendario) == .ahora(.activo), "\(tipo)")
        }
        for tipo in [TipoAviso24.venceHoy, .vencido] {
            #expect(DecidirAviso24.decidir(tipo, ajustes: .deFabrica, ahora: Self.hora(12, 0),
                                           calendar: Self.calendario) == .ahora(.urgente))
        }
    }

    @Test func elGeneralApagado_noMandaNada() {
        var ajustes = Ajustes24.deFabrica
        ajustes.general = false
        for tipo in TipoAviso24.allCases {
            #expect(DecidirAviso24.decidir(tipo, ajustes: ajustes, ahora: Self.hora(12, 0), calendar: Self.calendario)
                    == .noSeManda, "\(tipo)")
            #expect(DecidirAviso24.programado(tipo, para: Self.hora(12, 0), ajustes: ajustes,
                                              calendar: Self.calendario) == nil, "\(tipo)")
        }
    }

    @Test func cadaInterruptor_apagaLoSuyo_yNadaMas() {
        for interruptor in Interruptor24.allCases {
            var ajustes = Ajustes24.deFabrica
            ajustes.interruptores[interruptor] = false
            for tipo in TipoAviso24.allCases {
                let decision = DecidirAviso24.decidir(tipo, ajustes: ajustes, ahora: Self.hora(12, 0),
                                                      calendar: Self.calendario)
                #expect((decision == .noSeManda) == (tipo.interruptor == interruptor), "\(interruptor) · \(tipo)")
            }
        }
    }

    // MARK: - Silencio: bordes

    @Test func silencio_bordes() {
        let s = Silencio24.deFabrica
        #expect(!s.contiene(Self.hora(21, 59), calendar: Self.calendario))
        #expect(s.contiene(Self.hora(22, 0), calendar: Self.calendario))
        #expect(s.contiene(Self.hora(0, 0), calendar: Self.calendario))
        #expect(s.contiene(Self.hora(6, 59), calendar: Self.calendario))
        #expect(!s.contiene(Self.hora(7, 0), calendar: Self.calendario))
    }

    @Test func silencio_loDeLaNoche_llegaALas7SinSonar_conCambioDeDia() {
        let antesDeMedianoche = DecidirAviso24.decidir(.grupoSolicitud, ajustes: .deFabrica, ahora: Self.hora(23, 30),
                                                       calendar: Self.calendario)
        #expect(antesDeMedianoche == .aplazado(hasta: Self.hora(7, 0, dia: 9)))
        let deMadrugada = DecidirAviso24.decidir(.grupoSolicitud, ajustes: .deFabrica, ahora: Self.hora(6, 59, dia: 9),
                                                 calendar: Self.calendario)
        #expect(deMadrugada == .aplazado(hasta: Self.hora(7, 0, dia: 9)))
        #expect(DecidirAviso24.decidir(.grupoSolicitud, ajustes: .deFabrica, ahora: Self.hora(7, 0, dia: 9),
                                       calendar: Self.calendario) == .ahora(.activo))
        #expect(DecidirAviso24.decidir(.grupoSolicitud, ajustes: .deFabrica, ahora: Self.hora(21, 59),
                                       calendar: Self.calendario) == .ahora(.activo))
        // Ni el vencimiento suena de noche: espera a la mañana.
        #expect(DecidirAviso24.decidir(.vencido, ajustes: .deFabrica, ahora: Self.hora(22, 0),
                                       calendar: Self.calendario) == .aplazado(hasta: Self.hora(7, 0, dia: 9)))
    }

    @Test func silencio_apagado_suenaACualquierHora() {
        var ajustes = Ajustes24.deFabrica
        ajustes.silencio.encendido = false
        #expect(DecidirAviso24.decidir(.deuda, ajustes: ajustes, ahora: Self.hora(23, 0), calendar: Self.calendario)
                == .ahora(.activo))
    }

    @Test func silencio_deDia_sinCruzarMedianoche() {
        let s = Silencio24(encendido: true, desde: 13 * 60, hasta: 15 * 60)
        #expect(!s.contiene(Self.hora(12, 59), calendar: Self.calendario))
        #expect(s.contiene(Self.hora(13, 0), calendar: Self.calendario))
        #expect(!s.contiene(Self.hora(15, 0), calendar: Self.calendario))
        #expect(s.fin(despuesDe: Self.hora(14, 0), calendar: Self.calendario) == Self.hora(15, 0))
    }

    @Test func programado_dentroDelSilencio_seCorreAlFinalSinSonar() {
        let p = DecidirAviso24.programado(.tarjeta, para: Self.hora(23, 0), ajustes: .deFabrica,
                                          calendar: Self.calendario)
        #expect(p?.fecha == Self.hora(7, 0, dia: 9))
        #expect(p?.interrupcion == .pasivo)
        let deDia = DecidirAviso24.programado(.tarjeta, para: Self.hora(10, 0), ajustes: .deFabrica,
                                              calendar: Self.calendario)
        #expect(deDia?.fecha == Self.hora(10, 0))
        #expect(deDia?.interrupcion == .activo)
    }

    @Test func horaProgramada_deUnRecordatorioQueSeRepite() {
        let noche = NotificationService.horaProgramada(.recordatorio, hora: 23, minuto: 15, ajustes: .deFabrica)
        #expect(noche?.hora == 7)
        #expect(noche?.minuto == 0)
        #expect(noche?.interrupcion == .pasivo)
        #expect(noche?.diaSiguiente == true)
        let madrugada = NotificationService.horaProgramada(.recordatorio, hora: 5, minuto: 0, ajustes: .deFabrica)
        #expect(madrugada?.hora == 7)
        #expect(madrugada?.diaSiguiente == false)
        let tarde = NotificationService.horaProgramada(.recordatorio, hora: 20, minuto: 0, ajustes: .deFabrica)
        #expect(tarde?.hora == 20)
        #expect(tarde?.interrupcion == .activo)
        // Lo que no suena sale a su hora, también de noche.
        let informe = NotificationService.horaProgramada(.recordatorioLibre, hora: 23, minuto: 0, ajustes: .deFabrica)
        #expect(informe?.hora == 23)
        #expect(informe?.interrupcion == .pasivo)
    }

    @Test func siHoyNoAnotasteNada_sieteDias_yHoySeSaltaSiYaAnotaste() {
        let ahora = Self.hora(12, 0)
        let todos = NotificationService.fechasSiHoyNoAnotaste(hora: 20, minuto: 0, ahora: ahora, anotasteHoy: false,
                                                               ajustes: .deFabrica, calendar: Self.calendario)
        #expect(todos.count == NotificationService.diasSiHoyNoAnotaste)
        #expect(todos.first?.fecha == Self.hora(20, 0))
        let sinHoy = NotificationService.fechasSiHoyNoAnotaste(hora: 20, minuto: 0, ahora: ahora, anotasteHoy: true,
                                                                ajustes: .deFabrica, calendar: Self.calendario)
        #expect(sinHoy.count == NotificationService.diasSiHoyNoAnotaste - 1)
        #expect(sinHoy.first?.fecha == Self.hora(20, 0, dia: 9))
        // Dentro del silencio sale a su hora, sin sonar (no se corre a la mañana: sería un aviso del día anterior).
        let tarde = NotificationService.fechasSiHoyNoAnotaste(hora: 22, minuto: 30, ahora: ahora, anotasteHoy: false,
                                                               ajustes: .deFabrica, calendar: Self.calendario)
        #expect(tarde.first?.fecha == Self.hora(22, 30))
        #expect(tarde.first?.interrupcion == .pasivo)
    }

    // MARK: - Migración

    @Test func migracion_instalacionNueva_enciendeGruposYDeudas() {
        #expect(Migracion24.plan(yaMigrado: false, esInstalacionNueva: true)
                == .init(encenderGrupos: true, encenderDeudas: true))
    }

    @Test func migracion_quienActualiza_conservaLoSuyo() {
        #expect(Migracion24.plan(yaMigrado: false, esInstalacionNueva: false)
                == .init(encenderGrupos: false, encenderDeudas: false))
    }

    @MainActor @Test func migracion_correUnaSolaVez() {
        #expect(Migracion24.plan(yaMigrado: true, esInstalacionNueva: true) == nil)
        // Almacén aislado y apuntado en el conserje: un `UserDefaults(suiteName:)` suelto deja su plist en el simulador.
        let defaults = makeIsolatedDefaults(prefix: "avisos24")
        var grupos = 0
        Avisos24Envio.migrarSiHaceFalta(esInstalacionNueva: true, encenderGrupos: { grupos += 1 },
                                        encenderDeudas: {}, defaults: defaults)
        Avisos24Envio.migrarSiHaceFalta(esInstalacionNueva: true, encenderGrupos: { grupos += 1 },
                                        encenderDeudas: {}, defaults: defaults)
        #expect(grupos == 1)
    }

    @Test func ajustesDeFabrica_todoEncendido_ySilencioDe22a7() {
        // Almacén aislado y apuntado en el conserje: un `UserDefaults(suiteName:)` suelto deja su plist en el simulador.
        let defaults = makeIsolatedDefaults(prefix: "avisos24")
        let a = Ajustes24Almacen.leer(defaults)
        #expect(a.general)
        #expect(a.silencio == .deFabrica)
        #expect(a.estaEncendido(.gastosPorRevisar))
        #expect(a.estaEncendido(.tarjeta))
    }

    // MARK: - «Aprobar» solo con el borrador completo

    @Test func aprobar_soloConElBorradorCompleto() {
        #expect(Avisos24PagoAutomaticoLogica.ofreceAprobar(tieneCuenta: true, tieneSubcategoria: true,
                                                           pideFormulario: false, esImporteVariable: false))
        #expect(!Avisos24PagoAutomaticoLogica.ofreceAprobar(tieneCuenta: false, tieneSubcategoria: true,
                                                            pideFormulario: false, esImporteVariable: false))
        #expect(!Avisos24PagoAutomaticoLogica.ofreceAprobar(tieneCuenta: true, tieneSubcategoria: false,
                                                            pideFormulario: false, esImporteVariable: false))
        #expect(!Avisos24PagoAutomaticoLogica.ofreceAprobar(tieneCuenta: true, tieneSubcategoria: true,
                                                            pideFormulario: true, esImporteVariable: false))
        // Importe variable: la cifra es una estimación y aprobarla desde el aviso la guardaría como lo pagado.
        #expect(!Avisos24PagoAutomaticoLogica.ofreceAprobar(tieneCuenta: true, tieneSubcategoria: true,
                                                            pideFormulario: false, esImporteVariable: true))
        #expect(Avisos24Categorias.categoria(borradorCompleto: true) == Avisos24Categorias.pagoListo)
        #expect(Avisos24Categorias.categoria(borradorCompleto: false) == Avisos24Categorias.pagoIncompleto)
    }

    @Test func elEnlaceDelPagoAutomatico_llevaLaClaveDelBorrador() {
        let clave = ClaveBorrador.de(Date(timeIntervalSinceReferenceDate: 820_000_000))
        #expect(Avisos24PagoAutomaticoLogica.clave(fromDeepLink: "inbox/draft/\(clave)") == clave)
        #expect(Avisos24PagoAutomaticoLogica.clave(fromDeepLink: "inbox/draft/") == nil)
        #expect(Avisos24PagoAutomaticoLogica.clave(fromDeepLink: "inbox") == nil)
    }

    // MARK: - Clasificación de lo que llega sin tipo

    private static let formatos = FormatosAvisos24(
        presupuesto100: "Superaste tu presupuesto «%1$@»: gastaste %2$@ de %3$@.",
        presupuestoDeGrupo: ["50 %", "75 %", "90 %", "100 %"],
        deuda: "Le debes %1$@ a %2$@.",
        deudaVarias: "Tienes deudas pendientes."
    )

    private static func clasificar(id: String? = nil, enlace: String? = nil, tipo: String? = nil,
                                   cuerpo: String = "") -> TipoAviso24 {
        ClasificadorAvisos24.clasificar(
            .init(identificador: id, enlace: enlace, tipoUserInfo: tipo, kindUserInfo: nil, pendiente: nil,
                  cuerpo: cuerpo),
            formatos: formatos)
    }

    @Test func clasificacion_deLoQueLlegaSinTipo() {
        #expect(Self.clasificar(enlace: "budgets/x", tipo: "vencido") == .vencido)
        #expect(Self.clasificar(id: "draft-applepay:123") == .captura)
        #expect(Self.clasificar(id: "proTrialChargeReminder") == .pruebaPro)
        #expect(Self.clasificar(id: "creditCardReminder_abc") == .tarjeta)
        #expect(Self.clasificar(id: "spDailySummary_2026") == .resumenPagos)
        #expect(Self.clasificar(enlace: "budgets/1", cuerpo: "Superaste tu presupuesto «Comida»: gastaste S/ 10 de S/ 5.")
                == .presupuestoSuperado)
        #expect(Self.clasificar(enlace: "budgets/1", cuerpo: "Vas al 90 %") == .presupuestoParcial)
        #expect(Self.clasificar(enlace: "statistics/insights") == .informe)
        #expect(Self.clasificar(enlace: "groups/1", cuerpo: "90 %") == .grupoPresupuesto)
        #expect(Self.clasificar(enlace: "groups/1", cuerpo: "Le debes S/ 85.00 a Carla.") == .deuda)
        #expect(Self.clasificar(enlace: "groups/1", cuerpo: "Diego agregó «Uber»") == .grupoActividad)
        #expect(Self.clasificar(enlace: "inbox") == .captura)
        #expect(Self.clasificar() == .otro)
    }

    @Test func elIdentificadorEstable_noDuplicaElMismoAvisoDelDia() {
        let a = NotificationService.identificadorEstable(title: "T", body: "B", deepLink: "groups/1",
                                                         ahora: Self.hora(10, 0), calendar: Self.calendario)
        let b = NotificationService.identificadorEstable(title: "T", body: "B", deepLink: "groups/1",
                                                         ahora: Self.hora(18, 0), calendar: Self.calendario)
        let otroDia = NotificationService.identificadorEstable(title: "T", body: "B", deepLink: "groups/1",
                                                               ahora: Self.hora(10, 0, dia: 9), calendar: Self.calendario)
        #expect(a == b)
        #expect(a != otroDia)
    }

    // MARK: - La extensión lee el silencio con las mismas claves

    @Test func laExtension_usaLasMismasClavesDelSilencio() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let fuente = try String(contentsOf: raiz.appendingPathComponent("YalaNotificacionSinDuplicar/NotificationService.swift"),
                                encoding: .utf8)
        for clave in [Ajustes24Almacen.claveGeneral, Ajustes24Almacen.claveSilencioEncendido,
                      Ajustes24Almacen.claveSilencioDesde, Ajustes24Almacen.claveSilencioHasta] {
            #expect(fuente.contains("\"\(clave)\""), "\(clave)")
        }
    }
}
