//
//  CuotasEnLaBandejaTests.swift
//  YalaTests
//
//  La compra completa que la conciliación manda a la Bandeja conserva sus cuotas hasta confirmarla (card YAL-742): al guardarla,
//  de una en una o en lote, entra en cuotas con su primer pago y su interés. Datos inventados.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite(.serialized)
struct CuotasEnLaBandejaTests {

    private static let calendario = Calendar.current

    private static func dia(_ m: Int, _ d: Int) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: m, day: d)) ?? .distantPast
    }

    private static let cuotas = CuotasDelBorrador(cuotas: 12, tea: 0.349, primerPago: dia(10, 10))

    @MainActor private struct Escena {
        let visa: Account
        let sub: Subcategory
        let context: ModelContext

        func borrador() throws -> InboxDraft {
            try #require(try context.fetch(FetchDescriptor<InboxDraft>()).first { $0.note == "Electro Andina" })
        }
        func compra() throws -> TransactionItem {
            try #require(try context.fetch(FetchDescriptor<TransactionItem>()).first { $0.note == "Electro Andina" })
        }
        func intereses() throws -> [Int] {
            try context.fetch(FetchDescriptor<TransactionItem>()).compactMap { InteresCuotasLogic.leer($0.metaRef)?.cuota }.sorted()
        }
    }

    /// Concilia una tarjeta con una laptop en 12 cuotas que falta y la manda a la Bandeja.
    private func escena(_ cuerpo: (Escena) throws -> Void) async throws {
        let permiso = ConciliadorIAServicio.permisoActual
        ConciliadorIAServicio.permisoActual = { .no }
        defer {
            ConciliadorIAServicio.permisoActual = permiso
            DraftService.shared.setContext(nil)
        }
        let context = try makeTestContext()
        let visa = Account(name: "PRUEBA Visa", currencyCode: "PEN", colorHex: "#1A1F71", iconName: "creditcard",
                           type: AccountType.creditCard.rawValue)
        visa.creditCardStatementDay = 20
        visa.creditCardPaymentDay = 10
        context.insert(visa)
        let categoria = Category(name: "Hogar", colorHex: "#5457E8", isIncome: false)
        context.insert(categoria)
        let sub = Subcategory(name: "Tecnología", category: categoria)
        context.insert(sub)
        context.insert(TransactionItem(date: Self.dia(6, 1), amount: -300, currencyCode: "PEN", note: "Deuda", account: visa,
                                       amountInPreferredCurrency: -300))
        try context.save()
        let tercera = CuotasCalculo.plan(monto: 2_400, tea: 0.349, cuotas: 12)?.filas[2]
        let modelo = ConciliadorModelo(
            cuenta: visa, mes: ConciliadorTarjeta.periodo(que: Self.dia(11, 1), statementDay: 20, paymentDay: 10), acceso: .libre,
            lectura: { _, numero in
                VisionResponse(imageType: "list", transactions: [], confidence: .init(overall: 1, imageType: 1),
                               installments: numero == 1 ? [VisionInstallment(
                                purchaseDate: "2026-09-14", merchant: "Electro Andina", originalAmount: 2_400, current: 3, total: 12,
                                principal: tercera?.capital, interest: tercera?.interes, monthlyAmount: tercera?.cuota)] : [])
            })
        _ = modelo.abrirImagenes(ConciliadorSemillaUITest.fotos())
        await modelo.leer(context: context)
        for fila in modelo.resultado?.faltan ?? [] { modelo.borrador(fila)?.subcategory = sub }
        modelo.confirmar(.bandeja, context: context, currencyConverter: CurrencyConverter())
        DraftService.shared.setContext(context)
        try cuerpo(Escena(visa: visa, sub: sub, context: context))
    }

    private func comprobar(_ e: Escena) throws {
        let compra = try e.compra()
        #expect(compra.amount == -2_400 && compra.installmentCount == 12)
        #expect(abs((compra.installmentAnnualRate ?? 0) - 0.349) < 0.002)
        #expect(compra.installmentFirstDueDate.map { Self.calendario.isDate($0, inSameDayAs: Self.dia(10, 10)) } == true)
        #expect(try e.intereses().contains(3), "Los intereses de los cortes que ya pasaron, como al registrarla directo.")
    }

    // Mutantes: no escribirlas en el borrador, o no leerlas al aprobar → un gasto de una sola vez.
    @Test("Deslizar para guardar: entra en 12 cuotas con el primer pago del banco y sus intereses")
    func deUnaEnUna() async throws {
        try await escena { e in
            let borrador = try e.borrador()
            #expect(borrador.amount == -2_400 && CuotasDelBorrador.de(borrador)?.cuotas == 12)
            #expect(borrador.evidence?.hasPrefix("Electro Andina") == true, "Lo que escribió el banco se queda.")
            _ = try DraftService.shared.approveDraft(borrador, currencyConverter: CurrencyConverter())
            try comprobar(e)
        }
    }

    @Test("«Guardar los listos»: igual")
    func enLote() async throws {
        try await escena { e in
            _ = try DraftService.shared.bulkApprove([try e.borrador()], currencyConverter: CurrencyConverter())
            try comprobar(e)
        }
    }

    @Test("Si la cuenta del borrador ya no es una tarjeta de crédito, entra sin cuotas")
    func enOtraCuenta() async throws {
        try await escena { e in
            let ahorros = Account(name: "PRUEBA Ahorros", currencyCode: "PEN", colorHex: "#5457E8", iconName: "banknote",
                                  type: AccountType.checking.rawValue)
            e.context.insert(ahorros)
            let borrador = try e.borrador()
            borrador.account = ahorros
            _ = try DraftService.shared.approveDraft(borrador, currencyConverter: CurrencyConverter())
            #expect(try e.compra().installmentCount == nil)
        }
    }

    // MARK: - En el editor

    @Test("El chip abre con las 12 cuotas; sin tocarlas se guarda el primer pago exacto del banco")
    func elChip() async throws {
        try await escena { e in
            let borrador = try e.borrador()
            let guardadas = try #require(CuotasDelBorrador.de(borrador))
            let chip = guardadas.elegidas(fechaCompra: borrador.effectiveDate, tarjeta: e.visa)
            #expect(chip.cuotas == 12 && chip.mesesDeGracia == 0)
            // Aunque cambie la fecha de la compra: el primer pago sale del estado de cuenta.
            #expect(CuotasDelBorrador.alCerrar(chip, iniciales: chip, guardadas: guardadas, fechaCompra: Self.dia(7, 1),
                                               tarjeta: e.visa) == guardadas)
            var seis = chip
            seis.cuotas = 6
            let editadas = CuotasDelBorrador.alCerrar(seis, iniciales: chip, guardadas: guardadas,
                                                      fechaCompra: borrador.effectiveDate, tarjeta: e.visa)
            #expect(editadas?.cuotas == 6 && editadas?.primerPago == guardadas.primerPago)
            #expect(CuotasDelBorrador.alCerrar(nil, iniciales: chip, guardadas: guardadas, fechaCompra: borrador.effectiveDate,
                                               tarjeta: e.visa) == nil)
        }
    }

    @Test("Pasar por una cuenta que no es de crédito y volver no pierde las cuotas de la conciliación; las del chip, sí")
    func cambiarDeCuenta() {
        let chip = CuotasElegidas(cuotas: 12, tea: 0.349, mesesDeGracia: 0)
        let fuera = CuotasDelBorrador.alCambiarCuenta(elegidas: chip, enPausa: nil, guardadas: Self.cuotas, nuevaEsTarjeta: false)
        #expect(fuera.elegidas == nil && fuera.enPausa == chip && fuera.avisa)
        // Otra cuenta que tampoco lo es: siguen esperando, sin avisar otra vez.
        let otra = CuotasDelBorrador.alCambiarCuenta(elegidas: nil, enPausa: chip, guardadas: Self.cuotas, nuevaEsTarjeta: false)
        #expect(otra.enPausa == chip && !otra.avisa)
        let vuelta = CuotasDelBorrador.alCambiarCuenta(elegidas: nil, enPausa: chip, guardadas: Self.cuotas, nuevaEsTarjeta: true)
        #expect(vuelta.elegidas == chip && vuelta.enPausa == nil && !vuelta.avisa)
        let sinConciliar = CuotasDelBorrador.alCambiarCuenta(elegidas: chip, enPausa: nil, guardadas: nil, nuevaEsTarjeta: false)
        #expect(sinConciliar.elegidas == nil && sinConciliar.enPausa == nil && sinConciliar.avisa)
    }

    // MARK: - En el texto

    @Test("Ida y vuelta en `evidence`, sin perder lo que escribió el banco")
    func idaYVuelta() {
        for banco in ["ELECTRO ANDINA", "LINEA 1\nLINEA 2", nil] as [String?] {
            let escrito = CuotasDelBorrador.escribir(Self.cuotas, en: banco)
            #expect(CuotasDelBorrador.leer(escrito) == Self.cuotas)
            #expect(CuotasDelBorrador.escribir(Self.cuotas, en: escrito) == escrito, "Escribir dos veces no las repite.")
            #expect(CuotasDelBorrador.escribir(nil, en: escrito) == banco)
        }
    }

    @Test("Un texto cualquiera del banco no son cuotas",
          arguments: ["CUOTA 03/12", "cuotas:1:0:2026-10-10", "cuotas:12:x:2026-10-10", "cuotas:12:0.3", "", "cuotas:12:0.3:ayer"])
    func noSonCuotas(texto: String) {
        #expect(CuotasDelBorrador.leer(texto) == nil)
    }

    @Test("Solo las lee en un borrador de «Estado de cuenta»")
    func soloDeLaConciliacion() {
        let visa = Account(name: "PRUEBA Visa", currencyCode: "PEN", colorHex: "#1A1F71", iconName: "creditcard",
                           type: AccountType.creditCard.rawValue)
        let texto = CuotasDelBorrador.escribir(Self.cuotas, en: "BANCO")
        #expect(CuotasDelBorrador.de(InboxDraft(amount: -10, account: visa, sourceType: .bankStatement, evidence: texto)) == Self.cuotas)
        #expect(CuotasDelBorrador.de(InboxDraft(amount: 10, account: visa, sourceType: .bankStatement, evidence: texto)) == nil)
        #expect(CuotasDelBorrador.de(InboxDraft(amount: -10, account: visa, sourceType: .emailAlert, evidence: texto)) == nil)
    }
}
