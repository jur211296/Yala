//
//  Avisos24Aprobar.swift
//  Yala · YalaNotificacionAprobar
//
//  Aprobar el pago automático desde la vista ampliada del aviso (2.4, parte 2). Este fichero lo compilan la app y la
//  extensión de contenido: solo Foundation, sin SwiftData.
//
//  La extensión no abre el almacén de Yala. Vive en el App Group, pero lo monta la app con el espejo de iCloud y con la
//  decisión de sesión de cada arranque; abrirlo desde otro proceso pondría dos espejos sobre el mismo fichero, y aprobar
//  pasa por `DraftService` (duplicados, saldo, widget, avisos que se limpian). Por eso:
//
//  - La app manda con el aviso una **ficha** (`Avisos24AprobarFicha`, en el `userInfo`): las cuentas y subcategorías más
//    usadas, lo sugerido y los textos ya traducidos con el idioma de la app.
//  - La extensión deja lo elegido en una **cola del App Group** (`Avisos24AprobarAlmacen`) y pasa el botón a la app.
//  - La app aplica la cola al recibir el botón, al abrir el borrador y en cada vuelta a primer plano. Aplicar dos veces
//    no duplica nada: solo se aprueba un borrador que sigue pendiente, y la decisión sale de la cola al aplicarla.
//

import Foundation

// MARK: - La ficha que viaja con el aviso

/// Una cuenta o subcategoría que se puede elegir con un toque.
nonisolated struct Avisos24AprobarOpcion: Codable, Hashable, Identifiable, Sendable {
    /// `shortcutID` de la cuenta o la subcategoría.
    var id: String
    var nombre: String
    /// Símbolo SF de la cuenta o de la subcategoría.
    var icono: String
    /// El relleno de elegido (`SelectedFillContrast`): el color de la cosa, oscurecido lo justo para el texto blanco.
    var rellenoHex: String
    /// Lo que dice VoiceOver: «Cuenta, Visa BBVA 5512».
    var etiquetaVoz: String
}

/// En qué punto está el borrador cuando sale el aviso.
nonisolated enum Avisos24AprobarEstado: String, Codable, Sendable {
    /// Completo: chips y «Aprobar».
    case listo
    /// Le falta la cuenta, la subcategoría, o el monto es una estimación: se completa en Yala.
    case incompleto
    /// «Aprobar» no pudo guardar: el borrador sigue en la Bandeja con lo elegido.
    case noGuardado
}

/// Los textos de la vista, ya traducidos por la app (la extensión no lleva tabla propia: así habla siempre el idioma
/// que la persona eligió en Yala).
nonisolated struct Avisos24AprobarTextos: Codable, Equatable, Sendable {
    var encabezado: String
    var comercioYFecha: String
    var cuenta: String
    var subcategoria: String
    var otra: String
    var voOtraCuenta: String
    var voOtraSubcategoria: String
    var voSeleccionada: String
    var aprobar: String
    var recordar: String
    var cambiarEnYala: String
    var completarEnYala: String
    var abrirParaTerminar: String
    var abrirYala: String
    /// Por qué no se aprueba desde aquí (estado `.incompleto`), o «» si se puede.
    var motivo: String
    var noGuardadoTitulo: String
    var noGuardadoDetalle: String
    var resueltoTitulo: String
    var resueltoDetalle: String
}

nonisolated struct Avisos24AprobarFicha: Codable, Equatable, Sendable {
    /// `ClaveBorrador.de(createdAt)` del borrador.
    var clave: String
    var estado: Avisos24AprobarEstado
    /// «S/ 44.90», ya formateado con la moneda del pago.
    var monto: String
    var cuentas: [Avisos24AprobarOpcion]
    var subcategorias: [Avisos24AprobarOpcion]
    var cuentaSugerida: String?
    var subcategoriaSugerida: String?
    var textos: Avisos24AprobarTextos

    /// La clave del `userInfo` del aviso.
    static let claveUserInfo = "yala.avisos24.ficha"

    /// La clave de un gasto del correo del banco es `mail:<id>`: su borrador puede no estar aún en el teléfono. Ese aviso
    /// no ofrece «Recordar en 1 hora».
    static let prefijoCorreo = "mail:"

    func comoTexto() -> String? {
        do {
            return String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
        } catch {
            #if DEBUG
            print("Avisos24AprobarFicha: Error codificando: \(error)")
            #endif
            return nil
        }
    }

    static func de(userInfo: [AnyHashable: Any]) -> Avisos24AprobarFicha? {
        guard let texto = userInfo[claveUserInfo] as? String else { return nil }
        do {
            return try JSONDecoder().decode(Avisos24AprobarFicha.self, from: Data(texto.utf8))
        } catch {
            #if DEBUG
            print("Avisos24AprobarFicha: Error leyendo: \(error)")
            #endif
            return nil
        }
    }
}

