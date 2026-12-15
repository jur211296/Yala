//
//  AvisosInteligentesMotor.swift
//  Yala
//
//  Presupuestos y avisos con IA 2.4, lote 3 (puntos 8 y 9): de los presupuestos al aviso. Lo llama
//  `BudgetAlertService.checkBudgetsAndNotify` con lo que ya leyó (presupuestos con aviso, movimientos y el neteo de
//  grupos), así lo gastado es la misma cifra que Planificación. Manda por `NotificationService.sendNotification`, que
//  aplica el silencio, guarda en Bandeja › Avisos y decide si suena (`TipoAviso24`).
//

import Foundation

/// Un aviso listo para mandar.
struct EnvioAvisoInteligente: Equatable {
    var budgetID: UUID
    var aviso: AvisoInteligente
    var titulo: String
    var cuerpo: String
    var identificador: String
}

/// «Ajustar a S/ X» tras un aviso «a punto»: lo enseña el detalle del presupuesto hasta fin de mes o hasta que el
/// límite ya cubra lo propuesto. En este teléfono (App Group).
struct AjustesAPuntoPendientes {
    static let prefijo = "presupuestosIA.aPunto."
    var defaults: UserDefaults = Ajustes24Almacen.defaults

    struct Pendiente: Codable, Equatable {
        var prediccion: Double
        var ajuste: Double
        var hasta: Date
    }

    func guardar(_ p: Pendiente, para id: UUID) {
        do {
            defaults.set(try JSONEncoder().encode(p), forKey: Self.prefijo + id.uuidString)
        } catch {
            #if DEBUG
            print("AjustesAPuntoPendientes: Error: \(error)")
            #endif
        }
    }

    /// El pendiente vigente, o `nil` si venció o el límite ya lo cubre.
    func vigente(para id: UUID, limite: Double, now: Date = .now) -> Pendiente? {
        guard let data = defaults.data(forKey: Self.prefijo + id.uuidString) else { return nil }
        do {
            let p = try JSONDecoder().decode(Pendiente.self, from: data)
            return now < p.hasta && limite < p.ajuste ? p : nil
        } catch {
            #if DEBUG
            print("AjustesAPuntoPendientes: Error: \(error)")
            #endif
            return nil
        }
    }

    func borrar(_ id: UUID) { defaults.removeObject(forKey: Self.prefijo + id.uuidString) }
}

@MainActor
enum AvisosInteligentesMotor {

    /// Solo los presupuestos mensuales con el interruptor encendido: los semanales, anuales y únicos siguen con los
    /// umbrales de siempre.
    static func aplicaA(periodType: String, encendidos encendidosPedido: Bool? = nil) -> Bool {
        let encendidos = encendidosPedido ?? AvisosInteligentesAjuste.encendidos()
        return encendidos && BudgetPeriodType(rawValue: periodType) == .monthly
    }

    /// Los avisos de un presupuesto ya con su texto. Puro salvo por leer el modelo que recibe.
    /// `limite`: el del mes que se ve en Planificación (`LimiteDelPresupuesto.delPeriodo`); con una regla no es
    /// `limitAmount` (YAL-62, 14-dic-2026). `nil` lo calcula para el mes de `now`.
    static func envios(
        budget: Budget,
        limite limitePedido: Double? = nil,
        gastado: Double,
        meses: [MesDelPresupuesto],
        yaAvisados: Set<String>,
        periodKey: String,
        now: Date,
        calendar: Calendar
    ) -> [EnvioAvisoInteligente] {
        let dia = calendar.component(.day, from: now)
        let diasDelMes = calendar.range(of: .day, in: .month, for: now)?.count ?? 30
        let limite = limitePedido ?? LimiteDelPresupuesto.delPeriodo(
            budget, intervalo: BudgetPeriodInterval.current(for: budget, now: now, calendar: calendar),
            ahora: now, calendar: calendar).limite
        let avisos = AvisosInteligentesReglas.evaluar(EntradaAvisosInteligentes(
            limite: limite, gastado: gastado, diaDeHoy: dia, diasDelMes: diasDelMes, meses: meses,
            yaAvisados: yaAvisados))
        let moneda = budget.currencyCode
        return avisos.map { aviso in
            let titulo: String
            let cuerpo: String
            switch aviso {
            case let .aPunto(prediccion, _):
                titulo = PresupuestosIAAvisosText.Aviso.aPuntoTitulo(budget.name)
                cuerpo = PresupuestosIAAvisosText.Aviso.aPuntoCuerpo(
                    prediccion: PresupuestosIAAvisosText.monto(prediccion, moneda),
                    limite: PresupuestosIAAvisosText.monto(limite, moneda),
                    dias: diasDelMes - dia)
            case let .ritmoAlto(porcentaje):
                titulo = PresupuestosIAAvisosText.Aviso.ritmoAltoTitulo(budget.name)
                cuerpo = PresupuestosIAAvisosText.Aviso.ritmoAltoCuerpo(porcentaje)
            case .buenaRacha:
                titulo = PresupuestosIAAvisosText.Aviso.buenaRachaTitulo(budget.name)
                cuerpo = PresupuestosIAAvisosText.Aviso.buenaRachaCuerpo
            }
            return EnvioAvisoInteligente(
                budgetID: budget.id, aviso: aviso, titulo: titulo, cuerpo: cuerpo,
                identificador: "presupuestoIA-\(aviso.clave)-\(budget.id.uuidString)-\(periodKey)")
        }
    }

