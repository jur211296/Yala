//
//  Tutoriales24Tests.swift
//  YalaTests
//
//  «Aprende Yala» (tutoriales 2.4, parte 1): la lista (15 tutoriales, 6 esenciales), cuándo cada uno está hecho según
//  los DATOS sembrados (criterio 2: abrir y salir no lo marca; hacerlo fuera del tutorial, sí), los estados de la fila,
//  la espera de 2 días del correo, «Volver a ver las guías» y el «Atrás» de la guía de foco desde un tutorial.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Aprende Yala · lista, estados y «hecho» por datos", .serialized)
struct Tutoriales24Tests {

    private let ahora = Date(timeIntervalSince1970: 1_796_000_000) // fijo: el reloj no entra en la lógica

    // MARK: - La lista

    @Test func quinceTutoriales_seisEsenciales_enElOrdenDeLaMaqueta() {
        #expect(Tutorial24.allCases.count == 15)
        #expect(Tutorial24.esenciales == [.registrar, .cuentas, .correo, .bandeja, .grupos, .yalaIA])
        #expect(Tutorial24.de(.cuandoLoNecesites).count == 9)
    }

    @Test func correoYApplePay_abrenLaGuiaDeIntegraciones_importarEIA_pronto() {
        #expect(Tutorial24.correo.modo == .integracion(.correos))
        #expect(Tutorial24.applePay.modo == .integracion(.applePay))
        #expect(Tutorial24.importar.modo == .pronto)
        #expect(Tutorial24.yalaIA.modo == .pronto)
        // Los demás tienen pasos y un destino.
        for tutorial in Tutorial24.allCases where tutorial.modo == .historiaYPasos {
            #expect(!Tutorial24Pasos.pasos(tutorial).isEmpty, "\(tutorial) sin pasos")
        }
        // Apple Pay conserva el id de su fila de antes: las pruebas de su guía la siguen encontrando.
        #expect(Tutorial24.applePay.rowID == "tutorial_row_guia_applePay")
    }

    @Test func cadaTexto_existeEnEspanol() {
        let textos = L10n.Tutoriales24.self
        var todos = [textos.title, textos.subtitle, textos.doTitle, textos.doBody, textos.doGo, textos.doLater,
                     textos.mailTitle, textos.guidesReset, textos.problemsBody]
        for tutorial in Tutorial24.allCases {
            todos.append(textos.rowTitle(tutorial))
            guard tutorial.modo == .historiaYPasos else { continue }
            todos.append(textos.doneBody(tutorial))
            for parte in 1...Tutorial24Pasos.partesDeLaHistoria {
                todos += [textos.storyTitle(tutorial, parte), textos.storyBody(tutorial, parte)]
            }
            for paso in Tutorial24Pasos.pasos(tutorial) {
                todos += [textos.stepTitle(paso), textos.stepBody(paso)]
            }
        }
        for texto in todos {
            #expect(!texto.hasPrefix("tutoriales24."), "falta el texto «\(texto)»")
            #expect(!texto.contains("%@"), "«\(texto)» se quedó sin el nombre del botón")
        }
    }

