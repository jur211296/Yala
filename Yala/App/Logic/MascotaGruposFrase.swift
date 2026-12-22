//
//  MascotaGruposFrase.swift
//  Yala
//
//  Lo que dice Yala IA en Grupos, como lógica pura (pieza 3 de la mascota, card YAL-449):
//
//  - Punto 21: la frase bajo el total de Compartido mientras alguien deba algo. Una línea por grupo, con quién le debe a
//    quién y cuánto: «En Piso, le debes S/ 40.00 a Ana.» / «En Viaje a Cusco, Beto y Ana te deben S/ 190.00 en total.».
//    Dos grupos como mucho y, si hay más, «También tienes cuentas pendientes en otros grupos.». Con «Ocultar montos», sin
//    cifras. Se calla si nadie debe nada. No toma partido: los dos lados se dicen igual, con nombre e importe.
//    Es de la build 7 (card YAL-678; Jürgen, 21-dic-2026: «el texto en compartido no sé si me hace sentido») y cambia la
//    opción A del 14-dic, en la que lo que te deben iba sin importe y sin el nombre de quien debía solo: el mismo grupo
//    salía dos veces y no se entendía quién le debía a quién.
//  - Punto 22: «Nadie debe nada en Viaje a Cusco…» una sola vez por saldo. La huella del saldo son los pagos del grupo:
//    otro gasto y otro pago dan otra huella, y la frase vuelve a salir.
//

import Foundation

enum MascotaGruposFrase {

    /// Un grupo de la lista con tus deudas en él (las filas de su tarjeta).
    struct Grupo: Equatable {
        let nombre: String
        let deudas: [GroupsViewModel.DebtRow]
    }

    /// Cuántos grupos se cuentan como mucho; si hay más, se cierra con «También tienes cuentas pendientes en…».
    static let maxGrupos = 2
    /// Hasta cuántas personas se nombran en un lado; con más, «varias personas».
    static let maxNombres = 3

    /// La frase entera, una línea por grupo, o `nil` si nadie debe nada.
    static func frase(
        grupos: [Grupo],
        montosOcultos: Bool,
        locale: Locale = AppLocale.current,
        formato: (Double, String) -> String
    ) -> String? {
        let conSaldo = grupos.compactMap { grupo in
            linea(grupo, montosOcultos: montosOcultos, locale: locale, formato: formato)
                .map { (texto: $0, debes: !filas(grupo, .iOwe).isEmpty) }
        }
        guard !conSaldo.isEmpty else { return nil }
        // Primero los grupos donde debes (es lo que la persona tiene que hacer), cada parte en el orden de la lista.
        let ordenadas = conSaldo.filter(\.debes) + conSaldo.filter { !$0.debes }
        var lineas = ordenadas.prefix(maxGrupos).map(\.texto)
        let quedan = ordenadas.count - lineas.count
        if quedan > 0 { lineas.append(MascotaGruposText.masGrupos(quedan: quedan)) }
        return lineas.joined(separator: "\n")
    }

    /// Lo que pasa en un grupo, en una línea que lo nombra una sola vez. `nil` si está en cero.
    static func linea(_ grupo: Grupo, montosOcultos: Bool, locale: Locale = AppLocale.current,
                      formato: (Double, String) -> String) -> String? {
        let teDeben = filas(grupo, .theyOweMe), debes = filas(grupo, .iOwe)
        let quienesTeDeben = personas(teDeben), aQuienesDebes = personas(debes)
        let montoTeDeben = montosOcultos ? nil : montos(teDeben, formato: formato)
        let montoDebes = montosOcultos ? nil : montos(debes, formato: formato)
        let que: String
        switch (quienesTeDeben.isEmpty, aQuienesDebes.isEmpty) {
        case (true, true):
            return nil
        case (false, true):
            que = MascotaGruposText.teDeben(quienes(quienesTeDeben, locale: locale), monto: montoTeDeben)
        case (true, false):
            que = MascotaGruposText.debes(quienes(aQuienesDebes, locale: locale), monto: montoDebes)
        case (false, false):
            // Las divisas no se compensan entre sí: la misma persona puede deberte dólares y tú deberle soles.
            if quienesTeDeben.count == 1, quienesTeDeben == aQuienesDebes, let persona = quienesTeDeben.first {
                que = MascotaGruposText.mutuo(persona: persona, teDebe: montoTeDeben, leDebes: montoDebes)
            } else {
                que = MascotaGruposText.dos(
                    teDeben: MascotaGruposText.teDeben(quienes(quienesTeDeben, locale: locale), monto: montoTeDeben),
                    debes: MascotaGruposText.debes(quienes(aQuienesDebes, locale: locale), monto: montoDebes))
            }
        }
        return MascotaGruposText.linea(grupo: grupo.nombre, que: que)
    }