    /// Evalúa y manda. `enviar` devuelve si iOS aceptó (o si se guardó con los avisos apagados): solo entonces se marca
    /// el tope, como el aviso del umbral más alto (`BudgetAlertService.notifyCrossedThresholds`).
    static func evaluarYEnviar(
        budgets: [Budget],
        transacciones: [TransactionItem],
        ajuste: GroupBridgeStatsAdjustment,
        tracker: BudgetAlertTracker,
        now: Date = .now,
        calendar calendarioPedido: Calendar? = nil,
        enviar: ((EnvioAvisoInteligente, Budget) async -> Bool)? = nil
    ) async {
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        let enviar = enviar ?? { envio, budget in await mandar(envio, budget: budget, now: now, calendar: calendar) }
        for budget in budgets where aplicaA(periodType: budget.periodType) {
            let intervalo = BudgetPeriodInterval.current(for: budget, now: now, calendar: calendar)
            let limite = LimiteDelPresupuesto.delPeriodo(budget, intervalo: intervalo, ahora: now, calendar: calendar).limite
            guard limite > 0 else { continue }
            let gastado = BudgetsViewModel.calculateSpending(
                budget: budget, transactions: transacciones, interval: intervalo, adjustment: ajuste)
            let meses = HistoriaDelPresupuesto.meses(
                de: budget, transacciones: transacciones, ajuste: ajuste, now: now, calendar: calendar)
            let periodKey = tracker.periodKey(for: budget)
            let lista = envios(budget: budget, limite: limite, gastado: gastado, meses: meses,
                               yaAvisados: tracker.avisosInteligentesEnviados(budgetID: budget.id, periodKey: periodKey),
                               periodKey: periodKey, now: now, calendar: calendar)
            for envio in lista where await enviar(envio, budget) {
                tracker.marcarAvisoInteligente(envio.aviso.clave, budgetID: budget.id, periodKey: periodKey)
            }
        }
    }

    /// El envío real: «a punto» con sus dos botones y su ajuste pendiente para el detalle; los otros dos, sin botones.
    private static func mandar(_ envio: EnvioAvisoInteligente, budget: Budget, now: Date, calendar: Calendar) async -> Bool {
        var categoria: String?
        if case let .aPunto(prediccion, ajuste) = envio.aviso {
            let fin = calendar.dateInterval(of: .month, for: now)?.end ?? now
            AjustesAPuntoPendientes().guardar(.init(prediccion: prediccion, ajuste: ajuste, hasta: fin), para: budget.id)
            categoria = await Avisos24Categorias.registrarPresupuestoAPunto(
                budgetID: budget.id, monto: PresupuestosIAAvisosText.monto(ajuste, budget.currencyCode))
        }
        return await NotificationService.shared.sendNotification(
            title: envio.titulo, body: envio.cuerpo, deepLink: BudgetAlertRouting.deepLink(for: budget.id),
            identifier: envio.identificador, tipo: envio.aviso.tipo, categoria: categoria)
    }
}