// MARK: - Lo que enseña la vista ampliada

/// La vista ampliada siempre tiene algo que enseñar: la ficha si llegó entera, y si no el texto del propio aviso
/// (comercio, monto y cuenta). iOS esconde su texto cuando hay vista propia, así que quedarse en blanco deja un recuadro
/// vacío.
nonisolated enum Avisos24AprobarContenido: Equatable, Sendable {
    case ficha(Avisos24AprobarFicha)
    case texto(titulo: String, cuerpo: String)

    static func de(userInfo: [AnyHashable: Any], titulo: String, cuerpo: String) -> Avisos24AprobarContenido {
        if let ficha = Avisos24AprobarFicha.de(userInfo: userInfo), !ficha.monto.isEmpty { return .ficha(ficha) }
        return .texto(titulo: titulo.isEmpty && cuerpo.isEmpty ? "Yala" : titulo, cuerpo: cuerpo)
    }
}

// MARK: - Lo que la persona decide en la vista

nonisolated struct Avisos24AprobarDecision: Codable, Equatable, Identifiable, Sendable {
    nonisolated enum Accion: String, Codable, Sendable {
        /// «Aprobar»: guardar el borrador con lo elegido.
        case aprobar
        /// «Otra…» o «Cambiar en Yala»: abrir el borrador con lo elegido, sin aprobarlo.
        case abrir
    }

    var id: UUID
    var clave: String
    var cuentaID: String?
    var subcategoriaID: String?
    var accion: Accion
    var creada: Date

    init(id: UUID = UUID(), clave: String, cuentaID: String?, subcategoriaID: String?, accion: Accion,
         creada: Date = Date()) {
        self.id = id
        self.clave = clave
        self.cuentaID = cuentaID
        self.subcategoriaID = subcategoriaID
        self.accion = accion
        self.creada = creada
    }
}

// MARK: - Lógica pura

nonisolated enum Avisos24AprobarLogica {
    /// Cuántos chips de cada fila, además de «Otra…».
    static let limite = 3

    /// Una decisión que nadie aplicó en una semana ya no representa lo que la persona quiere hoy.
    static let caducidad: TimeInterval = 7 * 24 * 3600

    /// Los chips de una fila: las más usadas, y lo sugerido siempre dentro (primero, si no estaba).
    static func chips<ID: Hashable>(masUsadas: [ID], sugerida: ID?, limite: Int = limite) -> [ID] {
        var resultado = Array(masUsadas.prefix(limite))
        if let sugerida, !resultado.contains(sugerida) {
            resultado = [sugerida] + resultado.prefix(max(0, limite - 1))
        }
        return resultado
    }

    /// Lo que la vista enseña al abrirse.
    nonisolated enum Vista: Equatable, Sendable {
        case elegir
        case incompleto
        case noGuardado
        case resuelto
    }

    /// `resueltos`: borradores que la app ya no tiene pendientes. Un borrador resuelto manda sobre lo que diga la ficha.
    static func vistaInicial(ficha: Avisos24AprobarFicha, resueltos: Set<String>) -> Vista {
        if resueltos.contains(ficha.clave) { return .resuelto }
        switch ficha.estado {
        case .listo: return .elegir
        case .incompleto: return .incompleto
        case .noGuardado: return .noGuardado
        }
    }

    /// «Aprobar» solo con una cuenta y una subcategoría elegidas, y solo en un borrador listo.
    static func puedeAprobar(vista: Vista, cuentaID: String?, subcategoriaID: String?) -> Bool {
        vista == .elegir && cuentaID != nil && subcategoriaID != nil
    }

    /// Qué hacer con la cola: lo de un borrador que ya no está pendiente se descarta (y ese borrador queda resuelto), lo
    /// caducado también; el resto se aplica.
    static func plan(cola: [Avisos24AprobarDecision], pendientes: Set<String>, ahora: Date)
        -> (aplicar: [Avisos24AprobarDecision], descartar: [Avisos24AprobarDecision], resueltos: Set<String>)
    {
        var aplicar: [Avisos24AprobarDecision] = []
        var descartar: [Avisos24AprobarDecision] = []
        var resueltos: Set<String> = []
        for decision in cola {
            if !pendientes.contains(decision.clave) {
                descartar.append(decision)
                resueltos.insert(decision.clave)
            } else if ahora.timeIntervalSince(decision.creada) > caducidad {
                descartar.append(decision)
            } else {
                aplicar.append(decision)
            }
        }
        return (aplicar, descartar, resueltos)
    }

    /// Una sola decisión por borrador: la última manda.
    static func encolar(_ decision: Avisos24AprobarDecision, en cola: [Avisos24AprobarDecision])
        -> [Avisos24AprobarDecision]
    {
        cola.filter { $0.clave != decision.clave } + [decision]
    }

    /// Los resueltos que se recuerdan: los más recientes, para que la lista no crezca sin fin.
    static let maximoResueltos = 50

    static func recordar(_ nuevos: Set<String>, en resueltos: [String]) -> [String] {
        let sinRepetir = resueltos.filter { !nuevos.contains($0) } + nuevos.sorted()
        return Array(sinRepetir.suffix(maximoResueltos))
    }
}

