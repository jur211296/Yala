//
//  MascotaAvisosTests.swift
//  YalaTests
//
//  Pieza 4 de la mascota Yala IA (card YAL-450): la hoja antes del permiso de avisos y la cabecera de los tutoriales.
//  La regla (cuándo sale la hoja, «Ahora no» no insiste), el pedido compartido (nunca se queda colgado), qué línea lleva
//  cada tutorial, los textos en los 16 idiomas y el cableado en los sitios donde sale.
//

import Foundation
import Testing

@testable import Yala

@Suite(.serialized)
@MainActor
struct MascotaAvisosTests {

    // MARK: - La regla

    @Test
    func laHoja_saleSoloSiNoDijoAhoraNo_yConDondePresentarse() {
        #expect(MascotaPermisoAvisosLogica.salida(dijoAhoraNo: false, hayAncla: true) == .hoja)
        #expect(MascotaPermisoAvisosLogica.salida(dijoAhoraNo: false, hayAncla: false) == .sistema)
        #expect(MascotaPermisoAvisosLogica.salida(dijoAhoraNo: true, hayAncla: true) == .callar)
        #expect(MascotaPermisoAvisosLogica.salida(dijoAhoraNo: true, hayAncla: false) == .callar)
    }

    @Test
    func elPasoDePagos_noInsisteTrasAhoraNo_yNoTocaLoDemas() {
        typealias A = TutorialPermissionLogic.NotificationAsk
        #expect(MascotaPermisoAvisosLogica.pasoDePagos(A.appSheetThenSystem, dijoAhoraNo: true) == .nothing)
        #expect(MascotaPermisoAvisosLogica.pasoDePagos(A.appSheetThenSystem, dijoAhoraNo: false) == .appSheetThenSystem)
        // La alerta de «Ir a Configuración» (iOS ya dijo que no) no es insistir: sigue.
        #expect(MascotaPermisoAvisosLogica.pasoDePagos(A.settingsAlert, dijoAhoraNo: true) == .settingsAlert)
        #expect(MascotaPermisoAvisosLogica.pasoDePagos(A.nothing, dijoAhoraNo: true) == .nothing)
    }

    // MARK: - El pedido

    @Test
    func conAncla_ahoraNo_devuelveSinPermiso_yNoVuelveASalirEnLaSesion() async {
        let pedido = MascotaPermisoAvisosPedido.shared
        pedido._reiniciarParaPruebas()
        defer { pedido._reiniciarParaPruebas() }
        let almacen = makeIsolatedDefaults()
        pedido.almacen = almacen
        pedido.registrar(UUID())

        async let respuesta = pedido.pedir()
        await esperarPedido(pedido)
        #expect(pedido.pendiente != nil, "Con ancla, el pedido tiene que quedar a la espera de la hoja.")
        pedido.hojaMontada()
        pedido.ahoraNo()
        #expect(await respuesta == false)
        #expect(pedido.dijoAhoraNo)
        #expect(pedido.pendiente == nil)
        #expect(almacen.bool(forKey: NotificationPrimerMoments.seenKey), "Gasta el aviso único de las otras hojas previas.")

        // Otra función lo necesita en la misma sesión: no insiste y no deja nada pendiente.
        #expect(await pedido.pedir() == false)
        #expect(pedido.pendiente == nil)
    }

    @Test
    func conAncla_activarAvisos_devuelveLoQueContestoIOS() async {
        let pedido = MascotaPermisoAvisosPedido.shared
        pedido._reiniciarParaPruebas()
        defer { pedido._reiniciarParaPruebas() }
        pedido.almacen = makeIsolatedDefaults()
        pedido.registrar(UUID())

        async let respuesta = pedido.pedir()
        await esperarPedido(pedido)
        pedido.hojaMontada()
        pedido.activado(true)
        #expect(await respuesta == true)
        #expect(!pedido.dijoAhoraNo, "Activar no cuenta como «Ahora no».")
    }

