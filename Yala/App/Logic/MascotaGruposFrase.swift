//
//  MascotaGruposFrase.swift
//  Yala
//
//  Lo que dice Yala IA en Grupos, como lógica pura (pieza 3 de la mascota, card YAL-449):
//
//  - Punto 21 (opción A de Jürgen, 14-dic): una frase bajo el total de Compartido mientras alguien deba algo, por
//    ejemplo «Ana y Beto te deben en Viaje a Cusco. Tú le debes S/ 40.00 a Ana en Piso compartido.» Sin tomar partido:
//    lo que te deben nunca lleva importe junto a un nombre, y con una sola persona no la nombra. Con «Ocultar montos»,
//    sin cifras. Se calla si nadie debe nada.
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

    /// Cuántas frases como mucho; si hay más, se cierra con «Hay más saldos en tus otros grupos».
    static let maxFrases = 3

    /// La frase entera, o `nil` si nadie debe nada.
    static func frase(
        grupos: [Grupo],
        montosOcultos: Bool,
        locale: Locale = AppLocale.current,
        formato: (Double, String) -> String
    ) -> String? {
        // Primero lo que te deben y luego lo que debes, como la maqueta del punto 21. Lo que te deben con nombres va
        // antes que «Te deben en X» (dice más). Lo que debes siempre entra: es lo que la persona tiene que hacer.
        let teDeben = grupos
            .enumerated()
            .compactMap { n, grupo in fraseTeDeben(grupo, locale: locale).map { (n, grupo, $0) } }
            .sorted { a, b in
                let pa = personasQueTeDeben(a.1), pb = personasQueTeDeben(b.1)
                return pa != pb ? pa > pb : a.0 < b.0
            }
            .map(\.2)
        let debes = grupos.compactMap { fraseDebes($0, montosOcultos: montosOcultos, formato: formato) }
        guard !teDeben.isEmpty || !debes.isEmpty else { return nil }
        let cupoTeDeben = teDeben.isEmpty ? 0 : max(1, maxFrases - debes.count)
        let elegidasTeDeben = Array(teDeben.prefix(cupoTeDeben))
        let elegidasDebes = Array(debes.prefix(maxFrases - elegidasTeDeben.count))
        var frases = elegidasTeDeben + elegidasDebes
        if elegidasTeDeben.count < teDeben.count || elegidasDebes.count < debes.count {
            frases.append(MascotaGruposText.masGrupos)
        }
        return frases.joined(separator: " ")
    }

    /// Lo que te deben en un grupo. Sin importes: solo quién, y si es una persona sola, ni eso.
    static func fraseTeDeben(_ grupo: Grupo, locale: Locale = AppLocale.current) -> String? {
        let nombres = personas(grupo.deudas.filter { $0.perspective == .theyOweMe })
        switch nombres.count {
        case 0: return nil
        case 1: return MascotaGruposText.teDebenUna(grupo: grupo.nombre)
        case 2...3:
            let lista = ListFormatter()
            lista.locale = locale
            let unidos = lista.string(from: nombres) ?? nombres.joined(separator: ", ")
            return MascotaGruposText.teDebenVarias(nombres: unidos, grupo: grupo.nombre)
        default: return MascotaGruposText.teDebenMuchas(grupo: grupo.nombre)
        }
    }

    /// Lo que debes en un grupo. A una persona: su nombre y el importe; a varias, la suma, sin repartirla.
    static func fraseDebes(_ grupo: Grupo, montosOcultos: Bool, formato: (Double, String) -> String) -> String? {
        let filas = grupo.deudas.filter { $0.perspective == .iOwe && $0.amount > 0.01 }
        let nombres = personas(filas)
        guard !nombres.isEmpty else { return nil }
        if nombres.count == 1, let persona = nombres.first {
            return montosOcultos
                ? MascotaGruposText.debesAUnaSinMonto(persona: persona, grupo: grupo.nombre)
                : MascotaGruposText.debesAUna(monto: montos(filas, formato: formato), persona: persona, grupo: grupo.nombre)
        }
        return montosOcultos
            ? MascotaGruposText.debesAVariasSinMonto(grupo: grupo.nombre)
            : MascotaGruposText.debesAVarias(monto: montos(filas, formato: formato), grupo: grupo.nombre)
    }

    /// Cuántas personas te deben en un grupo (para ordenar las frases).
    private static func personasQueTeDeben(_ grupo: Grupo) -> Int {
        personas(grupo.deudas.filter { $0.perspective == .theyOweMe }).count
    }

    /// Las personas de unas filas, sin repetir, de quien más pesa a quien menos (desempate por nombre).
    private static func personas(_ filas: [GroupsViewModel.DebtRow]) -> [String] {
        var peso: [String: Double] = [:]
        for fila in filas where fila.amount > 0.01 {
            peso[fila.counterpartyName, default: 0] += fila.amount
        }
        return peso.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.map(\.key)
    }

    /// La suma por divisa, cada una formateada, unidas con « + » (orden por código, como el resto de Grupos).
    private static func montos(_ filas: [GroupsViewModel.DebtRow], formato: (Double, String) -> String) -> String {
        var porDivisa: [String: Double] = [:]
        for fila in filas { porDivisa[fila.currencyCode, default: 0] += fila.amount }
        return porDivisa.sorted { $0.key < $1.key }.map { formato($0.value, $0.key) }.joined(separator: " + ")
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
