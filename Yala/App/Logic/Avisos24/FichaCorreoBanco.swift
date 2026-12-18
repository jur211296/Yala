//
//  FichaCorreoBanco.swift
//  Yala
//
//  El aviso de un gasto del correo del banco con pulsación larga (2.4, card YAL-561). Ese aviso lo manda el servidor, así
//  que la app no puede ponerle su ficha (`Avisos24AprobarFicha`): la arma la extensión que lo recibe
//  (`YalaNotificacionSinDuplicar`) con lo que trae el push —monto, comercio y los NOMBRES de la cuenta y la categoría que
//  propuso la lectura— y lo que la app dejó apuntado en el App Group (cuentas y categorías de más a menos usadas, y los
//  textos en el idioma de Yala).
//
//  Si algo falta —no es un gasto, la app no apuntó nada, o la cuenta propuesta no es una de las de la persona— no hay ficha
//  y el aviso se ve como antes: sin la categoría, iOS no enseña ni la vista ni los botones.
//
//  Puro: se compila en la app y en la extensión.
//

import Foundation

/// Lo que la app apunta para la extensión al irse a segundo plano.
nonisolated struct FichaCorreoBancoOpciones: Codable, Equatable, Sendable {
    nonisolated struct Cuenta: Codable, Equatable, Sendable {
        var moneda: String
        var opcion: Avisos24AprobarOpcion
    }

    /// Cuentas activas, de más a menos usada.
    var cuentas: [Cuenta]
    /// Subcategorías de gasto, de más a menos usada.
    var subcategorias: [Avisos24AprobarOpcion]
    /// Los textos de la vista, con `{monto}`, `{comercio}` y `{dia}` donde va lo de cada aviso.
    var textos: Avisos24AprobarTextos
    /// El idioma de Yala, para escribir el día («miércoles 9»).
    var idioma: String
}

