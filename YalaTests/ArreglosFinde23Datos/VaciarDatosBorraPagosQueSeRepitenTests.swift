//
//  VaciarDatosBorraPagosQueSeRepitenTests.swift
//  YalaTests
//
//  Lote «Arreglos 2.3 (1 de 3)». «Vaciar datos» y «Eliminar cuenta» no borraban lo contestado en «Pagos que se
//  repiten» (`recurringProposals.*`): la persona siguiente veía ocultos los comercios que la anterior descartó, con su
//  nombre guardado. Las claves salen de `RecurringProposalPreferences.Keys` y las recorre `DataWipeService`.
//

import Foundation
import Testing
@testable import Yala

@MainActor
@Suite("Arreglos 2.3 · Vaciar datos borra «Pagos que se repiten»")
struct VaciarDatosBorraPagosQueSeRepitenTests {

    private static func proposal(key: String, name: String) -> RecurringPaymentDetector.Proposal {
        let day = Date(timeIntervalSince1970: 1_790_000_000)
        return RecurringPaymentDetector.Proposal(
            key: key, displayName: name, brandID: nil, currencyCode: "PEN",
            cadence: .monthly(day: 14, isApproximate: false), chargeCount: 4, firstChargeDate: day,
            lastChargeDate: day, amount: 40, isVariableAmount: false, nextDueDate: day, lastChargeRef: 3,
            chargeRefs: [0, 1, 2, 3])
    }

    /// Siembra con la API real: descartado, pospuesto e interruptor apagado.
    private static func seed(_ defaults: UserDefaults) {
        let prefs = RecurringProposalPreferences(defaults: defaults)
        prefs.dismiss(proposal(key: "name:gimnasio|PEN", name: "Gimnasio Ana"))
        prefs.snooze(proposal(key: "name:luz del sur|PEN", name: "Luz del Sur"))
        prefs.setEnabled(false)
    }

    private static func remainingKeys(_ defaults: UserDefaults) -> [String] {
        defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("recurringProposals.") }.sorted()
    }

    @Test func laSiembraEscribeLasTresClaves() {
        let defaults = makeIsolatedDefaults()
        Self.seed(defaults)
        #expect(Self.remainingKeys(defaults) == RecurringProposalPreferences.Keys.all.sorted())
    }

    @Test func vaciarTodo_noDejaNingunaClave() {
        let defaults = makeIsolatedDefaults()
        Self.seed(defaults)
        DataWipeService.removeUserPreferenceKeys(from: defaults)
        #expect(Self.remainingKeys(defaults).isEmpty)
        let fresh = RecurringProposalPreferences(defaults: defaults)
        #expect(fresh.dismissed.isEmpty)
        #expect(fresh.snoozed.isEmpty)
        #expect(fresh.isEnabled)
    }

    /// El borrado que conserva lo de la persona («Vaciar datos» con vida personal) se lleva los comercios —describen
    /// movimientos que ya no existen— y deja el interruptor, que es una preferencia suya.
    @Test func vaciarConservandoAjustes_borraLosComercios_yDejaElInterruptor() {
        let defaults = makeIsolatedDefaults()
        Self.seed(defaults)
        DataWipeService.removeRowDerivedKeys(from: defaults)
        #expect(Self.remainingKeys(defaults) == [RecurringProposalPreferences.Keys.isEnabled])
        let fresh = RecurringProposalPreferences(defaults: defaults)
        #expect(fresh.dismissed.isEmpty)
        #expect(fresh.snoozed.isEmpty)
        #expect(fresh.isEnabled == false)
    }

    @Test func lasListasCubrenCadaClaveUnaSolaVez() {
        let keys = RecurringProposalPreferences.Keys.self
        #expect(Set(keys.all).count == keys.all.count)
        #expect(Set(keys.all) == [keys.isEnabled, keys.dismissed, keys.snoozed])
    }

    @Test func recargar_traeLoQueQuedoEnDisco() {
        let defaults = makeIsolatedDefaults()
        let prefs = RecurringProposalPreferences(defaults: defaults)
        prefs.dismiss(Self.proposal(key: "name:gimnasio|PEN", name: "Gimnasio Ana"))
        DataWipeService.removeUserPreferenceKeys(from: defaults)
        #expect(prefs.dismissed.count == 1)  // la copia en memoria sigue con el de antes
        prefs.reloadFromDisk()
        #expect(prefs.dismissed.isEmpty)
    }

    /// El borrado completo recarga el singleton después de barrer: si no, la app abierta seguía ocultando los comercios.
    @Test func elBorradoRecargaLaCopiaEnMemoria() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/Utils/DataWipeService.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        let step2 = try #require(source.range(of: "PASO 2: Resetear todas las preferencias"))
        let step3 = try #require(source.range(of: "PASO 3: Limpiar cache de widgets"))
        let reload = try #require(source.range(of: "RecurringProposalPreferences.shared.reloadFromDisk()"))
        #expect(reload.lowerBound > step2.upperBound)
        #expect(reload.lowerBound < step3.lowerBound)
    }
}
