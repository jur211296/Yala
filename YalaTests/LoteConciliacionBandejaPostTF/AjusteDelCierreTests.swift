//
//  AjusteDelCierreTests.swift
//  YalaTests
//
//  El mes anterior se cerró con «Ajustar» por un gasto que el banco aún no había asentado. Este mes el banco lo asienta y la
//  persona dice «Sí, es el mismo»: esa parte del ajuste se deshace, una sola vez (card YAL-742). Datos inventados.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite(.serialized)
struct AjusteDelCierreTests {

    private static let calendario = ConciliacionIAMotorTests.calendario

    private static func dia(_ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: m, day: d, hour: h)) ?? .distantPast
    }

    @MainActor private struct Escena {
        let cuenta: Account
        let cena: TransactionItem
        let context: ModelContext

        func ajustes() throws -> [TransactionItem] {
            try context.fetch(FetchDescriptor<TransactionItem>())
                .filter { $0.balanceAdjustmentType == InitialBalanceService.typeAdjustment }
        }
        func saldo() throws -> Double {
            try context.fetch(FetchDescriptor<TransactionItem>()).map(\.amount).reduce(0, +)
        }
    }

    /// 1,000 al empezar y una cena de 50 el 30 de octubre que el banco asienta el 2 de noviembre. El 31 de octubre se cerró con
    /// un ajuste de `ajuste`.
    private func escena(ajuste: Double, hora: Int = 12, antesDeLaCena: Bool = false,
                        _ cuerpo: (Escena) async throws -> Void) async throws {
        let permiso = ConciliadorIAServicio.permisoActual
        ConciliadorIAServicio.permisoActual = { .no }
        defer {
            ConciliadorIAServicio.permisoActual = permiso
            DraftService.shared.setContext(nil)
        }
        let context = try makeTestContext()
        let cuenta = Account(name: "PRUEBA", currencyCode: "PEN", colorHex: "#5457E8", iconName: "banknote",
                             type: AccountType.checking.rawValue)
        context.insert(cuenta)
        func registro(_ nota: String, _ monto: Double, _ fecha: Date, creado: Date, tipo: String? = nil) -> TransactionItem {
            let tx = TransactionItem(date: fecha, amount: monto, currencyCode: "PEN", note: nota, account: cuenta,
                                     amountInPreferredCurrency: monto)
            tx.createdAt = creado
            tx.balanceAdjustmentType = tipo
            context.insert(tx)
            return tx
        }
        _ = registro("Sueldo", 1_000, Self.dia(10, 1), creado: Self.dia(10, 1))
        let cena = registro("Trattoria Luna", -50, Self.dia(10, 30), creado: Self.dia(10, 30))
        _ = registro("Ajuste", ajuste, Self.dia(10, 31, hora), creado: antesDeLaCena ? Self.dia(10, 29) : Self.dia(11, 1),
                     tipo: InitialBalanceService.typeAdjustment)
        try context.save()
        try await cuerpo(Escena(cuenta: cuenta, cena: cena, context: context))
    }

    /// Noviembre, con la cena asentada el día 2.
    private func conciliar(_ e: Escena) async throws -> ConciliadorModelo {
        let modelo = ConciliadorModelo(
            cuenta: e.cuenta, mes: ConciliadorLogica.mes(de: Self.dia(11, 5), calendar: Self.calendario), acceso: .libre,
            lectura: { _, numero in
                VisionResponse(imageType: "list", transactions: numero == 1
                    ? [VisionTransaction(amount: -50, date: "2026-11-02", merchant: "TRATTORIA LUNA", note: nil, currency: "PEN")]
                    : [], confidence: .init(overall: 1, imageType: 1))
            }, calendar: Self.calendario)
        _ = modelo.abrirImagenes(ConciliadorSemillaUITest.fotos())
        await modelo.leer(context: e.context)
        return modelo
    }

    private func contestar(_ respuesta: ConciliadorMotor.Respuesta, _ modelo: ConciliadorModelo, _ e: Escena) throws {
        let par = try #require(modelo.resultado?.posibles.first)
        modelo.responder(par.pregunta, respuesta)
        #expect(modelo.cuadraAhora)
        modelo.confirmar(.registrar, context: e.context, currencyConverter: CurrencyConverter())
    }

    // Mutante: no deshacer el ajuste → la cuenta se queda con 1,000 y el banco dice 950.
    @Test("El «Sí» deshace el ajuste, el saldo queda en el del banco y volver a conciliar no toca nada")
    func seDeshace() async throws {
        try await escena(ajuste: 50) { e in
            #expect(try e.saldo() == 1_000)
            let modelo = try await conciliar(e)
            #expect(modelo.resultado?.posibles.first?.deshaceAjuste == true)
            try contestar(.esElMismo, modelo, e)
            #expect(modelo.resumen?.saldoFinal == 950 && modelo.resumen?.saldoBanco == 950)
            #expect(try e.saldo() == 950)
            #expect(try e.ajustes().isEmpty, "Un ajuste en cero no se queda.")
            #expect(e.cena.amount == -50)

            let otraVez = try await conciliar(e)
            #expect(otraVez.resultado?.posibles.first?.deshaceAjuste == false)
            try contestar(.esElMismo, otraVez, e)
            #expect(try e.saldo() == 950)
        }
    }

    // Mutante: no apuntar lo deshecho en `metaRef` → la segunda vez el saldo baja a 900.
    @Test("Si el ajuste compensaba más cosas, se queda con el resto y no se le descuenta dos veces")
    func conMasCosas() async throws {
        try await escena(ajuste: 120) { e in
            for _ in 1...2 {
                try contestar(.esElMismo, try await conciliar(e), e)
                #expect(try e.ajustes().map(\.amount) == [70])
                #expect(try e.saldo() == 1_020)
            }
        }
    }

    // Mutante: dar por deshecho todo el cierre si un ajuste lleva la marca → la cuenta se queda con 50 de más.
    @Test("Si la persona vuelve a «Ajustar» el período anterior, el «Sí» también deshace ese ajuste")
    func otroAjusteDespues() async throws {
        try await escena(ajuste: 120) { e in
            try contestar(.esElMismo, try await conciliar(e), e)
            let otro = TransactionItem(date: Self.dia(10, 31), amount: 50, currencyCode: "PEN", note: "Ajuste", account: e.cuenta,
                                       amountInPreferredCurrency: 50)
            otro.balanceAdjustmentType = InitialBalanceService.typeAdjustment
            e.context.insert(otro)
            try e.context.save()
            #expect(try e.saldo() == 1_070)
            for _ in 1...2 {
                try contestar(.esElMismo, try await conciliar(e), e)
                #expect(try e.saldo() == 1_020)
            }
        }
    }

    @Test("Con «No», el ajuste se queda y el cobro se registra aparte")
    func conNo() async throws {
        try await escena(ajuste: 50) { e in
            let modelo = try await conciliar(e)
            let par = try #require(modelo.resultado?.posibles.first)
            modelo.responder(par.pregunta, .aparte)
            #expect(modelo.cuadraAhora)
            modelo.confirmar(.bandeja, context: e.context, currencyConverter: CurrencyConverter())
            #expect(try e.ajustes().map(\.amount) == [50])
        }
    }

    // Mutante: aceptar cualquier ajuste de ese día → se deshace uno que la persona hizo a mano.
    @Test("Un ajuste hecho a mano, o de antes de apuntar el gasto, no se toca", arguments: [(9, false), (12, true)])
    func ajustesQueNoSon(hora: Int, antesDeLaCena: Bool) async throws {
        try await escena(ajuste: 50, hora: hora, antesDeLaCena: antesDeLaCena) { e in
            let modelo = try await conciliar(e)
            #expect(modelo.resultado?.posibles.first?.deshaceAjuste == false)
            try contestar(.esElMismo, modelo, e)
            #expect(try e.ajustes().map(\.amount) == [50])
        }
    }

    @Test("Deshacer la respuesta deja los saldos como estaban")
    func deshacerLaRespuesta() async throws {
        try await escena(ajuste: 50) { e in
            let modelo = try await conciliar(e)
            let antes = modelo.resultados
            modelo.responder(try #require(modelo.resultado?.posibles.first?.pregunta), .esElMismo)
            #expect(modelo.resultados != antes)
            modelo.deshacerRespuesta(en: modelo.resultados.first?.linea.id)
            #expect(modelo.resultados == antes)
        }
    }
}