    /// Cómo se nombra a las personas de un lado.
    enum Quienes: Equatable {
        case una(String)
        /// 2 o 3, ya unidas: «Beto y Ana».
        case varias(String)
        /// Más de `maxNombres`: no se enumeran.
        case muchas
    }

    private static func quienes(_ nombres: [String], locale: Locale) -> Quienes {
        guard nombres.count > 1 else { return .una(nombres.first ?? "") }
        guard nombres.count <= maxNombres else { return .muchas }
        let lista = ListFormatter()
        lista.locale = locale
        return .varias(lista.string(from: nombres) ?? nombres.joined(separator: ", "))
    }

    /// Las deudas de un lado, sin los restos de menos de un céntimo.
    private static func filas(_ grupo: Grupo, _ lado: GroupsViewModel.Perspective) -> [GroupsViewModel.DebtRow] {
        grupo.deudas.filter { $0.perspective == lado && $0.amount > 0.01 }
    }

    /// Las personas de unas filas, sin repetir, de quien más pesa a quien menos (desempate por nombre).
    private static func personas(_ filas: [GroupsViewModel.DebtRow]) -> [String] {
        var peso: [String: Double] = [:]
        for fila in filas {
            peso[fila.counterpartyName, default: 0] += fila.amount
        }
        return peso.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.map(\.key)
    }

    /// La suma por divisa, cada una formateada, unidas con « + » (orden por código, como el resto de Grupos).
    /// Con espacio duro dentro de cada importe: el globo es estrecho y «S/» quedaba al final de una línea y la cifra en otra.
    private static func montos(_ filas: [GroupsViewModel.DebtRow], formato: (Double, String) -> String) -> String {
        var porDivisa: [String: Double] = [:]
        for fila in filas { porDivisa[fila.currencyCode, default: 0] += fila.amount }
        return porDivisa.sorted { $0.key < $1.key }
            .map { formato($0.value, $0.key).replacingOccurrences(of: " ", with: "\u{00A0}") }
            .joined(separator: " + ")
    }

    // MARK: - Punto 22 · cuentas claras, una vez por saldo

    /// La huella de un saldo en cero: los pagos del grupo. Sin pagos (los gastos se cubrieron solos), la vacía.
    static func huella(pagos: [UUID]) -> String {
        pagos.map(\.uuidString).sorted().joined(separator: ",")
    }

    static let clavesVistas = "mascotaGruposCuentasClarasVistas"

    /// ¿Toca decir «Cuentas claras» para esta huella? Sí si nunca se dijo para ella.
    static func tocaDecir(grupoID: String, huella: String, defaults: UserDefaults = .standard) -> Bool {
        let vistas = defaults.dictionary(forKey: clavesVistas) as? [String: String] ?? [:]
        return vistas[grupoID] != huella
    }

    /// Apunta que ya se dijo para esta huella.
    static func marcarDicha(grupoID: String, huella: String, defaults: UserDefaults = .standard) {
        var vistas = defaults.dictionary(forKey: clavesVistas) as? [String: String] ?? [:]
        vistas[grupoID] = huella
        defaults.set(vistas, forKey: clavesVistas)
    }
}