    @Test
    func presentaLaUltimaAnclaMontada_ySoltarlaDevuelveLaAnterior() {
        let pedido = MascotaPermisoAvisosPedido.shared
        pedido._reiniciarParaPruebas()
        defer { pedido._reiniciarParaPruebas() }
        let primera = UUID()
        let segunda = UUID()
        pedido.registrar(primera)
        pedido.registrar(segunda)
        #expect(pedido.anclaActiva == segunda)
        pedido.soltar(segunda)
        #expect(pedido.anclaActiva == primera)
        pedido.soltar(primera)
        #expect(pedido.anclaActiva == nil)
    }

    private func esperarPedido(_ pedido: MascotaPermisoAvisosPedido) async {
        for _ in 0..<50 where pedido.pendiente == nil {
            await Task.yield()
        }
    }

    // MARK: - Qué línea lleva cada tutorial

    @Test
    func cadaGuiaDeIntegraciones_tieneSuLinea() {
        for guia in IntegracionGuiaID.allCases {
            let tema = MascotaCabeceraTema.de(guia: guia)
            #expect(!MascotaAvisosText.cabecera(tema).hasPrefix("mascotaAvisos."), "\(guia) sin línea")
        }
        // La de bancos es la decidida por Jürgen.
        #expect(MascotaCabeceraTema.de(guia: .correos) == .correos)
    }

    @Test
    func cadaTutorialQueAbrePasos_tieneSuLinea() {
        for tutorial in Tutorial24.allCases {
            switch tutorial.modo {
            case .historiaYPasos, .integracion:
                #expect(MascotaCabeceraTema.de(tutorial: tutorial) != nil, "\(tutorial) sin cabecera")
            case .pronto:
                #expect(MascotaCabeceraTema.de(tutorial: tutorial) == nil, "\(tutorial) aún no abre nada")
            }
        }
    }

    @Test
    func lasGuiasPorPasos_ApplePayFaceIDYCorreo_llevanCabecera_yLasDemasNo() {
        #expect(MascotaCabeceraTema.de(progresoDeGuiaPorPasos: StepGuideProgressStore.applePay) == .applePay)
        #expect(MascotaCabeceraTema.de(progresoDeGuiaPorPasos: StepGuideProgressStore.faceID) == .faceID)
        for correo in [StepGuideProgressStore.bankEmailGmail, StepGuideProgressStore.bankEmailOutlook,
                       StepGuideProgressStore.bankEmailICloud] {
            #expect(MascotaCabeceraTema.de(progresoDeGuiaPorPasos: correo) == .correos)
        }
        #expect(MascotaCabeceraTema.de(progresoDeGuiaPorPasos: "otraGuia") == nil)
    }

    @Test
    func cadaMiniTutorialDelPaso7_tieneSuLinea() {
        for metodo in HomeScreenTutorialLogic.Method.allCases {
            let tema = MascotaCabeceraTema.de(metodo: metodo)
            #expect(!MascotaAvisosText.cabecera(tema).hasPrefix("mascotaAvisos."), "\(metodo) sin línea")
        }
    }

    // MARK: - Textos

    private static let recursos = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Yala/Resources")

