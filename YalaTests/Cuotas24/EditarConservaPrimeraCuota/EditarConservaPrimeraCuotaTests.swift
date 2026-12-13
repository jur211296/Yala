//
//  EditarConservaPrimeraCuotaTests.swift
//  YalaTests
//
//  Editar una compra que ya va por su cuota 2 o 3 no mueve la primera cuota (card YAL-389): ni desde «Editar cuotas»
//  del detalle ni desde el chip de cuotas de Nuevo registro. Antes, el chip medía la gracia solo hacia adelante desde
//  la primera cuota que tocaría HOY: una primera cuota anterior salía con 0 meses y al guardar saltaba al pago del
//  corte siguiente a hoy, aunque solo se cambiara la TEA o el número de cuotas. Calendario de Lima y fechas fijas.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("Cuotas 2.4 · editar una compra en curso conserva la primera cuota")
struct EditarConservaPrimeraCuotaTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    /// Hoy: 12 de diciembre de 2026, a media mañana.
    private var hoy: Date { date(2026, 12, 12, 10) }

    /// Corte el 20, pago el 5 (la tarjeta de la laptop de Jürgen). Sin fechas: sin corte y pago 0 (fuera de 1…31).
    private func tarjeta(corte: Int? = 20, pago: Int = 5) -> Account {
        let card = Account(name: "BCP Crédito", currencyCode: "PEN", colorHex: "#6366F1", iconName: "creditcard",
                           type: AccountType.creditCard.rawValue)
        card.creditCardStatementDay = corte
        card.creditCardPaymentDay = pago
        return card
    }

    /// Una compra de hace 2 meses con sus cuotas guardadas desde la compra: el 10 de octubre entra en el corte del
    /// 20 oct y la primera cuota es el 5 de noviembre. Hoy va por la 2.
    private func compraEnCurso(card: Account? = nil, primerPago: Date? = nil) -> TransactionItem {
        let item = TransactionItem(date: date(2026, 10, 10, 19), amount: -6_399, currencyCode: "PEN")
        item.account = card ?? tarjeta()
        item.installmentCount = 12
        item.installmentFirstDueDate = primerPago ?? date(2026, 11, 5)
        return item
    }

    // MARK: - El chip de cuotas de Nuevo registro (editar un gasto ya guardado)

    /// Cambiar solo la TEA desde el chip y guardar deja la misma primera cuota.
    @Test func chip_soloLaTEA_conservaLaPrimeraCuota() throws {
        let item = compraEnCurso()
        let iniciales = try #require(CompraEnCuotasService.elegidas(de: item, hoy: hoy, calendar: calendar))
        var elegidas = iniciales
        elegidas.tea = 0.455
        let accion = CuotasChipLogic.accionAlGuardar(elegidas: elegidas, iniciales: iniciales, muestraChip: true,
                                                     teniaCuotas: true)
        #expect(accion == .poner(elegidas))
        CompraEnCuotasService.escribir(elegidas, en: item, yaGuardada: true, hoy: hoy, calendar: calendar)
        #expect(item.installmentFirstDueDate == date(2026, 11, 5))
        #expect(item.installmentAnnualRate == 0.455)
    }

    /// Cambiar solo el número de cuotas desde el chip y guardar deja la misma primera cuota.
    @Test func chip_soloLasCuotas_conservaLaPrimeraCuota() throws {
        let item = compraEnCurso()
        var elegidas = try #require(CompraEnCuotasService.elegidas(de: item, hoy: hoy, calendar: calendar))
        elegidas.cuotas = 18
        CompraEnCuotasService.escribir(elegidas, en: item, yaGuardada: true, hoy: hoy, calendar: calendar)
        #expect(item.installmentFirstDueDate == date(2026, 11, 5))
        #expect(item.installmentCount == 18)
    }

    /// De 1 a 12 meses atrás, con 0 a 3 meses de gracia del banco, y con la primera cuota guardada desde la compra o
    /// desde el día en que se pasó a cuotas: la ida y vuelta por el chip no la mueve.
    @Test(arguments: 1...12)
    func chip_idaYVuelta_noMueveLaPrimeraCuota(meses m: Int) throws {
        let compra = try #require(calendar.date(byAdding: .month, value: -m, to: date(2026, 12, 15, 12)))
        let card = tarjeta()
        for base in [CompraEnCuotasLogic.BaseDeLaPrimeraCuota.yaIbaEnCuotas, .laPasoAhora] {
            for gracia in 0...3 {
                let guardado = CompraEnCuotasLogic.primeraCuota(
                    fechaCompra: compra, hoy: hoy, base: base, statementDay: 20, paymentDay: 5,
                    mesesDeGracia: gracia, calendar: calendar).pago
                let item = TransactionItem(date: compra, amount: -1_200, currencyCode: "PEN")
                item.account = card
                item.installmentCount = 6
                item.installmentFirstDueDate = guardado
                var elegidas = try #require(CompraEnCuotasService.elegidas(de: item, hoy: hoy, calendar: calendar))
                elegidas.tea = 0.3
                CompraEnCuotasService.escribir(elegidas, en: item, yaGuardada: true, hoy: hoy, calendar: calendar)
                #expect(item.installmentFirstDueDate == guardado,
                        "\(m) meses, \(base), gracia \(gracia): el chip la movió de \(guardado)")
            }
        }
    }

    /// Cambiar la gracia a propósito sí mueve la primera cuota, y la mueve desde lo guardado (un mes después).
    @Test func chip_cambiarLaGraciaAProposito_laMueveDesdeLoGuardado() throws {
        let item = compraEnCurso()
        var elegidas = try #require(CompraEnCuotasService.elegidas(de: item, hoy: hoy, calendar: calendar))
        #expect(elegidas.mesesDeGracia == 0)
        elegidas.mesesDeGracia = 1
        CompraEnCuotasService.escribir(elegidas, en: item, yaGuardada: true, hoy: hoy, calendar: calendar)
        #expect(item.installmentFirstDueDate == date(2026, 12, 5))
    }

    /// Una gracia del banco de más de tres meses (una compra de hace un año) vuelve tal cual por el chip.
    @Test func chip_graciaDeMasDeTresMeses_seConserva() throws {
        let item = TransactionItem(date: date(2025, 12, 15, 12), amount: -900, currencyCode: "PEN")
        item.account = tarjeta()
        item.installmentCount = 12
        item.installmentFirstDueDate = date(2026, 6, 5)              // 5 meses después del pago de la compra
        var elegidas = try #require(CompraEnCuotasService.elegidas(de: item, hoy: hoy, calendar: calendar))
        #expect(elegidas.mesesDeGracia == 5)
        elegidas.tea = 0.2
        CompraEnCuotasService.escribir(elegidas, en: item, yaGuardada: true, hoy: hoy, calendar: calendar)
        #expect(item.installmentFirstDueDate == date(2026, 6, 5))
    }

    /// Una tarjeta sin días de corte ni de pago: la primera cuota guardada (un mes después de la compra) tampoco se
    /// mueve al editar desde el chip.
    @Test func chip_tarjetaSinFechas_conservaLaPrimeraCuota() throws {
        let item = compraEnCurso(card: tarjeta(corte: nil, pago: 0), primerPago: date(2026, 11, 10))
        var elegidas = try #require(CompraEnCuotasService.elegidas(de: item, hoy: hoy, calendar: calendar))
        elegidas.tea = 0.2
        CompraEnCuotasService.escribir(elegidas, en: item, yaGuardada: true, hoy: hoy, calendar: calendar)
        #expect(item.installmentFirstDueDate == date(2026, 11, 10))
    }

    /// Tarjeta sin fechas con la primera cuota guardada desde la compra en el mes de hoy + 1 o después (revisor, ronda 1):
    /// la base de hoy cae en otro día del mes, así que solo la de la compra la reproduce. Antes se movía unos días.
    /// Gracia 0: compra del 5 dic, cuota el 5 ene. Gracia 2 y 3: compra del 10 oct, cuota el 10 ene y el 10 feb.
    @Test(arguments: [0, 2, 3])
    func chip_tarjetaSinFechas_cuotaEnElMesDeHoyMasUno_seConserva(gracia: Int) throws {
        let compra = gracia == 0 ? date(2026, 12, 5, 12) : date(2026, 10, 10, 12)
        let guardado = gracia == 0 ? date(2027, 1, 5) : (gracia == 2 ? date(2027, 1, 10) : date(2027, 2, 10))
        let item = TransactionItem(date: compra, amount: -900, currencyCode: "PEN")
        item.account = tarjeta(corte: nil, pago: 0)
        item.installmentCount = 6
        item.installmentFirstDueDate = guardado
        var elegidas = try #require(CompraEnCuotasService.elegidas(de: item, hoy: hoy, calendar: calendar))
        #expect(elegidas.mesesDeGracia == gracia)
        elegidas.tea = 0.2
        CompraEnCuotasService.escribir(elegidas, en: item, yaGuardada: true, hoy: hoy, calendar: calendar)
        #expect(item.installmentFirstDueDate == guardado)
    }

    /// Abrir el chip y confirmar sin tocar nada no reescribe las cuotas.
    @Test func chip_sinCambios_noReescribe() throws {
        let item = compraEnCurso()
        let iniciales = try #require(CompraEnCuotasService.elegidas(de: item, hoy: hoy, calendar: calendar))
        #expect(CuotasChipLogic.accionAlGuardar(elegidas: iniciales, iniciales: iniciales, muestraChip: true,
                                                teniaCuotas: true) == .nada)
    }

    // MARK: - «Pasar a cuotas» y una compra nueva siguen como antes

    /// Un gasto guardado SIN cuotas que se pasa a cuotas desde el chip: la primera cuota cuenta desde hoy, como siempre.
    @Test func chip_pasarACuotasUnGastoGuardado_cuentaDesdeHoy() {
        let item = TransactionItem(date: date(2026, 10, 10, 19), amount: -900, currencyCode: "PEN")
        item.account = tarjeta()
        #expect(CompraEnCuotasService.elegidas(de: item, hoy: hoy, calendar: calendar) == nil)
        let seis = CuotasElegidas(cuotas: 6, tea: 0, mesesDeGracia: 0)
        CompraEnCuotasService.escribir(seis, en: item, yaGuardada: true, hoy: hoy, calendar: calendar)
        // Hoy 12 dic: entra en el corte del 20 dic, que se paga el 5 ene.
        #expect(item.installmentFirstDueDate == date(2027, 1, 5))
    }

    /// Un gasto nuevo con cuotas desde el chip: la primera cuota cuenta desde la compra, como siempre.
    @Test func chip_gastoNuevo_cuentaDesdeLaCompra() {
        let item = TransactionItem(date: date(2026, 12, 12, 9), amount: -900, currencyCode: "PEN")
        item.account = tarjeta()
        let seis = CuotasElegidas(cuotas: 6, tea: 0, mesesDeGracia: 1)
        CompraEnCuotasService.escribir(seis, en: item, yaGuardada: false, hoy: hoy, calendar: calendar)
        #expect(item.installmentFirstDueDate == date(2027, 2, 5))
    }

    // MARK: - «Editar cuotas» del detalle

    /// El editor carga la base y la gracia de lo guardado (`baseGuardada`) y guarda con `primeraCuota(…base:)`, que no
    /// mira la TEA ni las cuotas: guardar sin tocar la primera cuota la deja igual.
    @Test func editor_compraEnCurso_conservaLaPrimeraCuota() {
        let item = compraEnCurso()
        let leido = CompraEnCuotasLogic.baseGuardada(
            primerPago: date(2026, 11, 5), fechaCompra: item.date, hoy: hoy, statementDay: 20, paymentDay: 5,
            calendar: calendar)
        let alGuardar = CompraEnCuotasLogic.primeraCuota(
            fechaCompra: item.date, hoy: hoy, base: leido.base, statementDay: 20, paymentDay: 5,
            mesesDeGracia: leido.mesesDeGracia, calendar: calendar).pago
        #expect(alGuardar == date(2026, 11, 5))
    }

    /// Lo mismo con una tarjeta sin fechas: antes la base solo se leía desde la compra si el corte había cerrado, y sin
    /// día de pago nunca «cerraba», así que editar movía la primera cuota a un mes desde hoy.
    @Test func editor_tarjetaSinFechas_conservaLaPrimeraCuota() {
        let item = compraEnCurso(card: tarjeta(corte: nil, pago: 0), primerPago: date(2026, 11, 10))
        let leido = CompraEnCuotasLogic.baseGuardada(
            primerPago: date(2026, 11, 10), fechaCompra: item.date, hoy: hoy, statementDay: nil, paymentDay: 0,
            calendar: calendar)
        let alGuardar = CompraEnCuotasLogic.primeraCuota(
            fechaCompra: item.date, hoy: hoy, base: leido.base, statementDay: nil, paymentDay: 0,
            mesesDeGracia: leido.mesesDeGracia, calendar: calendar).pago
        #expect(alGuardar == date(2026, 11, 10))
    }
}

