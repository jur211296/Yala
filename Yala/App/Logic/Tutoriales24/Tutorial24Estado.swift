//
//  Tutorial24Estado.swift
//  Yala
//
//  Cuándo un tutorial de «Aprende Yala» está hecho. Solo lo dicen los DATOS (criterio 2 del ticket): abrir un tutorial y
//  salir sin hacer nada no lo marca, y hacer lo que enseña sí, aunque sea fuera del tutorial. Nada de `UserDefaults`
//  para «hecho»; lo único que se guarda es desde cuándo espera el del correo, que no es «hecho» sino «a medias».
//
//  Dos tutoriales no dejan rastro en los datos: «Tus gráficas y Estadísticas» (mirar no cambia nada) y «Arma tu Panel»
//  (las secciones del Panel se siembran al arrancar y no hay forma de distinguir las elegidas de las de fábrica). Esos
//  nunca dicen «Hecho»: mejor callar que felicitar sin prueba.
//

import Foundation
import SwiftData
import WidgetKit

/// Lo que se mide de los datos para decidir «hecho». Cada campo es un conteo o un sí/no ya leído.
struct Tutorial24Datos: Equatable, Sendable {
    var registrosPropios = 0
    var cuentas = 0
    /// Borradores que llegaron por el correo del banco, en cualquier estado.
    var borradoresDeCorreo = 0
    /// El más antiguo de esos borradores: lo que celebra el tutorial del correo.
    var primerBorradorDeCorreo: Date?
    /// Borradores aprobados en la Bandeja, de cualquier origen.
    var borradoresAprobados = 0
    var grupos = 0
    /// Borradores que dejó una IA conectada o el chat.
    var borradoresDeIA = 0
    var presupuestos = 0
    var pagos = 0
    var borradoresDeApplePay = 0
    /// Widgets de Yala puestos en la pantalla de inicio o la de bloqueo (los cuenta iOS, no Yala).
    var widgetsPuestos = 0
    var etiquetas = 0
    var categoriasPropias = 0
    var favoritos = 0
}

/// El estado de una fila de la biblioteca.
enum Tutorial24Estado: Equatable, Sendable {
    case hecho
    /// El del correo: pasos hechos, esperando el primer aviso.
    case esperandoAviso
    /// El del correo: pasaron 2 días esperando y no llegó nada.
    case noLlegaNada
    case nuevo
    case pronto
    case pendiente
}

enum Tutorial24Logica {
    /// A los 2 días sin aviso, el del correo enseña las tres causas habituales (criterio 3).
    static let esperaAntesDeAyudar: TimeInterval = 2 * 24 * 3600

    /// ¿Los datos prueban que ya hizo lo que enseña este tutorial?
    static func estaHecho(_ tutorial: Tutorial24, datos: Tutorial24Datos) -> Bool {
        switch tutorial {
        case .registrar: datos.registrosPropios > 0
        case .cuentas: datos.cuentas > 0
        case .correo: datos.borradoresDeCorreo > 0
        case .bandeja: datos.borradoresAprobados > 0
        case .grupos: datos.grupos > 0
        case .yalaIA: datos.borradoresDeIA > 0
        case .presupuestos: datos.presupuestos > 0
        case .pagos: datos.pagos > 0
        case .applePay: datos.borradoresDeApplePay > 0
        case .inicio: datos.widgetsPuestos > 0
        case .categorias: datos.etiquetas > 0 || datos.categoriasPropias > 0
        case .favoritos: datos.favoritos > 0
        // Sin rastro en los datos: ver la cabecera.
        case .importar, .graficas, .panel: false
        }
    }

