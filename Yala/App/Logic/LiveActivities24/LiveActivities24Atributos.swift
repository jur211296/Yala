//
//  LiveActivities24Atributos.swift
//  Yala
//
//  Live Activities 2.4 (recomendación A1 «Recibo»): lo que viaja de la app a la tarjeta de la pantalla bloqueada y de la
//  isla. Compila en la app y en `YalaWidgetsExtension` (exception set del pbxproj), así que aquí solo van tipos `Codable`
//  sin dependencias de la app. La única de fuera es `MascotaEstado`, que la extensión también compila.
//
//  **Los textos llegan resueltos.** La app los escribe con su idioma (`LanguageManager`) y la tarjeta solo los pinta: el
//  idioma de la app puede no ser el del sistema, y la extensión solo conoce el del sistema.
//

import ActivityKit
import Foundation

/// El tono de una pieza de la tarjeta, del lenguaje visual de la parte 1: índigo es una acción, ámbar algo que saber,
/// verde algo hecho. Nada negativo en la pantalla bloqueada.
nonisolated enum TarjetaVivaTono: String, Codable, Hashable, Sendable {
    case accion
    case saber
    case hecho
}

/// El color de la barra de un presupuesto: verde, naranja desde el 90 % y rosa al pasarse (elección de Jürgen).
nonisolated enum TarjetaVivaTramo: String, Codable, Hashable, Sendable {
    case bien
    case cerca
    case pasado
}

/// Lo que hace un botón de la tarjeta. Los que abren Yala lo hacen por enlace (`enlace`); los demás son un
/// `LiveActivityIntent` que corre sin abrirla.
nonisolated enum TarjetaVivaAccion: String, Codable, Hashable, Sendable {
    case abrir
    case guardarApplePay
    case deshacerApplePay
    case marcarPagado
    case deshacerPago
    case vozListo
    case vozCancelar
    case vozSeguir
    /// El gasto que llegó por el correo del banco: lo manda el servidor en su push (card YAL-561).
    case guardarCorreo
}

/// Un botón: su texto, lo que hace, si es el principal (relleno) y lo que dice VoiceOver.
nonisolated struct TarjetaVivaBoton: Codable, Hashable, Sendable {
    var titulo: String
    var accion: TarjetaVivaAccion
    var principal: Bool
    /// Para `.abrir`: el enlace `yala://…` que abre.
    var enlace: String?
    /// «Editar, abre el pago planificado».
    var etiquetaAccesible: String
}

/// Una píldora de la tarjeta («Interbank Sueldo», «Comida», «Falta el monto»).
nonisolated struct TarjetaVivaPildora: Codable, Hashable, Sendable {
    var texto: String
    var tono: TarjetaVivaTono?
}

/// El estado de una tarjeta, el mismo para los cuatro casos. Lo que un caso no usa va vacío.
nonisolated struct TarjetaVivaEstado: Codable, Hashable, Sendable {
    /// «Yala · Apple Pay».
    var cabecera: String
    /// El símbolo del cuadro de nivel (SF Symbol).
    var icono: String
    var tono: TarjetaVivaTono
    var titulo: String
    /// La cifra grande («S/ 38.90», «95 %»). Vacía si no hay.
    var cifra: String
    var detalle: String
    var pildoras: [TarjetaVivaPildora]
    var botones: [TarjetaVivaBoton]
    /// Lo que enseña la isla compacta a la derecha («S/ 38.90», «95 %», «✓»).
    var compacto: String
    /// Hecho: la isla enseña «✓» y la tarjeta ya no ofrece la acción principal.
    var terminado: Bool
    /// Presupuesto: cuánto llena la barra (0…1) y su tramo de color.
    var progreso: Double?
    var tramo: TarjetaVivaTramo?
    /// Voz: desde cuándo cuenta el reloj (nil = en pausa o terminado) y lo que lleva en pausa.
    var relojDesde: Date?
    var relojPausado: String?
    /// El enlace de la tarjeta entera (tocar fuera de los botones).
    var enlace: String?
    /// Lo que lee VoiceOver de la tarjeta entera.
    var resumenAccesible: String
    /// La marca de la tarjeta unida (decisión 1B de la auditoría, card YAL-650): la de Apple Pay que completó el correo
    /// del banco. Con ella la tarjeta pone el título de completada, la píldora «Apple Pay + correo» y solo el botón que
    /// abre Yala (`TarjetaVivaUnida`). La manda el servidor al completarla; `nil` (todo lo de hoy) = la tarjeta de siempre.
    var unida: Bool? = nil
}

