//
//  DosTelefonosSaldoInicialMedicionTests.swift
//  YalaTests
//
//  MEDICIÓN, no una regla: qué queda si dos teléfonos sin conexión pasan a cuotas partes distintas del mismo saldo
//  inicial. Cada uno guarda el saldo inicial con un importe absoluto y crea su parte; al sincronizar viven las dos partes
//  y el último saldo. Arreglarlo pide cambiar lo que se guarda: la propuesta está en
//  `tickets/done/dinero-2-grupos-ventas-tarjetas-panel.md`.
//

import Foundation
import Testing

@testable import Yala

@Suite("Dinero 2/2 · medición: dos teléfonos y el saldo inicial en cuotas")
struct DosTelefonosSaldoInicialMedicionTests {

    @Test("Hoy la deuda crece en la parte del teléfono que pierde")
    func laDeudaCreceEnLaParteQuePierde() {
        let debia = -4_000.0
        let uno = SaldoInicialEnCuotasLogic.reparto(saldoInicial: debia, monto: 1_000)
        let otro = SaldoInicialEnCuotasLogic.reparto(saldoInicial: debia, monto: 500)
        #expect(uno.saldoInicial + uno.parte == debia && otro.saldoInicial + otro.parte == debia)
        #expect(otro.saldoInicial + uno.parte + otro.parte == -5_000, "gana el saldo del segundo")
        #expect(uno.saldoInicial + uno.parte + otro.parte == -4_500, "gana el saldo del primero")
    }
}
