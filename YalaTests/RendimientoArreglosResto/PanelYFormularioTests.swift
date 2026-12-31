//
//  PanelYFormularioTests.swift
//  YalaTests / RendimientoArreglosResto (YAL-913, lotes 3 y 5)
//
//  La tarjeta pequeña del Panel guarda su medida y la rehace cuando su contenido cambia; el formulario de registro lee las
//  descripciones anteriores con la hoja ya abierta.
//

import SwiftData
import SwiftUI
import Testing
import UIKit

@testable import Yala

@Suite("Arreglos del resto · Panel y formulario", .serialized)
@MainActor
struct PanelYFormularioTests {

    @Observable
    final class Contenido {
        var alto: CGFloat
        init(alto: CGFloat) { self.alto = alto }
    }

    private struct Tarjeta: View {
        let contenido: Contenido
        var body: some View { Color.red.frame(height: contenido.alto) }
    }

    private struct Marco: View {
        let contenido: Contenido
        let crece: Bool
        let medido: (CGFloat) -> Void
        var body: some View {
            SmallCardMinHeightLayout(minHeight: 100, growsWithContent: crece) { Tarjeta(contenido: contenido) }
                .frame(width: 160)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { medido($0) }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func altos(crece: Bool, _ pasos: [CGFloat]) async throws -> [CGFloat] {
        let contenido = Contenido(alto: pasos[0])
        var ultimo: CGFloat = 0
        let host = UIHostingController(rootView: Marco(contenido: contenido, crece: crece) { ultimo = $0 })
        let escena = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let ventana = UIWindow(windowScene: escena)
        ventana.rootViewController = host
        ventana.isHidden = false
        defer { ventana.isHidden = true }
        var resultado: [CGFloat] = []
        for alto in pasos {
            contenido.alto = alto
            for _ in 0..<10 {
                host.view.setNeedsLayout()
                host.view.layoutIfNeeded()
                try await Task.sleep(for: .milliseconds(20))
            }
            resultado.append(ultimo)
        }
        return resultado
    }

    @Test("Con texto grande, la tarjeta crece y encoge con su contenido aunque guarde la medida")
    func crece_conSuContenido() async throws {
        #expect(try await altos(crece: true, [40, 180, 260, 120, 40]) == [100, 180, 260, 120, 100])
    }

    @Test("Con el texto normal se queda en su mínimo")
    func normal_seQueda() async throws {
        #expect(try await altos(crece: false, [40, 180, 40]) == [100, 100, 100])
    }

    @Test("Las sugerencias de descripción llegan con la hoja ya abierta, y elegir una no las espera")
    func descripciones_trasAbrir() async throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        for _ in 0..<2 {
            context.insert(TransactionItem(date: .now, amount: -120, currencyCode: "PEN", note: "SmartFit J1", account: cuenta))
        }
        try context.save()

        let pronto = NewTransactionViewModel()
        pronto.setContext(context)
        #expect(!pronto.accounts.isEmpty, "las cuentas sí van con la apertura")
        #expect(pronto.descriptionSuggestionIndex.isEmpty)
        pronto.applyDescriptionSuggestion("SmartFit J1", autofills: true)
        #expect(pronto.selectedAccount?.persistentModelID == cuenta.persistentModelID)

        let sola = NewTransactionViewModel()
        sola.setContext(context)
        sola.note = "Smart"
        #expect(sola.descriptionSuggestions.isEmpty)
        for _ in 0..<150 where sola.descriptionSuggestions.isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        #expect(sola.descriptionSuggestions == ["SmartFit J1"])
    }
}
