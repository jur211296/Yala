//
//  SoloGastosCuentasTests.swift
//  YalaTests
//
//  Lote A de la auditoría 2.4 del modo «Solo gastos» (2-dic-2026): crear y editar una cuenta no hablan de saldo.
//  Editar enseña «Gastado hasta hoy» en vez de «Ajuste» y «Nuevo saldo»; el asistente de «Nueva cuenta» no pregunta el
//  saldo; el formulario deja crear sin «Saldo inicial»; la hoja de la cuenta dice «Gasto por día» con la barra entera.
//  Cada caso fija también que con el modo apagado nada cambia.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

// MARK: - Asistente de «Nueva cuenta»

@Suite("Solo gastos · el asistente de Nueva cuenta no pregunta el saldo")
struct SoloGastosAsistenteCuentaTests {
    typealias L = AsistenteCuentaLogica

    @Test func conElModo_cuatroPasosSinSaldo() {
        #expect(L.pasos(tipo: .checking, diaDePago: nil, soloGastos: true) == [.tipo, .moneda, .nombre, .resumen])
        #expect(L.pasos(tipo: .cash, diaDePago: nil, soloGastos: true).count == 4)
    }

    @Test func conElModo_tarjetaSinLaPreguntaDeLoQueDebe() {
        #expect(L.pasos(tipo: .creditCard, diaDePago: 5, soloGastos: true)
                == [.tipo, .moneda, .nombre, .cierre, .pago, .recordatorio, .resumen])
    }

    @Test func sinElModo_nadaCambia() {
        #expect(L.pasos(tipo: .checking, diaDePago: nil, soloGastos: false)
                == [.tipo, .moneda, .nombre, .saldo, .resumen])
        #expect(L.pasos(tipo: .checking, diaDePago: nil) == [.tipo, .moneda, .nombre, .saldo, .resumen])
    }

    @MainActor
    @Test func elEstado_sigueAlModo_yUsarFormularioNoLlevaSaldo() {
        let estado = AsistenteCuentaEstado()
        estado.empezar(monedaPrincipal: "PEN", nombresExistentes: [])
        estado.soloGastos = true
        #expect(!estado.pasos.contains(.saldo))
        estado.tipo = .savings
        estado.navegador.avanzar(en: estado.pasos)          // → moneda
        estado.navegador.avanzar(en: estado.pasos)          // → nombre
        estado.nombre = "Viaje"
        estado.navegador.avanzar(en: estado.pasos)          // → resumen, sin pasar por el saldo
        #expect(estado.navegador.actual == .resumen)
        estado.usarFormulario()
        guard case .formulario(let prefill?) = estado.modo else {
            Issue.record("«Usar formulario» no llevó lo respondido: \(estado.modo)")
            return
        }
        #expect(prefill.balanceMagnitude == nil, "Con el modo, el formulario no recibe un saldo que no se preguntó.")
    }

    @MainActor
    @Test func elEstado_sinElModo_preguntaElSaldo() {
        let estado = AsistenteCuentaEstado()
        estado.empezar(monedaPrincipal: "PEN", nombresExistentes: [])
        #expect(estado.pasos.contains(.saldo))
    }

    @MainActor
    @Test func elBorrador_conElModo_naceEnCero() {
        let r = L.Respuestas(nombre: "Caja")
        #expect(L.borrador(r).balances.isEmpty, "La cuenta del asistente nace sin saldo inicial.")
    }
}

// MARK: - «Gastado hasta hoy»

@Suite("Solo gastos · «Gastado hasta hoy» de Editar cuenta")
struct GastadoHastaHoyLogicaTests {
    typealias G = GastadoHastaHoyLogica

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    private static func fecha(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendario.date(from: DateComponents(year: y, month: m, day: d, hour: h)) ?? .distantPast
    }

    private static let hoy = fecha(2026, 12, 2)

    private static func fila(_ fecha: Date, _ importe: Double, ajuste: String? = nil, ingreso: Bool? = false) -> G.Fila {
        G.Fila(fecha: fecha, importe: importe, tipoAjuste: ajuste, categoriaEsIngreso: ingreso)
    }