    @Test func ningunTexto_usaMeTrabeNiMovimiento() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let es = try String(contentsOf: raiz.appendingPathComponent("Yala/Resources/es.lproj/Tutoriales24.strings"),
                            encoding: .utf8).lowercased()
        for prohibido in ["me trabé", "trabe", "movimiento", "transacción", "divisa", "debes ", "tienes que", "es fácil"] {
            #expect(!es.contains(prohibido), "Tutoriales24.strings dice «\(prohibido)»")
        }
    }

    // MARK: - «Hecho» por datos

    @Test func sinDatos_ningunoHecho_yAbrirYSalirNoCambiaNada() throws {
        let context = try makeTestContext()
        let datos = Tutorial24Medicion.medir(context, widgetsPuestos: 0)
        for tutorial in Tutorial24.allCases {
            #expect(!Tutorial24Logica.estaHecho(tutorial, datos: datos), "\(tutorial) sale hecho sin datos")
        }
        // Abrir un tutorial guarda su avance, pero eso no es «hecho»: lo dan los datos.
        let defaults = makeIsolatedDefaults()
        IntegracionGuiaProgresoStore.guardar(IntegracionGuiaProgreso(total: 4, actual: 3, maxVisto: 3),
                                             progresoID: Tutorial24.registrar.progresoID, defaults: defaults)
        #expect(!Tutorial24Logica.estaHecho(.registrar, datos: Tutorial24Medicion.medir(context, widgetsPuestos: 0)))
        #expect(Tutorial24Logica.esencialesHechos(datos: datos) == 0)
    }

    @Test func cadaTutorial_quedaHecho_conLoQueEnsena() throws {
        let context = try makeTestContext()
        let cuenta = Account(name: "Efectivo", currencyCode: "PEN", colorHex: "#22A45D", iconName: "banknote",
                             type: "cash")
        context.insert(cuenta)
        context.insert(TransactionItem(date: ahora, amount: -12, currencyCode: "PEN", account: cuenta))
        context.insert(InboxDraft(note: "BCP", amount: -40, date: ahora, sourceType: .emailAlert))
        let aprobado = InboxDraft(note: "Voz", amount: -8, date: ahora, sourceType: .voice)
        aprobado.status = .approved
        context.insert(aprobado)
        context.insert(SplitGroup(name: "Viaje"))
        context.insert(InboxDraft(note: "IA", amount: -25, date: ahora, sourceType: .aiConnector))
        context.insert(Budget(currencyCode: "PEN", limitAmount: 300))
        context.insert(ScheduledPayment(name: "Luz", amount: 80, currencyCode: "PEN", nextDueDate: ahora))
        context.insert(InboxDraft(note: "Starbucks", amount: -18, date: ahora, sourceType: .applePay))
        context.insert(Tag(name: "Viaje a Cusco"))
        context.insert(FavoritePayment(name: "Café"))
        try context.save()

        let datos = Tutorial24Medicion.medir(context, widgetsPuestos: 1)
        for tutorial in Tutorial24.allCases where ![.importar, .graficas, .panel].contains(tutorial) {
            #expect(Tutorial24Logica.estaHecho(tutorial, datos: datos), "\(tutorial) no sale hecho con sus datos")
        }
        #expect(Tutorial24Logica.esencialesHechos(datos: datos) == 6)
        // Sin rastro en los datos: nunca «Hecho» (mejor callar que felicitar sin prueba).
        for tutorial in [Tutorial24.importar, .graficas, .panel] {
            #expect(!Tutorial24Logica.estaHecho(tutorial, datos: datos))
        }
    }

    @Test func elSaldoInicial_yLasCategoriasSembradas_noCuentan() throws {
        let context = try makeTestContext()
        let saldo = TransactionItem(date: ahora, amount: 100, currencyCode: "PEN")
        saldo.balanceAdjustmentType = InitialBalanceService.typeInitialBalance
        context.insert(saldo)
        context.insert(Category(name: "Comida", colorHex: "#FF0000", isIncome: false))
        let pendiente = InboxDraft(note: "Voz", amount: -8, date: ahora, sourceType: .voice)
        context.insert(pendiente)
        try context.save()
        let datos = Tutorial24Medicion.medir(context, widgetsPuestos: 0)
        #expect(datos.registrosPropios == 0, "el saldo inicial no lo apuntó la persona")
        #expect(datos.categoriasPropias == 0, "las categorías de fábrica no son suyas")
        #expect(datos.borradoresAprobados == 0, "un borrador pendiente no está aprobado")
        let propia = Category(name: "Mascotas", colorHex: "#00FF00", isIncome: false, isDefaultSeed: false)
        context.insert(propia)
        try context.save()
        #expect(Tutorial24Logica.estaHecho(.categorias, datos: Tutorial24Medicion.medir(context, widgetsPuestos: 0)))
    }

    @Test func elPrimerBorradorDeCorreo_esElMasAntiguo() throws {
        let context = try makeTestContext()
        context.insert(InboxDraft(note: "segundo", amount: -2, date: ahora, sourceType: .emailAlert))
        let primero = InboxDraft(note: "primero", amount: -1, date: ahora, sourceType: .emailAlert)
        primero.createdAt = ahora.addingTimeInterval(-3600)
        context.insert(primero)
        try context.save()
        let datos = Tutorial24Medicion.medir(context, widgetsPuestos: 0)
        #expect(datos.borradoresDeCorreo == 2)
        #expect(datos.primerBorradorDeCorreo == ahora.addingTimeInterval(-3600))
    }

    // MARK: - Estados de la fila

    @Test func estados_hechoGana_prontoNuevoYPendiente() {
        let vacio = Tutorial24Datos()
        #expect(Tutorial24Logica.estado(.yalaIA, datos: vacio, correoEsperaDesde: nil, ahora: ahora) == .pronto)
        #expect(Tutorial24Logica.estado(.grupos, datos: vacio, correoEsperaDesde: nil, ahora: ahora) == .nuevo)
        #expect(Tutorial24Logica.estado(.bandeja, datos: vacio, correoEsperaDesde: nil, ahora: ahora) == .pendiente)
        var conIA = vacio
        conIA.borradoresDeIA = 1
        #expect(Tutorial24Logica.estado(.yalaIA, datos: conIA, correoEsperaDesde: nil, ahora: ahora) == .hecho)
    }

    @Test func correo_esperaDosDias_yLuegoNoLlegaNada_hastaQueLlega() {
        var datos = Tutorial24Datos()
        let haceUnDia = ahora.addingTimeInterval(-24 * 3600)
        let haceTres = ahora.addingTimeInterval(-3 * 24 * 3600)
        #expect(Tutorial24Logica.estado(.correo, datos: datos, correoEsperaDesde: nil, ahora: ahora) == .nuevo)
        #expect(Tutorial24Logica.estado(.correo, datos: datos, correoEsperaDesde: haceUnDia, ahora: ahora) == .esperandoAviso)
        #expect(Tutorial24Logica.estado(.correo, datos: datos, correoEsperaDesde: haceTres, ahora: ahora) == .noLlegaNada)
        datos.borradoresDeCorreo = 1
        #expect(Tutorial24Logica.estado(.correo, datos: datos, correoEsperaDesde: haceTres, ahora: ahora) == .hecho)
    }

    @Test func laEsperaDelCorreo_seAnotaUnaVez_yEmpiezaEnElUltimoPaso() {
        let defaults = makeIsolatedDefaults()
        #expect(!Tutorial24CorreoEspera.llegoAlUltimoPaso(maxVisto: 6, totalDePasos: 8))
        #expect(Tutorial24CorreoEspera.llegoAlUltimoPaso(maxVisto: 7, totalDePasos: 8))
        Tutorial24CorreoEspera.anotar(ahora, defaults: defaults)
        Tutorial24CorreoEspera.anotar(ahora.addingTimeInterval(500), defaults: defaults)
        #expect(Tutorial24CorreoEspera.desde(defaults: defaults) == ahora, "la espera no se mueve")
        Tutorial24CorreoEspera.olvidar(defaults: defaults)
        #expect(Tutorial24CorreoEspera.desde(defaults: defaults) == nil)
    }

    @Test func soloSeCelebra_loQueEstabaPendiente() {
        let defaults = makeIsolatedDefaults()
        #expect(!Tutorial24Celebracion.estabaPendiente(.favoritos, defaults: defaults))
        Tutorial24Celebracion.anotarPendiente(.favoritos, defaults: defaults)
        #expect(Tutorial24Celebracion.estabaPendiente(.favoritos, defaults: defaults))
        Tutorial24Celebracion.olvidar(.favoritos, defaults: defaults)
        #expect(!Tutorial24Celebracion.estabaPendiente(.favoritos, defaults: defaults))
    }

    // MARK: - Volver a ver las guías

    @Test func volverAVerLasGuias_borraLasMarcasDeVisto_ySoloEsas() {
        let defaults = makeIsolatedDefaults()
        for clave in GuiasDePantallaReinicio.claves { defaults.set(true, forKey: clave) }
        defaults.set(true, forKey: SetupStepID.firstAccount.storageKey)
        GuiasDePantallaReinicio.volverAVer(defaults: defaults)
        for clave in GuiasDePantallaReinicio.claves {
            #expect(defaults.object(forKey: clave) == nil, "\(clave) sigue marcada")
        }
        #expect(GuiasDePantallaReinicio.claves.contains("guide.panel.dismissed"))
        #expect(GuiasDePantallaReinicio.claves.contains(LaterChartsGuideLogic.shownKey))
        #expect(defaults.bool(forKey: SetupStepID.firstAccount.storageKey), "Primeros pasos no se toca")
    }

    // MARK: - La guía de foco desde un tutorial

    @Test func guiaDeFoco_desdeUnTutorial_llevaSuNombreYAtras_soloEnLaMismaPestana() {
        let center = PlaceGuideCenter(defaults: makeIsolatedDefaults())
        center.start(.chartsLater, fromTutorial: "Tus gráficas y Estadísticas")
        #expect(center.tutorialTitle == "Tus gráficas y Estadísticas")
        #expect(!center.canGoBack, "en el primer momento no hay atrás")
        center.advance()
        #expect(center.canGoBack, "el 2.º momento sigue en el Panel")
        center.goBack()
        #expect(center.stageIndex == 0)
        center.advance()
        center.tabDidChange(to: .more)
        #expect(center.stageIndex == 2)
        #expect(!center.canGoBack, "volver a otra pestaña cerraría la guía")
        center.dismiss()
        // Desde Primeros pasos, la tarjeta sigue como antes: sin nombre ni «Atrás».
        center.start(.chartsLater)
        center.advance()
        #expect(center.tutorialTitle == nil && !center.canGoBack)
    }

    @Test func cadaTutorialConGuiaDeFoco_usaUnaQueExiste() {
        #expect(PlaceGuide.panelConfigure.stages.map(\.target) == [.panelConfigure])
        for tutorial in Tutorial24.allCases {
            if case .guiaDePantalla(let guia) = Tutorial24Pasos.destino(tutorial) {
                #expect(!guia.stages.isEmpty, "\(tutorial)")
            }
        }
    }
}