    /// El estado de la fila. `correoEsperaDesde`: cuándo terminó los pasos del correo (o `nil` si no los terminó).
    static func estado(
        _ tutorial: Tutorial24, datos: Tutorial24Datos, correoEsperaDesde: Date?, ahora: Date
    ) -> Tutorial24Estado {
        if estaHecho(tutorial, datos: datos) { return .hecho }
        if tutorial.modo == .pronto { return .pronto }
        if tutorial == .correo, let desde = correoEsperaDesde {
            return ahora.timeIntervalSince(desde) >= esperaAntesDeAyudar ? .noLlegaNada : .esperandoAviso
        }
        return tutorial.esNuevo ? .nuevo : .pendiente
    }

    /// «Lo esencial · N de 6».
    static func esencialesHechos(datos: Tutorial24Datos) -> Int {
        Tutorial24.esenciales.count { estaHecho($0, datos: datos) }
    }
}

/// Desde cuándo espera el tutorial del correo su primer aviso. Es «a medias», no «hecho»: el hecho lo dan los datos.
enum Tutorial24CorreoEspera {
    static let clave = "tutorial24.correo.esperaDesde"

    /// Se guarda en segundos desde 1970: así una prueba puede fijarla por argumento de lanzamiento.
    static func desde(defaults: UserDefaults = .standard) -> Date? {
        let segundos = defaults.double(forKey: clave)
        return segundos > 0 ? Date(timeIntervalSince1970: segundos) : nil
    }

    /// Se anota la primera vez que la guía del correo llega a su último paso (el que espera); no se mueve después.
    static func anotar(_ fecha: Date = .now, defaults: UserDefaults = .standard) {
        guard desde(defaults: defaults) == nil else { return }
        defaults.set(fecha.timeIntervalSince1970, forKey: clave)
    }

    /// Llegó el primer aviso (o se terminó la guía): ya no se espera.
    static func olvidar(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: clave)
    }

    /// La guía del correo llegó a su último paso: lo que guardó `IntegracionGuiaProgresoStore` es el paso más lejano.
    static func llegoAlUltimoPaso(maxVisto: Int, totalDePasos: Int) -> Bool {
        totalDePasos > 0 && maxVisto >= totalDePasos - 1
    }
}