    @Test
    func losTextos_estanEnLosDieciseisIdiomas_conTodasLasClaves() throws {
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: Self.recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        let claves = ["permiso.titulo", "permiso.cuerpo", "permiso.ahoraNo", "permiso.activar"]
            + MascotaCabeceraTema.allCases.map { "cabecera.\($0.rawValue)" }
        for idioma in idiomas {
            let tabla = Self.recursos.appendingPathComponent(idioma).appendingPathComponent("MascotaAvisos.strings")
            let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String], "\(idioma) sin MascotaAvisos.strings")
            for clave in claves {
                let valor = datos["mascotaAvisos.\(clave)"] ?? ""
                #expect(!valor.isEmpty, "\(idioma) sin \(clave)")
            }
            #expect(datos.count == claves.count, "\(idioma): claves de más o de menos")
        }
    }

    @Test
    func enEspanol_laHojaYLaLineaDeBancos_dicenLoDecidido() throws {
        let tabla = Self.recursos.appendingPathComponent("es-419.lproj/MascotaAvisos.strings")
        let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String])
        #expect(datos["mascotaAvisos.permiso.titulo"] == "¿Te aviso cuando importe?")
        #expect(datos["mascotaAvisos.permiso.cuerpo"]
                == "Te aviso cuando un presupuesto se acerque al límite o llegue un gasto del banco. Nada de publicidad.")
        #expect(datos["mascotaAvisos.permiso.ahoraNo"] == "Ahora no")
        #expect(datos["mascotaAvisos.permiso.activar"] == "Activar avisos")
        #expect(datos["mascotaAvisos.cabecera.correos"]
                == "Leo los correos de tu banco y te dejo cada gasto en la Bandeja. No muevo dinero ni guardo tus claves.")
    }

    // MARK: - Cableado

    private static func fuente(_ ruta: String) throws -> String {
        let url = recursos.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(ruta)
        return try String(contentsOf: url, encoding: .utf8)
    }

    @Test
    func siRecuerdame_pasaPorLaHoja_yElAnclaVaEnElModificadorDeLosSeisLlamadores() throws {
        let momentos = try Self.fuente("Yala/App/Logic/TutorialPermissionMoments.swift")
        #expect(momentos.contains("case .systemPrompt:\n            return RemindMeOutcome(allowed: await MascotaPermisoAvisosPedido.shared.pedir()"),
                "«Sí, recuérdame» con iOS sin preguntar tiene que sacar la hoja de Yala IA, no el diálogo de iOS directo.")
        #expect(momentos.contains("modifier(TutorialRemindMeDeniedModifier(pending: pending))\n            .mascotaPermisoAvisosAncla()"),
                "Sin ancla, la hoja no tiene dónde presentarse y siempre caería al diálogo de iOS.")
        #expect(momentos.contains("MascotaPermisoAvisosLogica.pasoDePagos("), "El paso 4 tiene que respetar «Ahora no».")
    }

    @Test
    func laCabecera_estaEnLosCuatroSitiosDeTutoriales() throws {
        let sitios = [
            "Yala/App/Views/Tutoriales24/Tutorial24GuiaView.swift",
            "Yala/App/Views/Settings/IntegracionesGuia/IntegracionGuiaView.swift",
            "Yala/App/DesignSystem/StepGuide.swift",
            "Yala/App/Views/Onboarding/PrimerosPasos/HomeScreenTutorialPages.swift",
        ]
        for sitio in sitios {
            #expect(try Self.fuente(sitio).contains("MascotaCabeceraTutorial(tema:"), "\(sitio) sin la cabecera de Yala IA")
        }
    }

    @Test
    func laCabecera_seApagaConLaMascota_yNoLlevaVidrio() throws {
        let cabecera = try Self.fuente("Yala/App/Views/Mascota/Avisos/MascotaCabeceraTutorial.swift")
        #expect(cabecera.contains("if appPreferences.muestraMascota(en: .avisosTutoriales)"))
        #expect(!cabecera.contains(".glassEffect"), "Vive dentro de un scroll: sin vidrio.")
        let hoja = try Self.fuente("Yala/App/Views/Mascota/Avisos/MascotaPermisoAvisos.swift")
        #expect(hoja.contains("AnyLayout(HStackLayout(spacing: DS.Spacing.sm))"), "Los dos botones van uno al lado del otro.")
        #expect(hoja.contains(".frame(maxWidth: .infinity)"), "Y llenan el ancho.")
        #expect(hoja.contains("AnyLayout(VStackLayout(spacing: DS.Spacing.sm))"),
                "Con texto de accesibilidad se apilan: lado a lado se cortaban («Ahor…»).")
        #expect(hoja.contains(".yalaSheetDetents(textoGrande ? [.large] : [.medium])"),
                "Con texto de accesibilidad la hoja abre grande: a media altura no cabía.")
    }
}
