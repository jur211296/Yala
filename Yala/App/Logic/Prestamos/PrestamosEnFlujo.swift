//
//  PrestamosEnFlujo.swift
//  Yala
//
//  Préstamos con personas (2.4), criterio 7: el Flujo de caja enseña lo que falta devolver de un préstamo en su fecha
//  acordada y deja de enseñarlo al saldarse. «Le presté» es dinero que entra; «Me prestó», dinero que sale. Cada préstamo
//  es una fila («Diego te devuelve»). Sin fecha acordada va al final del mes en curso, en gris y sin sumar; una fecha de un
//  mes ya cerrado no se proyecta: el préstamo sigue en «por cobrar», pero ese mes no espera nada.
//
//  EL SALDO (YAL-126). Al prestar, el puente saca el dinero de tu cuenta y lo deja en la cuenta de Grupos («por cobrar»).
//  Si esa cuenta suma en el saldo («Incluir grupos en saldo total»), la devolución solo cambia el dinero de sitio: sumarla
//  al «Al 30 tendrías» contaría lo mismo dos veces. Por eso cada fila dice si el saldo ya la cuenta (`yaEnElSaldo`).
//

import Foundation
import SwiftData

@MainActor
enum PrestamosEnFlujo {

    /// Lo que un préstamo abierto mueve en el flujo de caja, en la divisa del plan.
    nonisolated struct Fila: Equatable, Sendable, Identifiable {
        let id: UUID
        let persona: String
        let sentido: PrestamosLogic.Sentido
        /// Lo que falta, siempre positivo: el lado lo dice `sentido`.
        let importe: Double
        /// El día en que se espera, que decide su mes: el acordado; mañana, si es hoy o ya pasó (como un pago
        /// planificado); sin fecha, el último del mes en curso.
        let dia: Date
        /// `nil`: sin fecha, en gris y fuera de los totales.
        let fechaAcordada: Date?
        /// Convertido desde otra divisa con una tasa que no es la del día.
        let esAproximado: Bool
        /// El saldo ya cuenta lo prestado en la cuenta de Grupos: la devolución no lo mueve.
        let yaEnElSaldo: Bool

        /// Suma en los totales del mes.
        var cuenta: Bool { fechaAcordada != nil }
        var entra: Double { sentido == .lePreste ? importe : 0 }
        var sale: Double { sentido == .mePresto ? importe : 0 }
    }

    /// Las filas de las líneas del flujo de cada préstamo (`PrestamosLogic.lineasFlujo`), del inicio del mes de `ahora` a
    /// `hasta` (incluido), por día y con lo sin fecha al final. Puro.
    static func filas(
        _ lineas: [PrestamosLogic.LineaFlujo], divisa: String, converter: any CurrencyConverting,
        ahora: Date, hasta: Date, enElSaldo: Set<UUID>, calendar: Calendar
    ) -> [Fila] {
        guard let desde = calendar.dateInterval(of: .month, for: ahora)?.start else { return [] }
        let filas: [Fila] = lineas.compactMap { linea in
            guard linea.fecha >= desde, linea.fecha <= hasta else { return nil }
            let dia: Date
            if linea.sinFecha {
                dia = calendar.startOfDay(for: linea.fecha)
            } else {
                guard let dibujo = ProjectedFlowCalculator.drawingDay(
                    forOccurrence: linea.fecha, today: ahora, calendar: calendar), dibujo <= hasta else { return nil }
                dia = dibujo
            }
            let enSuDivisa = PrestamosLogic.monto(abs(linea.centimos))
            let importe = linea.divisa == divisa ? enSuDivisa : NSDecimalNumber(
                decimal: converter.convert(Decimal(enSuDivisa), from: linea.divisa, to: divisa, on: linea.fecha)
            ).doubleValue
            return Fila(
                id: linea.id, persona: linea.persona, sentido: linea.sentido, importe: importe, dia: dia,
                fechaAcordada: linea.sinFecha ? nil : linea.fecha, esAproximado: linea.divisa != divisa,
                yaEnElSaldo: enElSaldo.contains(linea.id))
        }
        return filas.sorted {
            ($0.cuenta ? 0 : 1, $0.dia, $0.id.uuidString) < ($1.cuenta ? 0 : 1, $1.dia, $1.id.uuidString)
        }
    }