/// Lee los datos de la medición. Conteos baratos (`fetchCount`), sin cargar filas.
@MainActor
enum Tutorial24Medicion {
    static func medir(_ context: ModelContext, widgetsPuestos: Int) -> Tutorial24Datos {
        var datos = Tutorial24Datos()
        datos.registrosPropios = contar(context, SetupChecklistManager.userRecordsDescriptor())
        datos.cuentas = cuentasPropias(context)
        let correo = DraftSourceType.emailAlert.rawValue
        datos.borradoresDeCorreo = contar(context, FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.sourceTypeRaw == correo }))
        datos.primerBorradorDeCorreo = primero(context, fuente: correo)
        let aprobado = DraftStatus.approved.rawValue
        datos.borradoresAprobados = contar(context, FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.statusRaw == aprobado }))
        datos.grupos = contar(context, FetchDescriptor<SplitGroup>(predicate: #Predicate { !$0.isHiddenForAll }))
        let ia = DraftSourceType.aiConnector.rawValue
        datos.borradoresDeIA = contar(context, FetchDescriptor<InboxDraft>(predicate: #Predicate { $0.sourceTypeRaw == ia }))
        datos.presupuestos = contar(context, FetchDescriptor<Budget>())
        datos.pagos = contar(context, FetchDescriptor<ScheduledPayment>())
        let applePay = DraftSourceType.applePay.rawValue
        datos.borradoresDeApplePay = contar(context, FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.sourceTypeRaw == applePay }))
        datos.widgetsPuestos = widgetsPuestos
        datos.etiquetas = contar(context, FetchDescriptor<Tag>())
        datos.categoriasPropias = contar(context, FetchDescriptor<Category>(
            predicate: #Predicate { !$0.isDefaultSeed && !$0.isSystem }))
        datos.favoritos = contar(context, FetchDescriptor<FavoritePayment>())
        return datos
    }

    /// Los widgets de Yala que hay puestos. iOS lo sabe; si no contesta, cero (la fila no dirá «Hecho»).
    static func widgetsPuestos() async -> Int {
        await withCheckedContinuation { continuation in
            WidgetCenter.shared.getCurrentConfigurations { resultado in
                switch resultado {
                case .success(let widgets): continuation.resume(returning: widgets.count)
                case .failure(let error):
                    #if DEBUG
                    print("Tutorial24Medicion: Error leyendo los widgets: \(error)")
                    #endif
                    continuation.resume(returning: 0)
                }
            }
        }
    }

    /// Las cuentas que creó la persona (sin las del sistema ni las archivadas), como «Tus cuentas» de Primeros pasos.
    private static func cuentasPropias(_ context: ModelContext) -> Int {
        do {
            return try context.fetch(FetchDescriptor<Account>()).count(where: \.isBillableUserAccount)
        } catch {
            #if DEBUG
            print("Tutorial24Medicion: Error: \(error)")
            #endif
            return 0
        }
    }

    private static func primero(_ context: ModelContext, fuente: String) -> Date? {
        var descriptor = FetchDescriptor<InboxDraft>(predicate: #Predicate { $0.sourceTypeRaw == fuente },
                                                     sortBy: [SortDescriptor(\.createdAt)])
        descriptor.fetchLimit = 1
        do {
            return try context.fetch(descriptor).first?.createdAt
        } catch {
            #if DEBUG
            print("Tutorial24Medicion: Error: \(error)")
            #endif
            return nil
        }
    }

    private static func contar<T: PersistentModel>(_ context: ModelContext, _ descriptor: FetchDescriptor<T>) -> Int {
        do {
            return try context.fetchCount(descriptor)
        } catch {
            #if DEBUG
            print("Tutorial24Medicion: Error: \(error)")
            #endif
            return 0
        }
    }
}

// MARK: - ¿Celebrar?

/// Se celebra el paso de «sin hacer» a «hecho» que vio este tutorial: se anota si NO estaba hecho al llegar al último
/// paso, y se celebra cuando los datos dicen que ya lo está. Abrir un tutorial ya hecho no felicita: dice «Esto ya lo
/// hiciste». No es la marca de «hecho» (esa la dan los datos): es solo «este tutorial lo vio pendiente».
enum Tutorial24Celebracion {
    static func clave(_ tutorial: Tutorial24) -> String { "tutorial24.pendienteAlEmpezar.\(tutorial.rawValue)" }

    static func anotarPendiente(_ tutorial: Tutorial24, defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: clave(tutorial))
    }

    static func estabaPendiente(_ tutorial: Tutorial24, defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: clave(tutorial))
    }

    static func olvidar(_ tutorial: Tutorial24, defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: clave(tutorial))
    }
}

/// SOLO DEBUG. `-uitest-reset` no borra las claves de «Aprende Yala» (el avance de cada tutorial, «lo vio pendiente» y la
/// espera del correo): sin esto, una prueba abría el tutorial donde lo dejó la anterior. Una vez por proceso, antes de la
/// primera lectura, sin tocar `UITestHooks` ni el arranque (son de todos). Molde: `IntegracionGuiaProgresoStore`.
enum Tutorial24Pruebas {
    static func limpiarTrasElReset() {
        #if DEBUG
        _ = limpieza
        #endif
    }

    #if DEBUG
    private static let limpieza: Void = {
        guard ProcessInfo.processInfo.arguments.contains("-uitest-reset") else { return }
        let defaults = UserDefaults.standard
        for tutorial in Tutorial24.allCases {
            if case .integracion = tutorial.modo { continue }
            IntegracionGuiaProgresoStore.borrar(tutorial.progresoID, defaults: defaults)
            Tutorial24Celebracion.olvidar(tutorial, defaults: defaults)
        }
        Tutorial24CorreoEspera.olvidar(defaults: defaults)
    }()
    #endif
}
