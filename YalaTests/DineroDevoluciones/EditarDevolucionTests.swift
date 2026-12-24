//
//  EditarDevolucionTests.swift
//  YalaTests / DineroDevoluciones
//
//  Editar una devolución (un importe contrario a su categoría: +30 en Comida) la conserva como devolución. Hasta el
//  23-dic-2026 el formulario ponía el signo solo por el tipo, y abrirla y guardarla la convertía en un gasto.
//
//  El formulario se prepara como `NewTransactionView.prefillFromContext` (privada de la vista), igual que en
//  `MismatchedTransactionSaveTests`. Fichero propio y `.serialized`: `makeTestContext()` reusa el almacén por `#fileID`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Editar una devolución", .serialized)
struct EditarDevolucionTests {

    private struct Mundo {
        let context: ModelContext
        let cuenta: Account
        let comida: Subcategory
        let cenas: Subcategory
        let sueldo: Subcategory
    }

    private func mundo() throws -> Mundo {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context, name: "BCP", currencyCode: CurrencyDefaults.currentPreferred)
        let gasto = makeTestCategory(context: context, name: "Comida", isIncome: false)
        let ingreso = makeTestCategory(context: context, name: "Sueldo", isIncome: true)
        let comida = makeTestSubcategory(context: context, name: "Mercado", category: gasto)
        let cenas = makeTestSubcategory(context: context, name: "Cenas", category: gasto)
        let sueldo = makeTestSubcategory(context: context, name: "Planilla", category: ingreso)
        try context.save()
        return Mundo(context: context, cuenta: cuenta, comida: comida, cenas: cenas, sueldo: sueldo)
    }

    private func registro(_ m: Mundo, _ importe: Double, _ sub: Subcategory?) throws -> TransactionItem {
        let tx = makeTestTransaction(
            context: m.context, amount: importe, date: Date(), account: m.cuenta, category: (sub ?? m.comida).safeCategory,
            subcategory: sub ?? m.comida, currencyCode: m.cuenta.currencyCode)
        if sub == nil {
            tx.category = nil
            tx.subcategory = nil
        }
        try m.context.save()
        return tx
    }

    /// Lo que hace `prefillFromContext` con `transactionToEdit`.
    private func abrir(_ tx: TransactionItem) -> NewTransactionViewModel {
        let vm = NewTransactionViewModel()
        vm.editingTransaction = tx
        vm.amountString = AmountInputHelper.formatWithGrouping(abs(tx.amount))
        vm.selectedAccount = tx.account
        vm.sourceAccount = tx.account
        vm.currencyCode = tx.currencyCode
        vm.selectedSubcategory = tx.subcategory
        vm.transactionType = TransactionClassificationLogic.isIncome(tx) ? .income : .expense
        vm.transactionDate = tx.date
        vm.note = tx.note ?? ""
        return vm
    }

    @Test("Abrir una devolución y guardar la deja como estaba, también en la divisa principal")
    func guardarSinCambios() throws {
        let m = try mundo()
        let tx = try registro(m, 30, m.comida)
        let vm = abrir(tx)
        #expect(vm.transactionType == .expense)
        #expect(vm.save(context: m.context) != nil)
        #expect(tx.amount == 30)
        #expect(tx.amountInPreferredCurrency == 30)
    }

    @Test("Cambiar el importe, la nota o la subcategoría de gasto no la vuelve gasto; guardar otra vez, tampoco")
    func cambiarOtrasCosas() throws {
        let m = try mundo()
        let tx = try registro(m, 30, m.comida)
        let vm = abrir(tx)
        vm.amountString = "45"
        vm.note = "Me devolvieron la cena"
        vm.selectedSubcategory = m.cenas
        #expect(vm.save(context: m.context) != nil)
        #expect(tx.amount == 45)
        #expect(tx.subcategory?.persistentModelID == m.cenas.persistentModelID)
        // «Editar» desde la pantalla de éxito usa el mismo formulario.
        vm.amountString = "50"
        #expect(vm.save(context: m.context) != nil)
        #expect(tx.amount == 50)
    }

    @Test("Un importe negativo en una categoría de ingreso también conserva su signo")
    func ingresoNegativo() throws {
        let m = try mundo()
        let tx = try registro(m, -15, m.sueldo)
        let vm = abrir(tx)
        vm.amountString = "18"
        #expect(vm.save(context: m.context) != nil)
        #expect(tx.amount == -18)
    }

    @Test("Una devolución que pasa a ingreso es un ingreso normal, y si vuelve a gasto, un gasto normal")
    func cambiarDeTipo() throws {
        let m = try mundo()
        let tx = try registro(m, 30, m.comida)
        let aIngreso = abrir(tx)
        aIngreso.transactionType = .income
        aIngreso.selectedSubcategory = m.sueldo
        #expect(aIngreso.save(context: m.context) != nil)
        #expect(tx.amount == 30)
        let aGasto = abrir(tx)
        aGasto.transactionType = .expense
        aGasto.selectedSubcategory = m.comida
        #expect(aGasto.save(context: m.context) != nil)
        #expect(tx.amount == -30)
    }

    @Test("Un gasto, un ingreso, uno sin categoría y uno nuevo guardan como siempre")
    func loDemasIgual() throws {
        let m = try mundo()
        let gasto = try registro(m, -20, m.comida)
        #expect(abrir(gasto).save(context: m.context) != nil)
        #expect(gasto.amount == -20)

        let ingreso = try registro(m, 100, m.sueldo)
        #expect(abrir(ingreso).save(context: m.context) != nil)
        #expect(ingreso.amount == 100)

        // Sin categoría manda el signo: +40 es un ingreso, y pasarlo a gasto lo guarda en negativo.
        let suelto = try registro(m, 40, nil)
        let vm = abrir(suelto)
        #expect(vm.transactionType == .income)
        vm.transactionType = .expense
        vm.selectedSubcategory = m.comida
        #expect(vm.save(context: m.context) != nil)
        #expect(suelto.amount == -40)

        let nuevo = NewTransactionViewModel()
        nuevo.selectedAccount = m.cuenta
        nuevo.selectedSubcategory = m.comida
        nuevo.transactionType = .expense
        nuevo.amountString = "12"
        #expect(nuevo.save(context: m.context)?.first?.amount == -12)
    }

    @Test("Una pata de transferencia que pasa a gasto se guarda en negativo aunque su categoría fuera de gasto")
    func pataDeTransferencia() throws {
        let m = try mundo()
        let pata = try registro(m, 25, m.comida)
        pata.balanceAdjustmentType = TransactionItem.adjustmentTypeTransfer
        try m.context.save()
        #expect(abrir(pata).save(context: m.context) != nil)
        #expect(pata.amount == -25)
        #expect(pata.balanceAdjustmentType == nil)
    }
}