// MARK: - Los cuatro casos

/// Un `ActivityAttributes` por caso, para que cada uno tenga su `ActivityConfiguration`. Comparten el estado.
nonisolated struct TarjetaApplePayAtributos: ActivityAttributes, Sendable {
    typealias ContentState = TarjetaVivaEstado
    /// `applepay:<uuid>` del pago encolado (`NotificacionesQueSeLimpian.referenciaApplePay`).
    var referencia: String
    /// Si Yala IA va junto al logo (`TarjetaVivaMascota`). Lo fija la preferencia al abrir la tarjeta.
    var mascota: Bool? = TarjetaVivaMascota.visibleEnLaApp()
    /// Cuándo se va la tarjeta, en segundos desde 1970: la cuenta regresiva «Se va en m:ss» (`TarjetaVivaCuentaRegresiva`).
    /// Se fija al crear los atributos, que es al abrir la tarjeta con el primer aviso (decisión 2A), y sobrevive a la
    /// tarjeta que el gestor reabre al cambiar de estado porque reusa los atributos. `nil` = sin cuenta regresiva.
    var seVaEn: Double? = TarjetaVivaCuentaRegresiva.finDesde(.now)
}

nonisolated struct TarjetaPagoAtributos: ActivityAttributes, Sendable {
    typealias ContentState = TarjetaVivaEstado
    /// La referencia del pago que vence hoy, `<uuid>|<vencimiento>` (`LiveActivities24Pago.referencia`): la usan sus
    /// botones y el cierre al tocarla.
    var pagoID: String
    /// La fecha que vence hoy, en segundos desde 1970.
    var vencimiento: Double
    /// Si Yala IA va junto al logo (`TarjetaVivaMascota`). Lo fija la preferencia al abrir la tarjeta.
    var mascota: Bool? = TarjetaVivaMascota.visibleEnLaApp()
}

nonisolated struct TarjetaPresupuestoAtributos: ActivityAttributes, Sendable {
    typealias ContentState = TarjetaVivaEstado
    var presupuestoID: String
    /// El umbral cruzado (50, 75, 90, 100…).
    var umbral: Int
}

nonisolated struct TarjetaVozAtributos: ActivityAttributes, Sendable {
    typealias ContentState = TarjetaVivaEstado
    /// Una por nota de voz.
    var sesion: String
    /// Si Yala IA va junto al logo (`TarjetaVivaMascota`). Lo fija la preferencia al abrir la tarjeta.
    var mascota: Bool? = TarjetaVivaMascota.visibleEnLaApp()
}

// MARK: - El gasto del correo del banco (card YAL-561)

/// La única tarjeta que abre el SERVIDOR, con un push de inicio: estos campos y los de `TarjetaVivaEstado` son el
/// contrato con el gateway (`docs/propuestas/live-activity-correo-banco/servidor.md`). Renombrar uno deja de abrirla.
nonisolated struct TarjetaBancoCorreoAtributos: ActivityAttributes, Sendable {
    typealias ContentState = TarjetaVivaEstado
    /// `mail:<draftId>` del borrador que guarda el gateway.
    var referencia: String
    /// Si Yala IA va junto al logo. La manda la plantilla que la app registró con su token.
    var mascota: Bool?
    /// Cuándo se va la tarjeta, en segundos desde 1970 (la cuenta regresiva, como en Apple Pay). Parte del contrato: la
    /// manda el servidor al abrirla. Sin ella (todo lo de hoy) la tarjeta no enseña cuenta regresiva.
    var seVaEn: Double? = nil
}

