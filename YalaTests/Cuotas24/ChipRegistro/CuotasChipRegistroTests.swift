//
//  CuotasChipRegistroTests.swift
//  YalaTests
//
//  El chip de cuotas junto a «Yo» en Nuevo registro y en la Bandeja (3B y 2A de Jürgen, 11-dic-2026): cuándo se ve, qué
//  pasa al cambiar de cuenta y qué hace con el registro al guardar, y el primer pago de las cuotas elegidas antes de
//  guardar. Calendario de Lima y fechas fijas: nada lee el reloj.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("Cuotas desde el registro · chip junto a «Yo»")
struct CuotasChipRegistroTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d))!
    }

    /// La BCP Crédito de las maquetas: corte el 10, pago el 5.
    private func tarjeta() -> Account {
        let card = Account(name: "BCP Crédito", currencyCode: "PEN", colorHex: "#6366F1", iconName: "creditcard",
                           type: AccountType.creditCard.rawValue)
        card.creditCardStatementDay = 10
        card.creditCardPaymentDay = 5
        return card
    }

    private let seis = CuotasElegidas(cuotas: 6, tea: 0, mesesDeGracia: 0)

    // MARK: - Cuándo se ve

    @Test func gastoConTarjetaDeCredito_muestraElChip() {
        #expect(CuotasChipLogic.muestraChip(esGasto: true, esTransferencia: false, esTarjeta: true,
                                            tieneCompartido: false, usaMiParte: false))
    }

    @Test func debitoIngresoTransferenciaGrupoMiParteYAjuste_noMuestranElChip() {
        #expect(!CuotasChipLogic.muestraChip(esGasto: true, esTransferencia: false, esTarjeta: false,
                                             tieneCompartido: false, usaMiParte: false), "débito o efectivo")
        #expect(!CuotasChipLogic.muestraChip(esGasto: false, esTransferencia: false, esTarjeta: true,
                                             tieneCompartido: false, usaMiParte: false), "ingreso")
        #expect(!CuotasChipLogic.muestraChip(esGasto: true, esTransferencia: true, esTarjeta: true,
                                             tieneCompartido: false, usaMiParte: false), "transferencia")
        #expect(!CuotasChipLogic.muestraChip(esGasto: true, esTransferencia: false, esTarjeta: true,
                                             tieneCompartido: true, usaMiParte: false), "grupo o persona en «Yo»")
        #expect(!CuotasChipLogic.muestraChip(esGasto: true, esTransferencia: false, esTarjeta: true,
                                             tieneCompartido: false, usaMiParte: true), "«Mi parte»")
        #expect(!CuotasChipLogic.muestraChip(esGasto: true, esTransferencia: false, esTarjeta: true,
                                             tieneCompartido: false, usaMiParte: false, esAjusteDeSaldo: true),
                "ajuste de saldo")
    }

    @Test func elTipoDeCuentaDecide_esTarjeta() {
        #expect(CompraEnCuotasService.esTarjeta(tarjeta()))
        let debito = Account(name: "Ahorros", currencyCode: "PEN", colorHex: "#00C2CB", iconName: "banknote",
                             type: AccountType.savings.rawValue)
        #expect(!CompraEnCuotasService.esTarjeta(debito))
        #expect(!CompraEnCuotasService.esTarjeta(nil))
    }

    // MARK: - Cambiar de cuenta

    @Test func conCuotasElegidas_unaCuentaQueNoEsDeCredito_vuelveA1YAvisa() {
        let resultado = CuotasChipLogic.alCambiarCuenta(seis, nuevaEsTarjeta: false)
        #expect(resultado.elegidas == nil)
        #expect(resultado.avisa)
    }

    @Test func otraTarjetaDeCredito_conservaLasCuotas_sinAviso() {
        let resultado = CuotasChipLogic.alCambiarCuenta(seis, nuevaEsTarjeta: true)
        #expect(resultado.elegidas == seis)
        #expect(!resultado.avisa)
    }

    @Test func sinCuotasElegidas_cambiarDeCuenta_noAvisa() {
        let resultado = CuotasChipLogic.alCambiarCuenta(nil, nuevaEsTarjeta: false)
        #expect(resultado.elegidas == nil)
        #expect(!resultado.avisa)
    }

    // MARK: - Al guardar

    @Test func registroNuevo_con6Cuotas_seGuardaConEllas() {
        #expect(CuotasChipLogic.accionAlGuardar(elegidas: seis, iniciales: nil, muestraChip: true, teniaCuotas: false)
                == .poner(seis))
    }

    @Test func registroNuevo_en1Cuota_noTocaNada() {
        #expect(CuotasChipLogic.accionAlGuardar(elegidas: nil, iniciales: nil, muestraChip: true, teniaCuotas: false)
                == .nada)
    }

    @Test func registroNuevo_sinChip_noGuardaLasCuotasQueQuedaron() {
        // Se eligieron 6 y luego pasó a ingreso: el chip se fue y el gasto no lleva cuotas.
        #expect(CuotasChipLogic.accionAlGuardar(elegidas: seis, iniciales: nil, muestraChip: false, teniaCuotas: false)
                == .nada)
    }

    @Test func editar_sinCambiarLasCuotas_noLasReescribe() {
        #expect(CuotasChipLogic.accionAlGuardar(elegidas: seis, iniciales: seis, muestraChip: true, teniaCuotas: true)
                == .nada)
    }

    @Test func editar_cambiandoA12_lasReescribe() {
        let doce = CuotasElegidas(cuotas: 12, tea: 0.455, mesesDeGracia: 1)
        #expect(CuotasChipLogic.accionAlGuardar(elegidas: doce, iniciales: seis, muestraChip: true, teniaCuotas: true)
                == .poner(doce))
    }

    @Test func editar_quitandoLasCuotas_lasQuita() {
        #expect(CuotasChipLogic.accionAlGuardar(elegidas: nil, iniciales: seis, muestraChip: true, teniaCuotas: true)
                == .quitar)
    }

    @Test func editar_pasandoADebito_quitaLasCuotasGuardadas() {
        #expect(CuotasChipLogic.accionAlGuardar(elegidas: nil, iniciales: seis, muestraChip: false, teniaCuotas: true)
                == .quitar)
    }

    // MARK: - Primer pago

    @Test func gastoNuevo_entraEnElCorteDeLaCompra() {
        // Compra del 11 dic con corte el 10 y pago el 5: entra en el corte del 10 ene y se paga el 5 feb.
        let primero = CompraEnCuotasService.primerPago(fechaCompra: date(2026, 12, 11), tarjeta: tarjeta(),
                                                       mesesDeGracia: 0, yaGuardada: false, hoy: date(2026, 12, 11),
                                                       calendar: calendar)
        #expect(primero == date(2027, 2, 5))
        let conGracia = CompraEnCuotasService.primerPago(fechaCompra: date(2026, 12, 11), tarjeta: tarjeta(),
                                                         mesesDeGracia: 1, yaGuardada: false, hoy: date(2026, 12, 11),
                                                         calendar: calendar)
        #expect(conGracia == date(2027, 3, 5))
    }

    @Test func gastoYaGuardado_cuyoCorteCerro_empiezaEnElCorteSiguiente() {
        // Compra del 5 dic, pasada a cuotas el 11: su corte del 10 dic ya cerró, así que las cuotas van desde el del
        // 10 ene. Un gasto nuevo con la misma fecha empezaría el 5 ene.
        let nuevo = CompraEnCuotasService.primerPago(fechaCompra: date(2026, 12, 5), tarjeta: tarjeta(),
                                                     mesesDeGracia: 0, yaGuardada: false, hoy: date(2026, 12, 11),
                                                     calendar: calendar)
        let guardado = CompraEnCuotasService.primerPago(fechaCompra: date(2026, 12, 5), tarjeta: tarjeta(),
                                                        mesesDeGracia: 0, yaGuardada: true, hoy: date(2026, 12, 11),
                                                        calendar: calendar)
        #expect(nuevo == date(2027, 1, 5))
        #expect(guardado == date(2027, 2, 5))
    }

    // MARK: - Lo que queda escrito en el registro

    @Test func escribirLasElegidas_dejaElGastoCon6CuotasYSuPrimerPago() {
        let item = TransactionItem(date: date(2026, 12, 11), amount: -799, currencyCode: "PEN")
        item.account = tarjeta()
        CompraEnCuotasService.escribir(seis, en: item, yaGuardada: false, hoy: date(2026, 12, 11), calendar: calendar)
        #expect(item.installmentCount == 6)
        #expect(item.installmentAnnualRate == nil)
        #expect(item.installmentFirstDueDate == date(2027, 2, 5))

        let conTasa = CuotasElegidas(cuotas: 12, tea: 0.455, mesesDeGracia: 1)
        CompraEnCuotasService.escribir(conTasa, en: item, yaGuardada: false, hoy: date(2026, 12, 11),
                                       calendar: calendar)
        #expect(item.installmentCount == 12)
        #expect(item.installmentAnnualRate == 0.455)
        #expect(item.installmentFirstDueDate == date(2027, 3, 5))
    }

    @Test func lasCuotasDeUnRegistroGuardado_vuelvenAlChipComoSeEligieron() {
        let item = TransactionItem(date: date(2026, 12, 11), amount: -799, currencyCode: "PEN")
        item.account = tarjeta()
        let elegidas = CuotasElegidas(cuotas: 6, tea: 0.455, mesesDeGracia: 1)
        CompraEnCuotasService.escribir(elegidas, en: item, yaGuardada: false, hoy: date(2026, 12, 11),
                                       calendar: calendar)
        let leidas = CompraEnCuotasService.elegidas(de: item, hoy: date(2026, 12, 11), calendar: calendar)
        #expect(leidas == elegidas)
        // Sin cuotas, el chip enseña 1.
        let sinCuotas = TransactionItem(date: date(2026, 12, 11), amount: -799, currencyCode: "PEN")
        sinCuotas.account = tarjeta()
        #expect(CompraEnCuotasService.elegidas(de: sinCuotas, hoy: date(2026, 12, 11), calendar: calendar) == nil)
    }

    // MARK: - Texto del chip

    @Test func elChipDice1CuotaO6Cuotas() {
        #expect(CuotasChipText.valor(1) != CuotasChipText.valor(6))
        #expect(CuotasChipText.valor(6).contains("6"))
        #expect(!CuotasChipText.valor(6).contains("%"))
    }
}
