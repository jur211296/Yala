//
//  ConciliadorLogica.swift
//  Yala
//
//  Las decisiones del conciliador que no son emparejar: qué mes se ofrece, su intervalo, quién lo ve en la hoja de la
//  cuenta, si va de regalo o abre la oferta (P2 de Jürgen, 9-dic-2026) y qué pantalla sale tras leer. Lógica pura.
//

import Foundation

enum ConciliadorLogica {

    // MARK: - El mes

    /// El intervalo del mes que contiene `fecha`: desde el día 1 a las 00:00 hasta el último día a las 23:59:59. Cierra un
    /// segundo antes del mes siguiente: `DateInterval` es cerrado en los dos extremos y un registro del día 1 del mes
    /// siguiente a medianoche contaría en los dos (regla de fechas de `CLAUDE.md`).
    static func mes(de fecha: Date, calendar: Calendar = .current) -> DateInterval {
        let inicio = calendar.dateInterval(of: .month, for: fecha)?.start ?? calendar.startOfDay(for: fecha)
        let siguiente = calendar.date(byAdding: .month, value: 1, to: inicio) ?? inicio
        let fin = calendar.date(byAdding: .second, value: -1, to: siguiente) ?? siguiente
        return DateInterval(start: inicio, end: fin)
    }

    /// El mes que se ofrece: el anterior al de hoy, que es el último estado de cuenta cerrado.
    static func mesPorDefecto(ahora: Date = .now, calendar: Calendar = .current) -> DateInterval {
        let esteMes = mes(de: ahora, calendar: calendar)
        let anterior = calendar.date(byAdding: .month, value: -1, to: esteMes.start) ?? esteMes.start
        return mes(de: anterior, calendar: calendar)
    }

    /// Los meses que se pueden elegir: los últimos doce cerrados y el que va en curso, del más reciente al más viejo.
    static func mesesElegibles(ahora: Date = .now, calendar: Calendar = .current) -> [DateInterval] {
        let esteMes = mes(de: ahora, calendar: calendar)
        return (0...12).compactMap { atras in
            calendar.date(byAdding: .month, value: -atras, to: esteMes.start).map { mes(de: $0, calendar: calendar) }
        }
    }

    /// El último día del mes a mediodía: la fecha del ajuste de saldo (a mediodía, para que ningún huso lo saque del mes).
    static func fechaDelAjuste(_ mes: DateInterval, calendar: Calendar = .current) -> Date {
        let dia = calendar.startOfDay(for: mes.end)
        return calendar.date(byAdding: .hour, value: 12, to: dia) ?? dia
    }

    // MARK: - Quién lo ve

    /// La fila «¿No cuadra con tu banco?» sale en las cuentas de la persona; no en las de sistema (Grupos) ni en las
    /// tarjetas de crédito, cuyo ciclo de facturación no es el mes (fuera del alcance de 2.4).
    static func ofreceConciliar(esCuentaDeSistema: Bool, esTarjetaDeCredito: Bool, archivada: Bool) -> Bool {
        !esCuentaDeSistema && !esTarjetaDeCredito && !archivada
    }

    // MARK: - Pro (P2)

    enum Acceso: Equatable {
        /// Con Pro.
        case libre
        /// Sin Pro, la primera conciliación va de regalo.
        case regalo
        /// Sin Pro y con el regalo ya usado: abre la oferta.
        case oferta
    }

    static func acceso(isPro: Bool, regaloUsado: Bool) -> Acceso {
        if isPro { return .libre }
        return regaloUsado ? .oferta : .regalo
    }

    /// El regalo se gasta solo si la lectura dio algo que comparar: un archivo que no se pudo leer no se cobra.
    static func gastaElRegalo(_ desenlace: Importar24Logica.Desenlace) -> Bool {
        Importar24Logica.gastaElRegalo(desenlace)
    }

    enum Clave {
        static let regaloUsado = "conciliador.giftUsed"
    }

    // MARK: - Qué pantalla sale tras leer

    enum Pantalla: Equatable {
        /// Ninguna página se pudo leer, o ninguna trae movimientos.
        case nadaLeido(ImageEntryFailure?)
        /// Unas páginas se leyeron y otras no.
        case paginasFallidas(leidas: [Int], fallidas: [Int], registros: Int)
        /// El documento está en otra moneda que la cuenta.
        case otraCuenta(monedaDocumento: String)
        /// Todo coincide y el saldo cuadra.
        case cuadra
        /// No hay registros de ese mes en esta cuenta: falta todo.
        case vacio
        /// El resultado con lo que falta.
        case resultado
    }

    /// Decide la pantalla. `seguirConLoLeido` y `aceptaLaCuenta` son las dos salidas que da la persona a los estados raros;
    /// `verLaLista` saca de «vacío» a la lista cuando hay movimientos sin categoría que elegir.
    static func pantalla(
        desenlace: Importar24Logica.Desenlace,
        monedaDocumento: String?,
        monedaCuenta: String,
        resultado: ConciliadorMotor.Resultado?,
        seguirConLoLeido: Bool,
        aceptaLaCuenta: Bool,
        verLaLista: Bool = false
    ) -> Pantalla {
        switch desenlace {
        case .fallo(let fallo): return .nadaLeido(fallo)
        case .nada: return .nadaLeido(nil)
        case .parcial(let registros, let leidas, let fallidas) where !seguirConLoLeido:
            return .paginasFallidas(leidas: leidas, fallidas: fallidas, registros: registros)
        case .parcial, .completo: break
        }
        if !aceptaLaCuenta, let moneda = monedaDocumento?.uppercased(), !moneda.isEmpty,
           moneda != monedaCuenta.uppercased() {
            return .otraCuenta(monedaDocumento: moneda)
        }
        guard let resultado else { return .nadaLeido(nil) }
        if resultado.comparados == 0 { return .nadaLeido(nil) }
        if resultado.coinciden.isEmpty, resultado.montoDistinto.isEmpty, resultado.soloEnYala.isEmpty {
            return verLaLista ? .resultado : .vacio
        }
        return resultado.cuadraSinCambios ? .cuadra : .resultado
    }

    // MARK: - Lo que falta, por día

    struct Dia: Equatable, Identifiable {
        let fecha: Date
        let filas: [ConciliadorMotor.FilaBanco]
        var id: Date { fecha }
        var total: Double { filas.map(\.monto).reduce(0, +) }
    }

    /// Lo que falta agrupado por día, en el orden del mes.
    static func faltasPorDia(_ faltan: [ConciliadorMotor.FilaBanco], calendar: Calendar = .current) -> [Dia] {
        let grupos = Dictionary(grouping: faltan) { calendar.startOfDay(for: $0.fecha) }
        return grupos.keys.sorted().map { Dia(fecha: $0, filas: grupos[$0] ?? []) }
    }

    // MARK: - Los botones de abajo

    enum Destino: Equatable { case registrar, bandeja }

    /// Si al cerrar se ofrece «Ajustar»: solo cuando no cuadra y nada quedó en la Bandeja (ahí el saldo cambia al
    /// confirmarlos y un ajuste de hoy sobraría mañana).
    static func ofreceAjuste(saldoFinal: Double, saldoBanco: Double, destino: Destino) -> Bool {
        destino == .registrar && !ConciliadorMotor.cuadra(saldoFinal, saldoBanco)
    }
}