    @MainActor @Test func sumaLosGastos_sinIngresosAjustesNiTransferencias() {
        let filas = [
            Self.fila(Self.fecha(2026, 11, 25), -100),
            Self.fila(Self.fecha(2026, 12, 1), -50),
            Self.fila(Self.fecha(2026, 11, 10), 3_000, ingreso: true),
            Self.fila(Self.fecha(2026, 11, 1), 2_000, ajuste: InitialBalanceService.typeInitialBalance, ingreso: nil),
            Self.fila(Self.fecha(2026, 11, 20), -400, ajuste: InitialBalanceService.typeAdjustment, ingreso: nil),
            Self.fila(Self.fecha(2026, 11, 28), -70, ajuste: TransactionItem.adjustmentTypeTransfer, ingreso: nil),
        ]
        let r = G.resumen(filas, ahora: Self.hoy, calendario: Self.calendario)
        #expect(abs(r.total - 150) < 0.001)
        #expect(r.desde == Self.fecha(2026, 11, 25), "«Desde» es el primer gasto, no el saldo inicial ni el ingreso.")
        #expect(abs(r.esteMes - 50) < 0.001)
    }

    @Test func unaDevolucionResta_comoLaTarjetaDelPanel() {
        let filas = [
            Self.fila(Self.fecha(2026, 12, 1), -100),
            Self.fila(Self.fecha(2026, 12, 1, 15), 30),       // devolución en una categoría de gasto
        ]
        let r = G.resumen(filas, ahora: Self.hoy, calendario: Self.calendario)
        #expect(abs(r.total - 70) < 0.001)
        #expect(abs(r.esteMes - 70) < 0.001)
    }

    @Test func lofechadoDespuesDeHoyNoCuenta() {
        let filas = [
            Self.fila(Self.fecha(2026, 12, 2, 23), -10),      // hoy, tarde: cuenta
            Self.fila(Self.fecha(2026, 12, 3, 0), -999),      // mañana a medianoche: no
        ]
        let r = G.resumen(filas, ahora: Self.hoy, calendario: Self.calendario)
        #expect(abs(r.total - 10) < 0.001)
    }

    @Test func sinGastos_ceroYSinFecha() {
        let r = G.resumen([Self.fila(Self.fecha(2026, 11, 1), 500, ingreso: true)],
                          ahora: Self.hoy, calendario: Self.calendario)
        #expect(r.total == 0)
        #expect(r.desde == nil)
        #expect(r.esteMes == 0)
    }

    @Test func elDiaUnoAMedianoche_esDeEsteMesYNoDelAnterior() {
        let r = G.resumen([Self.fila(Self.fecha(2026, 12, 1, 0), -40), Self.fila(Self.fecha(2026, 11, 30, 23), -5)],
                          ahora: Self.hoy, calendario: Self.calendario)
        #expect(abs(r.esteMes - 40) < 0.001)
        #expect(abs(r.total - 45) < 0.001)
    }
}

// MARK: - Formulario de cuenta

@Suite("Solo gastos · el formulario de cuenta sin saldos", .serialized)
@MainActor
struct SoloGastosFormularioCuentaTests {

    @Test func nuevaCuenta_conElModo_guardaSinSaldoInicial_ySinElModoLoPide() {
        let conModo = AccountFormViewModel(accountToEdit: nil, existingNames: [])
        conModo.hidesBalances = true
        conModo.name = "Caja"
        #expect(conModo.canSave, "Con el modo la cuenta nace en 0: «Guardar» no espera un saldo.")
        #expect(conModo.balanceArea == .none)

        let sinModo = AccountFormViewModel(accountToEdit: nil, existingNames: [])
        sinModo.name = "Caja"
        #expect(!sinModo.canSave, "Sin el modo, una cuenta nueva sigue pidiendo su saldo inicial.")
        #expect(sinModo.balanceArea == .entry)
    }

    @Test func editar_conElModo_enseñaGastadoHastaHoy_ySinElModoElEditorDeSiempre() throws {
        let context = try makeTestContext()
        let account = Account(name: "BCP", currencyCode: "PEN", colorHex: "#6366F1", iconName: "building.columns",
                              type: AccountType.checking.rawValue)
        context.insert(account)
        try context.save()

        let conModo = AccountFormViewModel(accountToEdit: account, existingNames: [])
        conModo.hidesBalances = true
        #expect(conModo.balanceArea == .spentToDate)

        let sinModo = AccountFormViewModel(accountToEdit: account, existingNames: [])
        sinModo.editsTodayBalance = true
        #expect(sinModo.balanceArea == .todayBalanceEditor)
    }

    @Test func sumarEnTuDineroHoy_noSaleConElModo() {
        let conModo = AccountFormViewModel(accountToEdit: nil, existingNames: [])
        conModo.hidesBalances = true
        #expect(!conModo.showsCountsInMoneyToggle)
        let sinModo = AccountFormViewModel(accountToEdit: nil, existingNames: [])
        #expect(sinModo.showsCountsInMoneyToggle)
    }