    /// Lee los préstamos del almacén (solo los grupos que tienen alguno) y devuelve sus filas, del inicio del mes en curso
    /// al último instante de `ultimoMes`. `cuentasDelSaldo`: las cuentas que suma el saldo de quien llama. Un préstamo o un
    /// abono fechado por delante aún no pasó: ni se espera su devolución ni salda nada (su registro tampoco se proyecta).
    static func filas(
        context: ModelContext?, divisa: String, converter: any CurrencyConverting,
        ahora: Date, ultimoMes: Date, cuentasDelSaldo: EntityFilter<PersistentIdentifier>, calendar: Calendar
    ) -> [Fila] {
        guard let context, let fin = calendar.dateInterval(of: .month, for: ultimoMes)?.end else { return [] }
        do {
            let marcados = try context.fetch(FetchDescriptor<SplitSettlement>(predicate: #Predicate { $0.isLoan }))
                .filter { !$0.isDeleted }
            guard !marcados.isEmpty else { return [] }
            let mañana = LiveBalanceCalculator.TodayCutoff(asOf: ahora, calendar: calendar).startOfTomorrow
            var lineas: [PrestamosLogic.LineaFlujo] = []
            for zona in Set(marcados.map(\.groupZoneID)) {
                let delGrupo = try context.fetch(FetchDescriptor<SplitSettlement>(
                    predicate: #Predicate { $0.groupZoneID == zona }))
                let miembros = try context.fetch(FetchDescriptor<SplitMember>(
                    predicate: #Predicate { $0.groupZoneID == zona }, sortBy: [SortDescriptor(\.joinedAt)]))
                // Vistos desde el usuario (identidad resuelta), con la fecha acordada: el sentido y la fecha deciden
                // si es entrada o salida y en qué día cae.
                guard let yo = GroupExpenseService.resolveCurrentUserMember(from: miembros) else { continue }
                // El grupo es de dos: todas las filas que no son tuyas son la misma persona, como en su ficha y en el
                // recordatorio.
                let otros = miembros.filter { $0.id != yo.id }
                let pagos = PrestamosFichaDatos.pagos(
                    settlements: delGrupo, myMemberID: yo.id.uuidString,
                    personMemberIDs: Set(otros.map { $0.id.uuidString }))
                // Un pago por delante que cubre más que el préstamo sí se proyecta como movimiento fechado: ése ya salda.
                let sinProyectar = PrestamosEnEstadisticas.pagosDePrestamo(pagos)
                let cuentan = pagos.filter { $0.fecha < mañana || !sinProyectar.contains($0.id) }
                lineas += PrestamosLogic.lineasFlujo(
                    persona: otros.first?.displayName ?? "", prestamos: PrestamosLogic.prestamos(cuentan), ahora: ahora,
                    calendar: calendar)
            }
            return filas(
                lineas, divisa: divisa, converter: converter, ahora: ahora, hasta: fin.addingTimeInterval(-1),
                enElSaldo: try enElSaldo(lineas.map(\.id), cuentas: cuentasDelSaldo, context: context),
                calendar: calendar)
        } catch {
            #if DEBUG
            print("PrestamosEnFlujo: Error fetching settlements: \(error)")
            #endif
            return []
        }
    }

    /// Los préstamos cuyo registro en la cuenta de Grupos vive en una cuenta que suma. Por la cuenta y no por la lista de
    /// movimientos: la de Tendencias quita los registros de grupo con su interruptor, y su saldo de partida no.
    private static func enElSaldo(
        _ prestamos: [UUID], cuentas: EntityFilter<PersistentIdentifier>, context: ModelContext
    ) throws -> Set<UUID> {
        var dentro: Set<UUID> = []
        for id in prestamos {
            let clave: String? = id.uuidString
            let registros = try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.splitSettlementID == clave }))
            let suma = registros.contains { registro in
                guard !registro.isDeleted, let cuenta = registro.account, cuenta.isSystemAccount else { return false }
                return cuenta.sumsInBalance && cuentas.matches(cuenta.persistentModelID)
            }
            if suma { dentro.insert(id) }
        }
        return dentro
    }
}
