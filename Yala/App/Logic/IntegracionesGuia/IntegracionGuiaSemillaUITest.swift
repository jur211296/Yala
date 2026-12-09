//
//  IntegracionGuiaSemillaUITest.swift
//  Yala
//
//  SOLO DEBUG. El primer gasto que espera el último paso de una guía, para XCUITest y capturas, sin tocar `UITestHooks`
//  (es de todos). Con `-uitest-integracion-guia-llega` el paso que escucha deja, un momento después de aparecer, un
//  borrador de prueba de esa fuente en la Bandeja: como si el aviso, el pago o el correo hubieran llegado de verdad.
//

import Foundation
import SwiftData

enum IntegracionGuiaSemillaUITest {
    static let argumento = "-uitest-integracion-guia-llega"

    static var isActive: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains(argumento)
        #else
        return false
        #endif
    }

    /// El borrador sembrado: el de la maqueta de cada guía («Rosa M.» por Yape, «Starbucks Larcomar» por Apple Pay…).
    static func borrador(_ guia: IntegracionGuiaID, app: BankNoticeBank) -> InboxDraft {
        let (nota, monto, evidencia): (String, Double, String?) = switch guia {
        case .avisos: ("Rosa M.", -22, app.brandName)
        case .applePay: ("Starbucks Larcomar", -18.5, "Visa Interbank")
        case .correos: ("Rappi", -38.9, "Rappi")
        case .ia: ("Almuerzo", -25, "Claude")
        case .siri: ("Taxi", -12, nil)
        }
        return InboxDraft(note: nota, amount: monto, date: .now, sourceType: guia.fuente, evidence: evidencia)
    }

    static func sembrarLlegada(_ guia: IntegracionGuiaID, app: BankNoticeBank, context: ModelContext) async {
        #if DEBUG
        guard isActive else { return }
        do {
            try await Task.sleep(for: .seconds(1.5))
        } catch {
            return
        }
        context.insert(borrador(guia, app: app))
        do {
            try context.save()
        } catch {
            print("IntegracionGuiaSemillaUITest: Error: \(error)")
        }
        #endif
    }
}
