//
//  BusquedaAvisoBanco.swift
//  Yala
//
//  Tocar la notificación de un movimiento del banco abre la Bandeja, y el borrador puede no estar todavía (ticket
//  `2026-12-06-bandeja-no-se-actualiza-desde-notificacion`). Tres caminos lo dejaban fuera hasta cerrar la app:
//
//  - El gateway avisa a TODOS los teléfonos de la cuenta. El que trae la cola primero la confirma y el gateway la vacía;
//    los demás solo reciben el borrador por la nube, cuando ese teléfono lo sube.
//  - La pregunta a la cola al volver a primer plano se descarta en silencio si ya hay otra en curso (la del push que
//    acaba de despertar a la app) o si la sesión aún no está, y nadie vuelve a preguntar.
//  - La Bandeja solo abría el borrador si lo creó este teléfono (`AvisoBancoPush.Localizador`).
//
//  Por eso, tras el toque, se BUSCA durante unos segundos: se pregunta a la cola y se pide un ciclo de la nube con esperas
//  crecientes, hasta que el borrador aparece o se acaba la ventana. Mientras, la Bandeja dice «Buscando…». El borrador se
//  reconoce por su identidad en la nube (`CorreoCompartido.identidad`, la misma en todos los teléfonos) o por el
//  localizador.
//
//  Si la ventana se acaba sin encontrarlo, la Bandeja ya no vuelve al vacío en silencio (ticket
//  `2026-12-07-movimiento-banco-perdido-bandeja`): dice que no llegó y ofrece «Reintentar» (`sinLlegar`). El aviso se
//  quita cuando ese movimiento aparece por otra vía, con un toque nuevo o al reintentar.
//

import Foundation
import SwiftData

/// Qué se sabe del borrador de un aviso del banco en este teléfono.
enum EstadoBorradorAviso: Equatable {
    /// Está en la Bandeja, pendiente: se abre.
    case pendiente(PersistentIdentifier)
    /// Llegó y ya no está pendiente (se unió a otro, se aprobó, se descartó): no hay nada que abrir ni que buscar.
    case resuelto
    /// Todavía no llegó.
    case noLlego
}

/// Lo puro de la búsqueda: cuándo se mira y cómo se decide qué hay.
nonisolated enum BusquedaAvisoBancoLogica {

    /// Cuándo se mira, contado desde que la app está lista (segundos). Al principio a menudo: el borrador suele estar en la
    /// cola, o llega con la nube en pocos segundos; después, más espaciado. ~30 s en total.
    static let instantes: [Double] = [0, 1.5, 3.5, 6, 10, 15, 22, 30]

    /// Lo que puede tardar la app en estar lista tras un arranque en frío antes de empezar a contar. Pasado, se rinde.
    static let esperaMaximaHastaListo: Double = 30

    /// Cada cuánto se mira si la app ya está lista.
    static let pasoHastaListo: Double = 0.5

    /// Las esperas entre una mirada y la siguiente, a partir de `instantes`.
    static func esperas(_ instantes: [Double] = instantes) -> [Double] {
        var anterior = 0.0
        return instantes.map { instante in
            defer { anterior = instante }
            return max(0, instante - anterior)
        }
    }

    /// Qué hay del borrador: por su identidad en la nube (vale aunque lo creara otro teléfono) y, si no, por el instante
    /// que apuntó el localizador de este teléfono. `porLocalizador == nil` es «no se creó aquí».
    /// - `porIdentidad`: el borrador con esa identidad, si existe, y si está pendiente.
    /// - `porLocalizador`: el pendiente con ese instante, si el localizador lo apuntó.
    static func estado(
        porIdentidad: (id: PersistentIdentifier, pendiente: Bool)?,
        localizadorApuntado: Bool,
        pendientePorLocalizador: PersistentIdentifier?
    ) -> EstadoBorradorAviso {
        if let porIdentidad {
            return porIdentidad.pendiente ? .pendiente(porIdentidad.id) : .resuelto
        }
        if let pendientePorLocalizador { return .pendiente(pendientePorLocalizador) }
        // Creado aquí pero ya no está: se unió a otro que llegó por otra vía (Apple Pay) o se resolvió.
        return localizadorApuntado ? .resuelto : .noLlego
    }
}

// MARK: - Lectura del store

@MainActor
enum BorradorDeAvisoBanco {