nonisolated enum FichaCorreoBanco {
    static let huecoMonto = "{monto}"
    static let huecoComercio = "{comercio}"
    static let huecoDia = "{dia}"

    /// La clave del borrador en la cola de la vista ampliada: `mail:<id>`. La app la cambia por la del borrador local.
    static let prefijoClave = Avisos24AprobarFicha.prefijoCorreo

    static func esDelCorreo(clave: String) -> Bool { clave.hasPrefix(prefijoClave) }

    /// La ficha del aviso, o `nil` si no se puede armar.
    static func ficha(userInfo: [AnyHashable: Any], opciones: FichaCorreoBancoOpciones?, ahora: Date,
                      zona: TimeZone = .current) -> Avisos24AprobarFicha? {
        guard let opciones, let aviso = aviso(userInfo) else { return nil }
        let deLaMoneda = opciones.cuentas.filter { aviso.moneda == nil || $0.moneda == aviso.moneda }.map(\.opcion)
        // La cuenta propuesta tiene que ser una de las suyas: sin ella, «Aprobar» no tendría dónde guardar.
        guard let cuenta = unica(aviso.cuenta, en: deLaMoneda) else { return nil }
        let subcategoria = unica(aviso.categoria, en: opciones.subcategorias)
        return Avisos24AprobarFicha(
            clave: prefijoClave + aviso.id, estado: .listo, monto: aviso.monto,
            cuentas: chips(deLaMoneda, sugerida: cuenta),
            subcategorias: chips(opciones.subcategorias, sugerida: subcategoria),
            cuentaSugerida: cuenta.id, subcategoriaSugerida: subcategoria?.id,
            textos: llenar(opciones.textos, aviso: aviso, dia: dia(ahora, idioma: opciones.idioma, zona: zona)))
    }

    // MARK: Lo que trae el push

    struct Aviso: Equatable {
        var id: String
        var monto: String
        var comercio: String
        var moneda: String?
        var cuenta: String?
        var categoria: String?
    }

    static func aviso(_ userInfo: [AnyHashable: Any]) -> Aviso? {
        guard let yala = userInfo["yala"] as? [AnyHashable: Any], yala["kind"] as? String == "bank-mail",
              let id = yala["mailDraftId"] as? String, UUID(uuidString: id) != nil,
              let match = yala["match"] as? [AnyHashable: Any], match["kind"] as? String == "expense",
              let aps = userInfo["aps"] as? [AnyHashable: Any], let alerta = aps["alert"] as? [AnyHashable: Any],
              let argumentos = alerta["loc-args"] as? [String], let monto = argumentos.first, !monto.isEmpty
        else { return nil }
        let sugerencia = yala["sugerencia"] as? [AnyHashable: Any]
        return Aviso(
            id: id.lowercased(), monto: monto,
            comercio: argumentos.count > 1 ? argumentos[1] : (match["merchant"] as? String ?? ""),
            moneda: match["currency"] as? String, cuenta: sugerencia?["cuenta"] as? String,
            categoria: sugerencia?["categoria"] as? String)
    }

    // MARK: Piezas

    /// La opción con ese nombre. `nil` si no hay ninguna o si hay dos: no se adivina cuál.
    static func unica(_ nombre: String?, en opciones: [Avisos24AprobarOpcion]) -> Avisos24AprobarOpcion? {
        guard let nombre, !nombre.isEmpty else { return nil }
        let buscada = normalizado(nombre)
        let iguales = opciones.filter { normalizado($0.nombre) == buscada }
        return iguales.count == 1 ? iguales.first : nil
    }

    private static func normalizado(_ texto: String) -> String {
        texto.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    private static func chips(_ opciones: [Avisos24AprobarOpcion], sugerida: Avisos24AprobarOpcion?)
        -> [Avisos24AprobarOpcion]
    {
        let porID = Dictionary(opciones.map { ($0.id, $0) }, uniquingKeysWith: { primera, _ in primera })
        return Avisos24AprobarLogica.chips(masUsadas: opciones.map(\.id), sugerida: sugerida?.id).compactMap { porID[$0] }
    }

    private static func llenar(_ textos: Avisos24AprobarTextos, aviso: Aviso, dia: String) -> Avisos24AprobarTextos {
        func lleno(_ texto: String) -> String {
            llenar(texto, [huecoMonto: aviso.monto, huecoComercio: aviso.comercio, huecoDia: dia])
        }
        var t = textos
        t.comercioYFecha = aviso.comercio.isEmpty ? dia : lleno(textos.comercioYFecha)
        t.aprobar = lleno(textos.aprobar)
        t.noGuardadoDetalle = lleno(textos.noGuardadoDetalle)
        t.resueltoDetalle = lleno(textos.resueltoDetalle)
        return t
    }

    /// De una pasada: un comercio que se llame «{monto}» sale tal cual.
    static func llenar(_ texto: String, _ valores: [String: String]) -> String {
        var resultado = ""
        var resto = Substring(texto)
        while let abre = resto.firstIndex(of: "{") {
            resultado += resto[..<abre]
            resto = resto[abre...]
            if let (hueco, valor) = valores.first(where: { resto.hasPrefix($0.key) }) {
                resultado += valor
                resto = resto.dropFirst(hueco.count)
            } else {
                resultado.append("{")
                resto = resto.dropFirst()
            }
        }
        return resultado + resto
    }

    static func dia(_ fecha: Date, idioma: String, zona: TimeZone) -> String {
        let formato = DateFormatter()
        formato.locale = Locale(identifier: idioma)
        formato.timeZone = zona
        formato.setLocalizedDateFormatFromTemplate("EEEEd")
        return formato.string(from: fecha)
    }
}

// MARK: - App Group

nonisolated enum FichaCorreoBancoAlmacen {
    static let clave = "avisos24.correoBanco.opciones"

    static func leer(en defaults: UserDefaults? = Avisos24AprobarAlmacen.defaults) -> FichaCorreoBancoOpciones? {
        guard let data = defaults?.data(forKey: clave) else { return nil }
        do {
            return try JSONDecoder().decode(FichaCorreoBancoOpciones.self, from: data)
        } catch {
            #if DEBUG
            print("FichaCorreoBancoAlmacen: Error leyendo: \(error)")
            #endif
            return nil
        }
    }

    static func escribir(_ opciones: FichaCorreoBancoOpciones,
                         en defaults: UserDefaults? = Avisos24AprobarAlmacen.defaults) {
        do {
            defaults?.set(try JSONEncoder().encode(opciones), forKey: clave)
        } catch {
            #if DEBUG
            print("FichaCorreoBancoAlmacen: Error escribiendo: \(error)")
            #endif
        }
    }

    static func borrar(en defaults: UserDefaults? = Avisos24AprobarAlmacen.defaults) {
        defaults?.removeObject(forKey: clave)
    }
}