/// El cableado del formulario de cuotas abierto desde el chip (revisor, ronda 1): las pruebas de arriba llaman al
/// servicio, y si la vista dejara de cargar o de devolver la base, el chip volvería a escribir desde hoy sin que ninguna
/// cayera. Se leen las líneas sin comentarios.
@Suite("Cuotas 2.4 · editar conserva la primera cuota · cableado del formulario")
struct EditarConservaPrimeraCuotaCableadoTests {

    private func codigo(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let texto = try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
        return texto.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.hasPrefix("//") }
            .joined(separator: " ")
    }

    @Test func elFormulario_cargaUsaYDevuelveLaBaseGuardada() throws {
        let vista = try codigo("Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift")
        // Carga: del chip (solo si el registro ya estaba guardado) y de «Editar cuotas».
        #expect(vista.contains("baseCargada = previa.yaGuardada ? elegidas.base : nil"))
        #expect(vista.contains("baseCargada = guardada.base"))
        // Sin tope de 3 meses al cargar del chip.
        #expect(vista.contains("mesesDeGracia = max(0, elegidas.mesesDeGracia)"))
        #expect(!vista.contains("mesesDeGracia = min(3, max(0, elegidas.mesesDeGracia))"))
        // Usa la base al calcular la primera cuota y la devuelve al chip.
        #expect(vista.contains("yaGuardada: yaGuardada, base: baseCargada,"))
        #expect(vista.contains("mesesDeGracia: mesesDeGracia, base: baseCargada))"))
    }

    @Test func elServicio_escribeConLaBaseElegida() throws {
        let servicio = try codigo("Yala/App/Logic/Cuotas24/CompraEnCuotasService.swift")
        #expect(servicio.contains("yaGuardada: yaGuardada, base: elegidas.base, hoy: hoy, calendar: calendar)"))
    }
}
