//
//  DevSeedVolumenRegistros.swift
//  Yala
//
//  Volumen real en un iPhone real (encargo de tirones de 2.3.1, 5-dic-2026). Jürgen navega con ~3.100 registros y las
//  sesiones de rendimiento anteriores midieron con un almacén copiado de origen desconocido, porque sembrar en el
//  arranque no cabe en el teléfono: `-uitest-seed rendimiento` gasta 32 s de CPU en el arranque y iOS cierra la app a
//  los 20 s (`0x8BADF00D`, «process-launch watchdog», medido en el iPhone 14 ese día).
//
//  `-uitest -uitest-seed-volumen` siembra DESPUÉS del arranque: la vida personal de `.rendimiento` (dos años, varias
//  monedas, transferencias, presupuestos, pagos planificados, borradores, grupos y plan del flujo de caja), y encima los
//  registros que falten hasta `objetivo` en los últimos 18 meses, con notas y transferencias entre cuentas. Los
//  registros no guardan foto (la foto solo crea el borrador), así que no hay fotos que sembrar.
//
//  Idempotente: con el objetivo ya alcanzado no hace nada; relanzar con el mismo argumento no duplica el corpus. Para
//  empezar de cero, `-uitest-reset`. Solo en DEBUG.
//

#if DEBUG
import Foundation
import SwiftData
import UIKit

@MainActor
enum DevSeedVolumenRegistros {

    static let argumento = "-uitest-seed-volumen"
    /// Los registros de Jürgen el 4-dic-2026 (3.078), redondeados.
    static let objetivo = 3_100
    /// Meses de historia donde caen los registros de relleno.
    static let mesesDeRelleno = 18
    /// Espera tras la PRIMERA activación de la app: hasta entonces cuenta el vigilante de arranque. Medido: 4 s desde el
    /// arranque no bastaban (con `-uitest-reset` la escena tardaba más en activarse y el cierre llegó igual).
    static let esperaTrasActivarse: Duration = .seconds(5)

    static var sePide: Bool {
        UITestHooks.isActive && ProcessInfo.processInfo.arguments.contains(argumento)
    }

    /// Lo llama el arranque. No espera: la siembra corre en una tarea aparte, fuera del vigilante de arranque.
    static func programarSiSePide(context: ModelContext) {
        guard sePide else { return }
        Task { @MainActor in
            do {
                while UIApplication.shared.applicationState != .active {
                    try await Task.sleep(for: .milliseconds(500))
                }
                try await Task.sleep(for: esperaTrasActivarse)
            } catch { return }
            await sembrar(in: context)
        }
    }

    static func sembrar(in context: ModelContext, ahora: Date = .now) async {
        let antes = contarRegistros(in: context)
        guard antes < objetivo else {
            print("DevSeedVolumenRegistros: ya hay \(antes) registros — no se siembra")
            return
        }
        if antes < 500 {
            await DevSeedService().seed(in: context, profile: .rendimiento)
        }
        let trasPerfil = contarRegistros(in: context)
        let faltan = Plan.faltan(actuales: trasPerfil, objetivo: objetivo)
        if faltan > 0 {
            rellenar(faltan, in: context, ahora: ahora)
        }
        do { try context.save() } catch {
            print("DevSeedVolumenRegistros: Error al guardar: \(error)")
        }
        SessionState.shared.incrementDataVersion()
        print("DevSeedVolumenRegistros: listo — \(contarRegistros(in: context)) registros (perfil: \(trasPerfil))")
    }

    // MARK: - Plan (puro)

    /// Qué registros de relleno van, sin tocar SwiftData: así se prueba sin almacén.
    enum Plan {
        struct Registro: Equatable {
            /// Días hacia atrás desde hoy (0 = hoy).
            let diasAtras: Int
            /// Importe positivo; el signo lo pone quien lo inserta (gasto o pata de transferencia).
            let monto: Double
            let nota: String?
            let esTransferencia: Bool
        }

        static func faltan(actuales: Int, objetivo: Int) -> Int { max(0, objetivo - actuales) }

        /// Las filas que deja una entrada al insertarse: una transferencia son dos patas.
        static func filas(de registros: [Registro]) -> Int {
            registros.reduce(0) { $0 + ($1.esTransferencia ? 2 : 1) }
        }

