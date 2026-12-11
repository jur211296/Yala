//
//  VentaCuotasServiceTests.swift
//  YalaTests
//
//  Ventas en cuotas 2.4 de punta a punta sobre un almacén en disco: guardar la venta, cobrar con «Cobré» y con «Una
//  parte», y lo que eso hace en la cuenta, en los ingresos del mes (`GroupBridgeStatsAdjustment`, que alimenta Panel,
//  Estadísticas, Flujo y Reportes), en la ficha de la persona y en Planificados. Molde del andamio:
//  `PrestamosPuenteTests` (tres stores, `autosaveEnabled = false`).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Ventas en cuotas 2.4 · guardar y cobrar", .serialized)
@MainActor
struct VentaCuotasServiceTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h)) ?? .distantPast
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration("VCS-Personal", schema: SwiftDataConfiguration.personalSchema,
                                          url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration("VCS-Groups", schema: SwiftDataConfiguration.groupsSchema,
                                        url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let meta = ModelConfiguration("VCS-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
                                      url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(for: SwiftDataConfiguration.schema, configurations: personal, groups, meta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    /// Corre `body` con un almacén limpio, el aviso capturado (sin tocar el centro de notificaciones) y la preferencia
    /// del aviso en un `UserDefaults` propio.
    private func conAlmacen(_ body: (ModelContext, Account) throws -> Void) throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("VCS-\(UUID().uuidString)")
        defer { discardTestStoreDirectory(dir) }
        let suite = "test.ventasCuotas24.\(UUID().uuidString)"
        let previas = VentaAvisoPreferencia.almacen
        VentaAvisoPreferencia.almacen = testDefaults(suiteName: suite) ?? previas
        let reminders = GroupSettlementReminderService.shared
        let overridePrevio = reminders.ventasOverride
        reminders.ventasOverride = { _, _ in }
        defer {
            VentaAvisoPreferencia.almacen.removePersistentDomain(forName: suite)
            VentaAvisoPreferencia.almacen = previas
            reminders.ventasOverride = overridePrevio
        }
        let context = try makeContext(dir)
        let bcp = Account(name: "BCP Soles", currencyCode: "PEN", colorHex: "#111111", iconName: "banknote",
                          type: "bank")
        context.insert(bcp)
        try context.save()
        try body(context, bcp)
    }

    private func datos(_ cuenta: Account, modo: VentaCuotasLogic.Modo = .ingreso, persona: String? = "zona-diego",
                       total: Double = 1_800, cuotas: Int = 6) -> VentaCuotasService.Datos {
        VentaCuotasService.Datos(titulo: "iPhone 13 de 128 GB", total: total, cuotas: cuotas,
                                 primera: date(2026, 10, 15), cuenta: cuenta, subcategoria: nil, modo: modo,
                                 personaZoneID: persona, avisar: true)
    }

    private func ingresos(_ context: ModelContext) throws -> Double {
        let todas = try context.fetch(FetchDescriptor<TransactionItem>())
        let ajuste = GroupBridgeStatsAdjustment.build(from: todas, context: context)
        return todas.reduce(0) { suma, tx in
            guard let monto = ajuste.incomeAwareNative(tx), monto > 0 else { return suma }
            return suma + monto
        }
    }

    // MARK: - Criterio 1 y 10

    @Test("1 · Guardar crea un pago planificado de ingreso con la cuota de 300 y la última el 15 mar")
    func criterio1_guardar() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp), context: context, calendar: calendar))
            #expect(pago.transactionType == "income")
            #expect(pago.amount == 300)
            #expect(pago.nextDueDate == date(2026, 10, 15))
            #expect(pago.endDate == date(2027, 3, 15))
            #expect(pago.saleInstallmentCount == 6)
            #expect(pago.saleCountsAs == nil, "«Ingreso» es el valor por defecto y viaja vacío")
            #expect(pago.notifyOnDueDate == false, "el aviso es el de la venta, no el genérico del pago")
        }
    }

    @Test("10 · Guardar la venta no crea ningún registro: el saldo total del Panel no cambia")
    func criterio10_guardarNoTocaElSaldo() throws {
        try conAlmacen { context, bcp in
            #expect(VentaCuotasService.crear(datos(bcp), context: context, calendar: calendar) != nil)
            let registros = try context.fetchCount(FetchDescriptor<TransactionItem>())
            let gastosDeGrupo = try context.fetchCount(FetchDescriptor<SplitExpense>())
            let liquidaciones = try context.fetchCount(FetchDescriptor<SplitSettlement>())
            #expect(registros == 0)
            #expect(gastosDeGrupo == 0, "sin gasto de grupo")
            #expect(liquidaciones == 0, "sin préstamo")
        }
    }

    // MARK: - Criterio 3

    @Test("3 · «Cobré» la cuota 3: sube la cuenta 300, suma 300 a los ingresos y deja «faltan 900»")
    func criterio3_cobre() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp), context: context, calendar: calendar))
            #expect(VentaCuotasService.cobrar(pago, monto: 600, fecha: date(2026, 11, 20, 10), context: context,
                                              calendar: calendar) != nil)
            let ingresosAntes = try ingresos(context)
            let cobro = try #require(VentaCuotasService.cobrar(pago, monto: 300, fecha: date(2026, 12, 10, 10),
                                                               context: context, calendar: calendar))
            #expect(cobro.amount == 300)
            #expect(cobro.account?.id == bcp.id)
            #expect(cobro.scheduledPaymentID == pago.id.uuidString)
            let ingresosDespues = try ingresos(context)
            #expect(ingresosDespues - ingresosAntes == 300)
            let venta = try #require(VentaCuotasService.venta(of: pago, context: context))
            #expect(VentaCuotasLogic.faltan(venta) == 900)
            #expect(pago.nextDueDate == date(2027, 1, 15), "el pago planificado pasa a la cuota 4")
            #expect(pago.amount == 300)
        }
    }

    // MARK: - Criterio 4

    @Test("4 · «Una parte» de 150 deja la cuota en el 15 dic con 150 por cobrar")
    func criterio4_unaParte() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp), context: context, calendar: calendar))
            _ = VentaCuotasService.cobrar(pago, monto: 600, fecha: date(2026, 11, 20, 10), context: context,
                                          calendar: calendar)
            _ = VentaCuotasService.cobrar(pago, monto: 150, fecha: date(2026, 12, 10, 10), context: context,
                                          calendar: calendar)
            #expect(pago.nextDueDate == date(2026, 12, 15))
            #expect(pago.amount == 150)
            #expect(pago.isActive)
        }
    }

    // MARK: - Criterio 6

    @Test("6 · «Me están devolviendo»: el cobro sube la cuenta 180 y los ingresos no cambian")
    func criterio6_devolucion() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp, modo: .devolucion, total: 900, cuotas: 5),
                                                             context: context, calendar: calendar))
            #expect(pago.saleCountsAs == "repayment")
            let cobro = try #require(VentaCuotasService.cobrar(pago, monto: 180, fecha: date(2026, 12, 10, 10),
                                                               context: context, calendar: calendar))
            #expect(cobro.amount == 180, "la plata entra a la cuenta")
            let ingresosDelMes = try ingresos(context)
            #expect(ingresosDelMes == 0, "y no es ingreso del mes")
        }
    }

    @Test("6 · Control: la misma venta como «Ingreso» sí suma a los ingresos")
    func criterio6_control() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp, total: 900, cuotas: 5), context: context,
                                                             calendar: calendar))
            _ = VentaCuotasService.cobrar(pago, monto: 180, fecha: date(2026, 12, 10, 10), context: context,
                                          calendar: calendar)
            let ingresosDelMes = try ingresos(context)
            #expect(ingresosDelMes == 180)
        }
    }

    // MARK: - Criterio 9

    @Test("9 · Cobrar desde la ficha o desde Cuotas deja el mismo número")
    func criterio9_mismoNumero() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp), context: context, calendar: calendar))
            _ = VentaCuotasService.cobrar(pago, monto: 600, fecha: date(2026, 11, 20, 10), context: context,
                                          calendar: calendar)
            let ventas = VentaCuotasService.ventas(context: context).map(\.venta)
            let ficha = VentaCuotasLogic.faltaDePersona(ventas, zoneID: "zona-diego")
            let cuotas = ventas.map(VentaCuotasLogic.faltan)
            #expect(ficha == ["PEN": 1_200])
            #expect(cuotas == [1_200])
        }
    }

    // MARK: - Criterio 13

    @Test("13 · La última cuota cobrada apaga el pago y lo saca de la proyección genérica")
    func criterio13_terminada() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp), context: context, calendar: calendar))
            _ = VentaCuotasService.cobrar(pago, monto: 1_800, fecha: date(2026, 12, 10, 10), context: context,
                                          calendar: calendar)
            #expect(pago.isActive == false)
            let todos = try context.fetch(FetchDescriptor<ScheduledPayment>())
            #expect(VentasEnFlujo.sinVentas(todos).isEmpty, "la venta nunca entra por la proyección genérica")
        }
    }

    // MARK: - Borrar

    @Test("Borrar sin los cobros los deja como ingresos sueltos")
    func borrarSinCobros() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp), context: context, calendar: calendar))
            _ = VentaCuotasService.cobrar(pago, monto: 300, fecha: date(2026, 12, 10, 10), context: context,
                                          calendar: calendar)
            #expect(VentaCuotasService.borrar(pago, conCobros: false, context: context))
            let quedan = try context.fetch(FetchDescriptor<TransactionItem>())
            #expect(quedan.count == 1)
            #expect(quedan.first?.scheduledPaymentID == nil)
            let pagos = try context.fetchCount(FetchDescriptor<ScheduledPayment>())
            #expect(pagos == 0)
        }
    }

    @Test("Reconciliar devuelve el pago a lo que dicen los cobros cuando la Bandeja lo avanzó de más")
    func reconciliar() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp), context: context, calendar: calendar))
            _ = VentaCuotasService.cobrar(pago, monto: 150, fecha: date(2026, 10, 15, 10), context: context,
                                          calendar: calendar)
            pago.nextDueDate = date(2026, 11, 15)
            pago.amount = 300
            try context.save()
            VentaCuotasService.reconciliarTodas(context: context, calendar: calendar)
            #expect(pago.nextDueDate == date(2026, 10, 15))
            #expect(pago.amount == 150)
        }
    }

    // MARK: - La Bandeja sigue a lo cobrado (revisor del gate, ítem ocurrencia-de-pago-planificado)

    @Test("Cobrar la cuota 1 con la 2 atrasada deja la fecha pagada en la cuota 1, por debajo de la que toca")
    func cobrarConAtrasadaNoTapaLaSiguiente() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp), context: context, calendar: calendar))
            #expect(VentaCuotasService.cobrar(pago, monto: 300, fecha: date(2026, 12, 10, 10), context: context,
                                              calendar: calendar) != nil)
            #expect(pago.nextDueDate == date(2026, 11, 15), "la cuota 2, atrasada, es la que toca")
            #expect(pago.lastPaidDate == date(2026, 10, 15), "la fecha pagada es la de la cuota 1, no la de hoy")
            let pagada = try #require(pago.lastPaidDate)
            #expect(pagada < pago.nextDueDate, "si no, el arranque de la Bandeja saltaría la cuota 2 sin borrador")
        }
    }

    @Test("Cobrar una cuota con su borrador esperando en la Bandeja lo retira: aprobarlo la cobraría dos veces")
    func cobrarRetiraElBorradorDeEsaCuota() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp), context: context, calendar: calendar))
            _ = ScheduledPaymentDraftService.createDraftForOccurrence(from: pago, date: date(2026, 10, 15),
                                                                      context: context)
            try context.save()
            #expect(VentaCuotasService.cobrar(pago, monto: 300, fecha: date(2026, 10, 15, 10), context: context,
                                              calendar: calendar) != nil)
            let pendientes = try context.fetch(FetchDescriptor<InboxDraft>()).filter { $0.statusRaw == "pending" }
            #expect(pendientes.isEmpty)
        }
    }

    @Test("«Una parte» deja el borrador de esa cuota pidiendo solo lo que falta")
    func unaParteAjustaElBorrador() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp), context: context, calendar: calendar))
            _ = ScheduledPaymentDraftService.createDraftForOccurrence(from: pago, date: date(2026, 10, 15),
                                                                      context: context)
            try context.save()
            #expect(VentaCuotasService.cobrar(pago, monto: 100, fecha: date(2026, 10, 15, 10), context: context,
                                              calendar: calendar) != nil)
            let pendientes = try context.fetch(FetchDescriptor<InboxDraft>()).filter { $0.statusRaw == "pending" }
            #expect(pendientes.count == 1)
            #expect(pendientes.first?.amount == 200)
        }
    }

    @Test("Con algo cobrado, la venta no pasa a una cuenta de otra moneda: lo cobrado se sumaría mal")
    func editarNoCambiaDeMonedaConCobros() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp), context: context, calendar: calendar))
            _ = VentaCuotasService.cobrar(pago, monto: 300, fecha: date(2026, 10, 15, 10), context: context,
                                          calendar: calendar)
            let dolares = Account(name: "Ahorros USD", currencyCode: "USD", colorHex: "#222222", iconName: "banknote",
                                  type: "bank")
            context.insert(dolares)
            try context.save()
            #expect(!VentaCuotasService.editar(pago, datos: datos(dolares), context: context, calendar: calendar))
            #expect(pago.account?.id == bcp.id)
            #expect(pago.currencyCode == "PEN")
            let otraEnSoles = Account(name: "Interbank", currencyCode: "PEN", colorHex: "#333333", iconName: "banknote",
                                      type: "bank")
            context.insert(otraEnSoles)
            try context.save()
            #expect(VentaCuotasService.editar(pago, datos: datos(otraEnSoles), context: context, calendar: calendar))
        }
    }

    /// Corre `body` con el servicio de avisos atado al almacén y Bandeja › Avisos en una carpeta temporal.
    private func conBandeja(_ context: ModelContext, _ body: () throws -> Void) rethrows {
        let reminders = GroupSettlementReminderService.shared
        reminders.setContext(context)
        let carpeta = FileManager.default.temporaryDirectory
            .appendingPathComponent("VCS-avisos-\(UUID().uuidString)", isDirectory: true)
        AvisosGuardados24Almacen.carpetaDePrueba = carpeta
        defer {
            reminders.setContext(nil)
            AvisosGuardados24Almacen.carpetaDePrueba = nil
            if FileManager.default.fileExists(atPath: carpeta.path) {
                do { try FileManager.default.removeItem(at: carpeta) } catch {
                    print("VentaCuotasServiceTests: Error borrando la carpeta de avisos: \(error)")
                }
            }
        }
        try body()
    }

    @Test("La cuota cuyo aviso de las 9:00 ya tocó y sigue sin cobrar queda en Bandeja › Avisos, una vez")
    func cuotaVencidaQuedaEnLaBandeja() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp), context: context, calendar: calendar))
            conBandeja(context) {
                let reminders = GroupSettlementReminderService.shared
                // 20-nov a las 10:00: tocó la cuota del 15-nov; la del 15-dic, no. (La del 15-oct también tocó, pero
                // Bandeja › Avisos solo guarda los de los últimos 30 días.)
                reminders.revisarVentasVencidas(now: date(2026, 11, 20, 10), calendar: calendar)
                let ids = Set(AvisosGuardados24Almacen.leer(ahora: date(2026, 11, 20, 10)).map(\.id))
                #expect(ids == [GroupSettlementReminderService.idVenta(pago.id, cuota: 2)])
                // Volver a primer plano no la repite.
                reminders.revisarVentasVencidas(now: date(2026, 11, 20, 11), calendar: calendar)
                #expect(AvisosGuardados24Almacen.leer(ahora: date(2026, 11, 20, 11)).count == 1)
            }
        }
    }

    @Test("Antes de las 9:00 del día de la cuota, y con la cuota cobrada, no se apunta nada")
    func cuotaNoVencidaOCobradaNoVaALaBandeja() throws {
        try conAlmacen { context, bcp in
            let pago = try #require(VentaCuotasService.crear(datos(bcp), context: context, calendar: calendar))
            conBandeja(context) {
                let reminders = GroupSettlementReminderService.shared
                reminders.revisarVentasVencidas(now: date(2026, 10, 15, 8), calendar: calendar)
                #expect(AvisosGuardados24Almacen.leer(ahora: date(2026, 10, 15, 8)).isEmpty)
                _ = VentaCuotasService.cobrar(pago, monto: 300, fecha: date(2026, 10, 15, 8), context: context,
                                              calendar: calendar)
                reminders.revisarVentasVencidas(now: date(2026, 10, 15, 10), calendar: calendar)
                #expect(AvisosGuardados24Almacen.leer(ahora: date(2026, 10, 15, 10)).isEmpty)
            }
        }
    }
}