/// Lo que comparten la app, la tarjeta y el aviso para nombrar un borrador del correo.
nonisolated enum TarjetaBancoCorreoReferencia {
    static let prefijo = "mail:"

    static func de(mailDraftID: String) -> String { prefijo + mailDraftID.lowercased() }

    /// El id del borrador dentro de `mail:<draftId>`. `nil` si no es una referencia del correo.
    static func mailDraftID(_ referencia: String) -> String? {
        let limpia = referencia.lowercased()
        guard limpia.hasPrefix(prefijo) else { return nil }
        let id = String(limpia.dropFirst(prefijo.count))
        return UUID(uuidString: id) == nil ? nil : id
    }

    /// El servidor manda `yala://inbox/mail/<id>` también a Yala Dev, que usa otro esquema, y la app abre las tarjetas
    /// por `<esquema>://live?d=…`. La tarjeta cambia sus enlaces por ese al pintarse: tocarla sigue el camino del aviso
    /// y la cierra (`LiveActivities24Puente.alTocar`).
    static func conEnlacesDeLaApp(_ estado: TarjetaVivaEstado, referencia: String) -> TarjetaVivaEstado {
        // Con el resultado («Guardado»), el enlace ya lo puso la app.
        guard !estado.terminado, let id = mailDraftID(referencia),
              let enlace = LiveActivities24Enlaces.url(destino: "inbox/mail/\(id)", respaldo: de(mailDraftID: id))
        else { return estado }
        var local = estado
        local.enlace = enlace.absoluteString
        local.botones = estado.botones.map { boton in
            guard boton.accion == .abrir else { return boton }
            var copia = boton
            copia.enlace = enlace.absoluteString
            return copia
        }
        return local
    }
}

// MARK: - La cuenta regresiva y la tarjeta unida (card YAL-650)

/// «Se va en 4:58»: deja claro que la tarjeta de un gasto dura 5 minutos, con un contador del sistema que corre solo, sin
/// actualizar la tarjeta (idea de Temu, auditoría de Live Activities del 20-dic-2026). Solo las de Apple Pay y el correo.
nonisolated enum TarjetaVivaCuentaRegresiva {

    /// Lo que vive una tarjeta de gasto sin usar. Copia de `LiveActivities24Logica.vidaSinUsar`, porque este fichero
    /// compila también en la extensión; la paridad la fija su prueba.
    static let vida: TimeInterval = 5 * 60

    /// El fin de una tarjeta abierta en `inicio`, en segundos desde 1970.
    static func finDesde(_ inicio: Date) -> Double {
        inicio.addingTimeInterval(vida).timeIntervalSince1970
    }

    /// Hasta cuándo cuenta, o `nil` si no se enseña: sin fin, con el resultado ya puesto («Guardado», «Volvió a la
    /// Bandeja»), con la tarjeta pasada de tiempo o con el fin ya cumplido (un intervalo vacío no se puede pintar).
    static func fin(seVaEn: Double?, estado: TarjetaVivaEstado, pasada: Bool, ahora: Date = .now) -> Date? {
        guard let seVaEn, !estado.terminado, !pasada else { return nil }
        let fin = Date(timeIntervalSince1970: seVaEn)
        return fin > ahora ? fin : nil
    }
}