    /// Qué hay del borrador del servidor `mailDraftID` en `context`. `nil` si la lectura falló: no se decide nada.
    static func estado(mailDraftID: String, in context: ModelContext, defaults: UserDefaults = .standard) -> EstadoBorradorAviso? {
        let pendiente = DraftStatus.pending.rawValue
        var porIdentidad: (id: PersistentIdentifier, pendiente: Bool)?
        var pendientePorLocalizador: PersistentIdentifier?
        let creadoAqui = AvisoBancoPush.Localizador.createdAt(mailDraftID: mailDraftID, defaults: defaults)
        do {
            if let identidad = CorreoCompartido.identidad(mailDraftID: mailDraftID) {
                var porID = FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> { $0.syncID == identidad })
                porID.fetchLimit = 1
                if let draft = try context.fetch(porID).first {
                    porIdentidad = (draft.persistentModelID, draft.statusRaw == pendiente)
                }
            }
            if porIdentidad == nil, let creadoAqui {
                let desde = creadoAqui.addingTimeInterval(-0.001)
                let hasta = creadoAqui.addingTimeInterval(0.001)
                var porInstante = FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> {
                    $0.createdAt >= desde && $0.createdAt <= hasta && $0.statusRaw == pendiente
                })
                porInstante.fetchLimit = 1
                pendientePorLocalizador = try context.fetch(porInstante).first?.persistentModelID
            }
        } catch {
            #if DEBUG
            print("BorradorDeAvisoBanco: Error: \(error)")
            #endif
            return nil
        }
        return BusquedaAvisoBancoLogica.estado(
            porIdentidad: porIdentidad,
            localizadorApuntado: creadoAqui != nil,
            pendientePorLocalizador: pendientePorLocalizador)
    }
}

// MARK: - La búsqueda

/// La búsqueda del borrador tras tocar su notificación. Una a la vez: un toque nuevo reemplaza la anterior. Vive en
/// memoria, como la petición de abrirlo (`AvisoBancoApertura`).
@MainActor
@Observable
final class BusquedaAvisoBanco {
    static let shared = BusquedaAvisoBanco()

    /// Lo que la búsqueda necesita del resto de la app. En producción lo arma `AppBootstrapper.buscarAvisoDelBanco`.
    struct Motor {
        /// ¿Ya se puede leer el store y preguntar? (en frío, el arranque aún no montó el contexto).
        var listo: @MainActor () -> Bool
        /// Qué hay del borrador ahora (`nil`: no se pudo leer).
        var estado: @MainActor (String) -> EstadoBorradorAviso?
        /// Pregunta a la cola y pide un ciclo de la nube. Vuelve cuando la pregunta terminó.
        var pedirLoNuevo: @MainActor () async -> Void
        /// Se encontró: que la Bandeja vuelva a mirar y lo abra.
        var alEncontrar: @MainActor () -> Void
        /// Espera `segundos`; lanza si la tarea se cancela.
        var dormir: @MainActor (Double) async throws -> Void = { segundos in try await Task.sleep(for: .seconds(segundos)) }
    }

    /// El borrador del servidor que se está buscando, o `nil`. La Bandeja enseña «Buscando…» mientras no sea `nil`.
    private(set) var buscando: String?

    /// El borrador cuya búsqueda acabó sin encontrarlo, o `nil`. La Bandeja dice que no llegó y ofrece «Reintentar».
    private(set) var sinLlegar: String?

    private var tarea: Task<Void, Never>?

    /// El motor de la última búsqueda, para «Reintentar».
    private var ultimoMotor: Motor?

    /// Empieza a buscar `mailDraftID` (reemplaza una búsqueda anterior).
    func empezar(mailDraftID: String, motor: Motor) {
        tarea?.cancel()
        buscando = mailDraftID
        sinLlegar = nil
        ultimoMotor = motor
        tarea = Task { @MainActor [weak self] in
            await self?.buscar(mailDraftID: mailDraftID, motor: motor)
        }
    }

    /// Vuelve a buscar el borrador que no llegó, con el mismo motor.
    func reintentar() {
        guard let mailDraftID = sinLlegar, let motor = ultimoMotor else { return }
        empezar(mailDraftID: mailDraftID, motor: motor)
    }

    /// El borrador `mailDraftID` llegó por otra vía: quita el aviso de que no llegó, solo si es el de ese movimiento.
    func olvidarSinLlegar(_ mailDraftID: String) {
        guard sinLlegar == mailDraftID else { return }
        sinLlegar = nil
    }

    /// Para la búsqueda sin abrir nada.
    func terminar() {
        tarea?.cancel()
        tarea = nil
        buscando = nil
        sinLlegar = nil
    }

    /// Para los tests: espera a que la búsqueda en curso termine.
    func esperarFin() async {
        await tarea?.value
    }