    @Test func conElModo_guardarNoEscribeSaldoInicial_aunqueQuedeTextoEnElCampo() throws {
        let context = try makeTestContext()
        let vm = AccountFormViewModel(accountToEdit: nil, existingNames: [])
        vm.setContext(context)
        vm.hidesBalances = true
        vm.name = "Efectivo QA"
        vm.balanceText = "500"                    // lo que viniera de antes no se guarda: el campo no está
        #expect(vm.saveAccount(context: context))
        let rows = try context.fetch(FetchDescriptor<TransactionItem>())
        #expect(rows.isEmpty, "La cuenta nace en 0: no se escribe ningún saldo inicial.")
    }
}

// MARK: - Hoja de la cuenta y Tendencias

@Suite("Solo gastos · «Gasto por día» y la barra entera")
struct SoloGastosFlujoCuentaTests {

    @Test func laBarraDeGastos_conElModo_seMideSoloContraLoGastado() {
        // La semilla tiene ingresos en la cuenta; con el modo se ocultan y la barra salía a ~20 %.
        #expect(CashFlowBarScale.maximum(income: 5_000, expense: 1_000, isExpensesOnlyMode: true) == 1_000)
        #expect(CashFlowBarScale.maximum(income: 5_000, expense: 1_000, isExpensesOnlyMode: false) == 5_000)
    }

    @Test func elTitulo_sigueLaAgrupacionDeLaGrafica() {
        typealias T = L10n.AsistenteCuenta.SoloGastos
        #expect(T.gastoPor(.day) == T.string("expensesOnly.perDay"))
        #expect(T.gastoPor(.week) == T.string("expensesOnly.perWeek"))
        #expect(T.gastoPor(.month) == T.string("expensesOnly.perMonth"))
        #expect(T.gastoPor(.year) == T.string("expensesOnly.perYear"))
        #expect(Set([T.gastoPor(.day), T.gastoPor(.week), T.gastoPor(.month), T.gastoPor(.year)]).count == 4)
    }
}

// MARK: - Textos

@Suite("Solo gastos · los textos nuevos en los 16 idiomas")
struct SoloGastosCuentasStringsTests {

    static let locales = ["de", "en-GB", "en", "es-419", "es-AR", "es-ES", "es", "fr", "it", "ja", "nl", "pl",
                          "pt-BR", "pt-PT", "pt", "zh-Hans"]

    static let keys = [
        "asistenteCuenta.currency.subtitleExpensesOnly",
        "asistenteCuenta.expensesOnly.spentToDate",
        "asistenteCuenta.expensesOnly.sinceThisMonth",
        "asistenteCuenta.expensesOnly.addMissing",
        "asistenteCuenta.expensesOnly.perDay",
        "asistenteCuenta.expensesOnly.perWeek",
        "asistenteCuenta.expensesOnly.perMonth",
        "asistenteCuenta.expensesOnly.perYear",
    ]

    private static func table(_ locale: String, file: StaticString = #filePath) throws -> [String: String] {
        let repoRoot = URL(fileURLWithPath: "\(file)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = repoRoot.appending(path: "Yala/Resources/\(locale).lproj/AsistenteCuenta.strings")
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        return plist as? [String: String] ?? [:]
    }

    @Test(arguments: locales)
    func cadaIdioma_traeLasClavesNuevas(_ locale: String) throws {
        let t = try Self.table(locale)
        for key in Self.keys {
            let value = try #require(t[key], "Falta \(key) en \(locale).")
            #expect(!value.isEmpty)
        }
        let since = try #require(t["asistenteCuenta.expensesOnly.sinceThisMonth"])
        #expect(since.contains("%1$@") && since.contains("%2$@"), "«Desde … · Este mes …» sin sus dos huecos en \(locale).")
    }

    @Test func elEspañolDiceLoDelInforme() throws {
        let es = try Self.table("es")
        #expect(es["asistenteCuenta.currency.subtitleExpensesOnly"] == "Es la moneda en la que anotas sus gastos.")
        #expect(es["asistenteCuenta.expensesOnly.spentToDate"] == "Gastado hasta hoy")
        #expect(es["asistenteCuenta.expensesOnly.addMissing"] == "Agregar un gasto que faltó")
        #expect(es["asistenteCuenta.expensesOnly.perDay"] == "Gasto por día")
        // El texto de siempre no cambia: con el modo apagado se sigue leyendo el de antes.
        #expect(es["asistenteCuenta.currency.subtitle"] == "Es la moneda en la que verás su saldo.")
    }
}