        /// Entradas que suman exactamente `cantidad` filas repartidas en `dias` días, deterministas por `semilla`. Una de
        /// cada 25 entradas es una transferencia y una de cada cuatro lleva nota.
        static func registros(cantidad: Int, dias: Int, semilla: UInt64 = 2_312) -> [Registro] {
            guard cantidad > 0, dias > 0 else { return [] }
            var rng = SeededRandom(seed: semilla)
            var resultado: [Registro] = []
            var contados = 0
            var indice = 0
            while contados < cantidad {
                let esTransferencia = indice % 25 == 24 && cantidad - contados >= 2
                let dia = rng.nextInt(in: 0...(dias - 1))
                let monto = esTransferencia
                    ? rng.nextDouble(in: 100...800).rounded()
                    : (rng.nextDouble(in: 3...180) * 100).rounded() / 100
                let nota: String? = indice % 4 == 0 ? notas[(indice / 4) % notas.count] : nil
                resultado.append(Registro(diasAtras: dia, monto: monto, nota: nota, esTransferencia: esTransferencia))
                contados += esTransferencia ? 2 : 1
                indice += 1
            }
            return resultado
        }

        static let notas = [
            "Almuerzo con el equipo", "Taxi al aeropuerto", "Mercado del sábado", "Farmacia", "Café y pan",
            "Recarga del celular", "Cine con Ana", "Ferretería", "Regalo de cumpleaños", "Estacionamiento",
        ]
    }

    // MARK: - Inserción

    private static func rellenar(_ faltan: Int, in context: ModelContext, ahora: Date) {
        let calendar = Calendar.current
        let inicio = calendar.date(byAdding: .month, value: -mesesDeRelleno, to: ahora) ?? ahora
        let dias = max(1, calendar.dateComponents([.day], from: inicio, to: ahora).day ?? 540)
        let cuentas: [Account]
        let todas: [Subcategory]
        do {
            cuentas = try context.fetch(FetchDescriptor<Account>())
                .filter { !$0.isSystemAccount && $0.currencyCode == "PEN" }
            todas = try context.fetch(FetchDescriptor<Subcategory>())
        } catch {
            print("DevSeedVolumenRegistros: Error al leer cuentas y categorías: \(error)")
            return
        }
        // Solo para ELEGIR dónde colgar el relleno (no clasifica ningún movimiento): subcategorías de gasto.
        let subcategorias = todas.filter { $0.category?.isIncome == false && !$0.isAnySystem }
        // Las patas de una transferencia llevan la subcategoría de sistema, como en la app y en `DevSeedTransactions`.
        let salida = todas.first { $0.name == L10n.Subcategory.accountTransferOther }
        let entrada = todas.first { $0.name == L10n.Subcategory.accountTransfer }
        guard let principal = cuentas.first, !subcategorias.isEmpty else {
            print("DevSeedVolumenRegistros: sin cuentas en soles o sin subcategorías de gasto — no se rellena")
            return
        }
        let destino = cuentas.dropFirst().first ?? principal
        var insertados = 0
        for (i, registro) in Plan.registros(cantidad: faltan, dias: dias).enumerated() {
            let fecha = calendar.date(byAdding: .day, value: -registro.diasAtras, to: ahora) ?? ahora
            let hora = fecha.addingTimeInterval(-Double(i % 600) * 60)
            if registro.esTransferencia {
                let par = UUID().uuidString
                insertar(-registro.monto, nota: registro.nota, sub: salida, cuenta: principal, fecha: hora, par: par, in: context)
                insertar(registro.monto, nota: registro.nota, sub: entrada, cuenta: destino, fecha: hora, par: par, in: context)
                insertados += 2
            } else {
                let sub = subcategorias[i % subcategorias.count]
                insertar(-registro.monto, nota: registro.nota, sub: sub, cuenta: principal, fecha: hora, par: nil, in: context)
                insertados += 1
            }
            if insertados % 200 < 2 {
                do { try context.save() } catch {
                    print("DevSeedVolumenRegistros: Error en el guardado por tandas: \(error)")
                }
            }
        }
    }

    private static func insertar(
        _ monto: Double, nota: String?, sub: Subcategory?, cuenta: Account, fecha: Date, par: String?,
        in context: ModelContext
    ) {
        let tx = TransactionItem(
            date: fecha,
            amount: monto,
            currencyCode: "PEN",
            note: nota,
            category: sub?.category,
            subcategory: sub,
            account: cuenta,
            tags: [],
            exchangeRate: 1.0,
            amountInPreferredCurrency: monto,
            preferredCurrencyCode: "PEN"
        )
        // Soles a soles: la tasa 1 es definitiva.
        tx.isExchangeRateProvisional = false
        if let par {
            tx.balanceAdjustmentType = TransactionItem.adjustmentTypeTransfer
            tx.transferPairID = par
        }
        tx.createdAt = fecha
        context.insert(tx)
    }

    private static func contarRegistros(in context: ModelContext) -> Int {
        do {
            return try context.fetchCount(FetchDescriptor<TransactionItem>())
        } catch {
            print("DevSeedVolumenRegistros: Error al contar registros: \(error)")
            return 0
        }
    }
}
#endif