    private func buscar(mailDraftID: String, motor: Motor) async {
        // Si se acaba sin encontrarlo (y no la reemplazó otra), la Bandeja lo dice en vez de volver al vacío.
        defer {
            if buscando == mailDraftID, !Task.isCancelled {
                buscando = nil
                sinLlegar = mailDraftID
            }
        }
        // En frío: hasta que el arranque monte el contexto.
        var esperado = 0.0
        while !motor.listo() {
            guard esperado < BusquedaAvisoBancoLogica.esperaMaximaHastaListo else { return }
            do { try await motor.dormir(BusquedaAvisoBancoLogica.pasoHastaListo) } catch { return }
            esperado += BusquedaAvisoBancoLogica.pasoHastaListo
        }
        for espera in BusquedaAvisoBancoLogica.esperas() {
            if espera > 0 {
                do { try await motor.dormir(espera) } catch { return }
            }
            if Task.isCancelled { return }
            if encontrado(mailDraftID, motor) { return }
            await motor.pedirLoNuevo()
            if Task.isCancelled { return }
            if encontrado(mailDraftID, motor) { return }
        }
    }

    /// ¿Ya está (pendiente o resuelto)? Si está, avisa y cierra la búsqueda.
    private func encontrado(_ mailDraftID: String, _ motor: Motor) -> Bool {
        guard let estado = motor.estado(mailDraftID), estado != .noLlego else { return false }
        buscando = nil
        sinLlegar = nil
        motor.alEncontrar()
        return true
    }
}

// MARK: - Espera acotada

/// Espera a `trabajo` como mucho `segundos`, SIN cancelarlo si tarda más: deja de esperar y el trabajo sigue. Para un ciclo
/// de la nube, cancelarlo a medias es peor que dejarlo terminar.
@MainActor
enum EsperaAcotada {
    static func comoMucho(segundos: Double, _ trabajo: @escaping @MainActor () async -> Void) async {
        let aviso = AvisoUnaVez()
        await withCheckedContinuation { (continuacion: CheckedContinuation<Void, Never>) in
            aviso.continuacion = continuacion
            Task { @MainActor in
                await trabajo()
                aviso.disparar()
            }
            Task { @MainActor in
                do {
                    try await Task.sleep(for: .seconds(segundos))
                } catch {
                    #if DEBUG
                    print("EsperaAcotada: Error: \(error)")
                    #endif
                }
                aviso.disparar()
            }
        }
    }

    /// Reanuda la continuación una sola vez: la primera de las dos tareas que llegue.
    private final class AvisoUnaVez {
        var continuacion: CheckedContinuation<Void, Never>?
        func disparar() {
            continuacion?.resume()
            continuacion = nil
        }
    }
}

#if DEBUG
// MARK: - XCUITest

/// Solo XCUITest (`-uitest-bank-mail-late <segundos>`): el borrador del aviso «llega» a la cola esos segundos después de
/// empezar la búsqueda, como cuando lo trae otro teléfono o la pregunta del toque chocó con otra. Lo crea el camino de
/// verdad (`AvisoBancoPushUITestSeed`, el mismo borrador y el mismo id que `-uitest-bank-mail-draft`). Sin sesión de la
/// nube la cola real no responde en el simulador: este seam sustituye SOLO la pregunta, la búsqueda y la Bandeja son las
/// de producción.
@MainActor
enum BusquedaAvisoBancoUITest {
    static let argument = "-uitest-bank-mail-late"

    static var isRequested: Bool { segundos != nil }

    static var segundos: Double? {
        guard UITestHooks.isActive else { return nil }
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: argument), args.indices.contains(i + 1) else { return nil }
        return Double(args[i + 1])
    }

    private static var primeraPregunta: Date?
    private static var llego = false

    /// Antes de buscar: borra el apunte del localizador para ese id. Sobrevive a `-uitest-reset` (vive en
    /// `UserDefaults.standard`), así que la corrida anterior dejaba el borrador por «ya resuelto» y la búsqueda no empezaba.
    static func olvidarCorridaAnterior(mailDraftID: String, defaults: UserDefaults = .standard) {
        guard isRequested else { return }
        var mapa = defaults.dictionary(forKey: AvisoBancoPush.Localizador.key) ?? [:]
        mapa.removeValue(forKey: mailDraftID.lowercased())
        defaults.set(mapa, forKey: AvisoBancoPush.Localizador.key)
    }

    /// ¿Llegó en esta pregunta? La primera vez que pasan los segundos, lo crea y devuelve `true`.
    static func llegaAhora(in context: ModelContext, now: Date = .now) -> Bool {
        guard let segundos, !llego else { return false }
        let inicio = primeraPregunta ?? now
        primeraPregunta = inicio
        guard now.timeIntervalSince(inicio) >= segundos else { return false }
        llego = true
        AvisoBancoPushUITestSeed.create(in: context)
        return true
    }
}
#endif