// MARK: - La cola del App Group

nonisolated enum Avisos24AprobarAlmacen {
    static let claveCola = "avisos24.aprobar.cola"
    static let claveResueltos = "avisos24.aprobar.resueltos"

    /// El App Group de la app y de la extensión (`APP_GROUP_IDENTIFIER` del Info.plist de cada una).
    static var defaults: UserDefaults? {
        guard let grupo = Bundle.main.object(forInfoDictionaryKey: "APP_GROUP_IDENTIFIER") as? String,
              !grupo.isEmpty, !grupo.hasPrefix("$(") else { return nil }
        return UserDefaults(suiteName: grupo)
    }

    static func cola(en defaults: UserDefaults? = defaults) -> [Avisos24AprobarDecision] {
        guard let data = defaults?.data(forKey: claveCola) else { return [] }
        do {
            return try JSONDecoder().decode([Avisos24AprobarDecision].self, from: data)
        } catch {
            #if DEBUG
            print("Avisos24AprobarAlmacen: Error leyendo la cola: \(error)")
            #endif
            return []
        }
    }

    /// `false` si no se pudo escribir: la vista lo dice y ofrece terminar en Yala.
    @discardableResult
    static func encolar(_ decision: Avisos24AprobarDecision, en defaults: UserDefaults? = defaults) -> Bool {
        guard let defaults else { return false }
        return escribir(Avisos24AprobarLogica.encolar(decision, en: cola(en: defaults)), en: defaults)
    }

    static func decision(para clave: String, en defaults: UserDefaults? = defaults) -> Avisos24AprobarDecision? {
        cola(en: defaults).last { $0.clave == clave }
    }

    static func quitar(ids: Set<UUID>, en defaults: UserDefaults? = defaults) {
        guard let defaults, !ids.isEmpty else { return }
        escribir(cola(en: defaults).filter { !ids.contains($0.id) }, en: defaults)
    }

    static func resueltos(en defaults: UserDefaults? = defaults) -> Set<String> {
        Set(defaults?.stringArray(forKey: claveResueltos) ?? [])
    }

    static func marcarResueltos(_ claves: Set<String>, en defaults: UserDefaults? = defaults) {
        guard let defaults, !claves.isEmpty else { return }
        let actuales = defaults.stringArray(forKey: claveResueltos) ?? []
        defaults.set(Avisos24AprobarLogica.recordar(claves, en: actuales), forKey: claveResueltos)
    }

    /// Al cerrar sesión: nada de lo elegido sobrevive a la cuenta que se va.
    static func borrarTodo(en defaults: UserDefaults? = defaults) {
        defaults?.removeObject(forKey: claveCola)
        defaults?.removeObject(forKey: claveResueltos)
    }

    @discardableResult
    private static func escribir(_ cola: [Avisos24AprobarDecision], en defaults: UserDefaults) -> Bool {
        do {
            defaults.set(try JSONEncoder().encode(cola), forKey: claveCola)
            return true
        } catch {
            #if DEBUG
            print("Avisos24AprobarAlmacen: Error escribiendo la cola: \(error)")
            #endif
            return false
        }
    }
}

// MARK: - Los botones

/// Identificadores compartidos con `Avisos24Categorias` (la app los registra; la extensión los rehace con el monto).
nonisolated enum Avisos24AprobarBotones {
    static let aprobar = "yala.avisos24.aprobar"
    static let recordar = "yala.avisos24.recordar"
    static let cambiar = "yala.avisos24.cambiar"
    static let completar = "yala.avisos24.completar"
    static let abrirParaTerminar = "yala.avisos24.abrirParaTerminar"
    static let abrirYala = "yala.avisos24.abrirYala"

    /// La categoría del aviso de «no se pudo guardar».
    static let categoriaNoGuardado = "yala.avisos24.pagoNoGuardado"

    /// La del aviso de un gasto del correo del banco. La manda el servidor en `aps.category` (contrato con
    /// `gateway/src/mail/notify.ts`); la ficha se la pone la extensión (`FichaCorreoBanco`).
    static let categoriaCorreoBanco = "yala.avisos24.correoBanco"
}
