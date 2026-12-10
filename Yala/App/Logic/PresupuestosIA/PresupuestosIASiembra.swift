//
//  PresupuestosIASiembra.swift
//  Yala
//
//  Solo XCUITest. `-uitest-presupuestos-ia <escenario>` siembra presupuestos y meses de historia inventados, y la IA
//  contesta simulada, sin llamar al servidor. La dispara Presupuestos al aparecer (una vez por proceso); el aviso de
//  Bandeja › Avisos, la recogida de la Bandeja (`Avisos24Envio.recogerEntregados`).
//
//  - `sugerencia` y `para-ti`: «Comida fuera» con límite S/ 900 y tres meses de ~S/ 1,040 (sugerencia S/ 1,050), más
//    «Taxis y apps» y «Supermercado» sin presupuesto: «Crear 2 y ajustar 1».
//  - `un-mes`: los mismos gastos con un solo mes completo: solo presupuestos nuevos.
//  - `vacio`: registros solo de este mes: «Presupuestos para ti» explica que falta un mes.
//  - `error-ia`: como `sugerencia`, y la IA falla (la tarea aún sin desplegar).
//  - `sin-pro`: como `sugerencia`; la prueba arranca sin `-uitest-pro`.
//

import Foundation
import SwiftData

#if DEBUG
@MainActor
enum PresupuestosIASiembra {
    static let argumento = "-uitest-presupuestos-ia"

    private static var yaSembrado = false
    private static var avisoSembrado = false

    static var escenarioActivo: String? {
        guard UITestHooks.isActive else { return nil }
        return UITestHooks.parseValue(after: argumento, from: ProcessInfo.processInfo.arguments)
    }

    /// Una vez por proceso. Sin el argumento no hace nada.
    static func sembrarSiHaceFalta(context: ModelContext, now: Date = .now, calendar calendarioPedido: Calendar? = nil) {
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        guard !yaSembrado, let escenario = escenarioActivo else { return }
        yaSembrado = true
        // Lo que vive en el App Group sobrevive a `-uitest-reset`: cada prueba empieza con el interruptor de fábrica
        // (apagado) y sin lo que dejó la anterior.
        AvisosInteligentesAjuste.guardar(false)
        let d = Ajustes24Almacen.defaults
        for clave in d.dictionaryRepresentation().keys
        where clave.hasPrefix("presupuestosIA.") || clave == Avisos24Categorias.clavePresupuestosAPunto {
            d.removeObject(forKey: clave)
        }
        let mesesDeHistoria: Int
        switch escenario {
        case "vacio": mesesDeHistoria = 0
        case "un-mes": mesesDeHistoria = 1
        default: mesesDeHistoria = 3
        }
        guard let inicioDeEsteMes = calendar.dateInterval(of: .month, for: now)?.start else { return }

        let categoria = Category(name: "Gastos del día", colorHex: "#F59E0B", isIncome: false, isDefaultSeed: false,
                                 iconName: "fork.knife")
        context.insert(categoria)
        func sub(_ nombre: String, _ icono: String) -> Subcategory {
            let s = Subcategory(name: nombre, colorHex: "#F59E0B", isDefaultSeed: false, iconName: icono, category: categoria)
            context.insert(s)
            return s
        }
        let comida = sub("Comida fuera", "fork.knife")
        let taxis = sub("Taxis y apps", "car.fill")
        let super_ = sub("Supermercado", "cart.fill")
        let cuenta = Account(name: "Cuenta de prueba", currencyCode: "PEN", colorHex: "#5457E8",
                             iconName: "banknote", type: AccountType.checking.rawValue)
        context.insert(cuenta)

        func gasto(_ monto: Double, _ fecha: Date, _ s: Subcategory, _ nota: String) {
            let tx = TransactionItem(date: fecha, amount: -monto, currencyCode: "PEN", note: nota, category: categoria,
                                     subcategory: s, account: cuenta, amountInPreferredCurrency: -monto,
                                     preferredCurrencyCode: "PEN")
            context.insert(tx)
        }
        func dia(_ mes: Date, _ d: Int) -> Date {
            calendar.date(byAdding: DateComponents(day: d - 1, hour: 12), to: mes) ?? mes
        }
        // Meses completos: el primer gasto cae el día 1, así ese mes cuenta entero.
        for atras in (1...max(1, mesesDeHistoria)).reversed() where mesesDeHistoria > 0 {
            guard let mes = calendar.date(byAdding: .month, value: -atras, to: inicioDeEsteMes) else { continue }
            for (i, d) in [1, 4, 7, 10, 13, 16, 19, 22, 25, 28].enumerated() {
                gasto(104 + Double(i % 3), dia(mes, d), comida, "Restaurante")
            }
            for d in [3, 12, 21] { gasto(60, dia(mes, d), taxis, "Taxi") }
            for d in [2, 16] { gasto(225, dia(mes, d), super_, "Supermercado") }
        }
        // Este mes: lo gastado en «Comida fuera» hasta hoy (el día 1, que siempre ya pasó).
        gasto(612.40, dia(inicioDeEsteMes, 1), comida, "Restaurante")

        let presupuesto = Budget(currencyCode: "PEN", limitAmount: 900, name: "Comida fuera",
                                 periodType: BudgetPeriodType.monthly.rawValue, alertEnabled: true,
                                 alertThresholds: "50,75,90,100")
        context.insert(presupuesto)
        presupuesto.setFilters(accounts: [], subcategories: [comida], tags: [])
        do {
            try context.save()
        } catch {
            print("PresupuestosIASiembra: Error: \(error)")
        }
    }

    /// El aviso «a punto de pasarte» ya entregado, en Bandeja › Avisos (escenario `sugerencia`).
    static func avisoEnBandejaSiHaceFalta(ahora: Date = .now) {
        guard !avisoSembrado, escenarioActivo == "sugerencia" else { return }
        avisoSembrado = true
        let limite = PresupuestosIAAvisosText.monto(900, "PEN")
        let cierre = PresupuestosIAAvisosText.monto(1_160, "PEN")
        AvisosGuardados24Almacen.agregar(
            AvisoGuardado24(
                id: "prueba-presupuestoAPunto", tipoRaw: TipoAviso24.presupuestoAPunto.rawValue,
                titulo: PresupuestosIAAvisosText.Aviso.aPuntoTitulo("Comida fuera"),
                cuerpo: PresupuestosIAAvisosText.Aviso.aPuntoCuerpo(prediccion: cierre, limite: limite, dias: 17),
                destino: "budgets", fecha: ahora.addingTimeInterval(-300), leido: false),
            ahora: ahora)
    }
}

/// La IA de los XCUITest: contesta sin red; con `error-ia`, falla como una tarea que el gateway aún no conoce.
struct ClienteSugerenciasSimulado: ClienteSugerenciasPresupuesto {
    let escenario: String

    struct TareaDesconocida: Error {}

    func pedir(_ peticion: PresupuestosIAPeticion) async throws -> PresupuestosIARespuesta {
        if escenario == "error-ia" { throw TareaDesconocida() }
        let razones = peticion.candidates.map { c -> PresupuestosIARespuesta.Sugerencia in
            let texto = c.kind == CandidataPresupuesto.Clase.ajuste.rawValue
                ? "Tus últimos meses en \(c.name) cerraron entre S/ 1,000 y S/ 1,100."
                : "Gastas en \(c.name) todos los meses y no tiene presupuesto."
            return .init(id: c.id, reason: texto)
        }
        return PresupuestosIARespuesta(suggestions: razones, advice: "Con estos cambios, tus límites siguen lo que de verdad gastas.")
    }
}
#endif