/// La tarjeta de Apple Pay que completó el correo del banco (decisión 1B): un solo botón, «Aprobar en Yala», que abre el
/// gasto. Los dos textos los pone la extensión: el servidor solo manda la marca y no traduce.
nonisolated enum TarjetaVivaUnida {

    /// El estado tal como se pinta. Sin la marca, el mismo. Con ella: el título de completada, la píldora de la marca
    /// (una vez) y solo los botones que abren Yala; nada de «Guardar», «Deshacer» ni «Editar» que guarde por su cuenta.
    static func presentar(_ estado: TarjetaVivaEstado, titulo: String, marca: String) -> TarjetaVivaEstado {
        guard estado.unida == true, !estado.terminado else { return estado }
        var unida = estado
        unida.titulo = titulo
        if !unida.pildoras.contains(where: { $0.texto == marca }) {
            unida.pildoras.append(TarjetaVivaPildora(texto: marca, tono: nil))
        }
        let abren = estado.botones.filter { $0.accion == .abrir }
        let principal = abren.first(where: \.principal) ?? abren.first
        unida.botones = principal.map { [$0] } ?? []
        unida.resumenAccesible = ([titulo, estado.cifra, estado.detalle] + unida.pildoras.map(\.texto))
            .filter { !$0.isEmpty }
            .joined(separator: ". ")
        return unida
    }
}

// MARK: - Yala IA junto al logo (pieza 8 de la mascota, card YAL-454)

/// Qué cara pone Yala IA junto al logo de una tarjeta. Punto 27 de la tercera vuelta: el logo se queda y la Gota va a
/// su lado en la de voz, la de la Bandeja (Apple Pay: deja el borrador y lo guarda) y la de registros (el pago
/// planificado que se paga). La de presupuesto queda como estaba.
///
/// **Mostrar o no viaja en los atributos** (`mascota`), no en el estado: la extensión no lee las preferencias de la app,
/// y los estados que pinta el servidor (Apple Pay, pieza 2b) se codifican antes y no lo llevarían. Se lee de la
/// preferencia maestra al abrir la tarjeta: la IA misma y los avisos solo miran esa (`MascotaReglas.muestra`). `nil` (una
/// tarjeta abierta antes de esta versión) es sin mascota, como hoy.
///
/// La cara sale del estado que ya pinta la tarjeta (tono, terminado, reloj), sin tocar cómo lo arma cada caso. Lo fija
/// `YalaTests/MascotaLiveActivity/`.
enum TarjetaVivaMascota {

    enum Caso: Sendable {
        /// La nota de voz: escucha, se pausa, deja borradores o no entiende.
        case voz
        /// Apple Pay: deja el borrador en la Bandeja y lo guarda.
        case bandeja
        /// El pago planificado que vence hoy y se marca pagado.
        case registros
    }

    /// La clave de la preferencia maestra (`AppPreferences.Keys.mascotaVisible`, en `UserDefaults.standard`). Copiada
    /// porque este fichero compila también en la extensión; la paridad la fija su prueba.
    nonisolated static let claveVisible = "mascotaVisible"

    /// La maestra, encendida de fábrica. Solo tiene sentido en la app: la extensión recibe el valor en los atributos.
    /// Se lee igual que `AppPreferences.mascotaVisible` (`bool(forKey:)`, que entiende también «NO» de un argumento de
    /// lanzamiento): con `as? Bool` la tarjeta y la app podían discrepar.
    nonisolated static func visibleEnLaApp(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: claveVisible) == nil ? true : defaults.bool(forKey: claveVisible)
    }

    /// La cara, o `nil` si la tarjeta va sin mascota.
    static func cara(_ caso: Caso, estado: TarjetaVivaEstado, visible: Bool?) -> MascotaEstado? {
        guard visible == true else { return nil }
        return cara(caso, estado: estado)
    }

    static func cara(_ caso: Caso, estado: TarjetaVivaEstado) -> MascotaEstado {
        let hecho = estado.terminado && estado.tono == .hecho
        switch caso {
        case .voz:
            if estado.relojDesde != nil { return .escucha }
            if !estado.terminado { return .reposo }
            return hecho ? .loHizo : .iaNoPudo
        case .bandeja:
            if !estado.terminado { return .loHizo }
            return hecho ? .primerRegistro : .reposo
        case .registros:
            return hecho ? .primerRegistro : .reposo
        }
    }
}
