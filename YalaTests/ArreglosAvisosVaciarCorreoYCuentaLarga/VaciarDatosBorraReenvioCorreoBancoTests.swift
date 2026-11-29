//
//  VaciarDatosBorraReenvioCorreoBancoTests.swift
//  YalaTests
//
//  Arreglos chicos (29-nov-2026), punto 2. Las claves del reenvío del correo del banco (`bankEmail.*`) no estaban en el
//  barrido de «Vaciar datos»: quien vaciaba la app conservaba la dirección dada por preparada y los borradores ya creados.
//  Ahora se van en los dos borrados de filas (el que conserva los ajustes y el que los resetea), y con ellos el avance de
//  las guías del reenvío. Cada test usa un `UserDefaults` aislado.
//

import Foundation
import Testing
@testable import Yala

@Suite("Arreglos chicos · «Vaciar datos» borra el reenvío del correo del banco")
@MainActor
struct VaciarDatosBorraReenvioCorreoBancoTests {

    /// Un dominio propio por test, apuntado al conserje (`testDefaults`): nunca `UserDefaults(suiteName:)` pelado.
    private static func aislado() throws -> UserDefaults {
        try #require(testDefaults(suiteName: "VaciarDatosReenvio.\(UUID().uuidString)"))
    }

    /// Siembra el estado de alguien que preparó el reenvío y recibió dos correos, más una clave futura con el prefijo.
    private static func sembrarReenvio(en defaults: UserDefaults) {
        BankEmailSetupStore.markSetUp(defaults: defaults)
        BankEmailCreatedIDsStore.add(["d1", "d2"], defaults: defaults)
        defaults.set("algo", forKey: "bankEmail.claveFutura")
        StepGuideProgressStore.save(StepGuideProgress(total: 4, completed: 2), guideID: StepGuideProgressStore.bankEmailGmail, defaults: defaults)
        StepGuideProgressStore.save(StepGuideProgress(total: 4, completed: 3), guideID: StepGuideProgressStore.bankEmailOutlook, defaults: defaults)
        StepGuideProgressStore.save(StepGuideProgress(total: 4, completed: 1), guideID: StepGuideProgressStore.bankEmailICloud, defaults: defaults)
    }

    private static func clavesBankEmail(_ defaults: UserDefaults) -> [String] {
        defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("bankEmail.") }.sorted()
    }

    @Test func elBorradoQueConservaLosAjustes_noDejaNingunaClaveBankEmail() throws {
        let defaults = try Self.aislado()
        Self.sembrarReenvio(en: defaults)
        // Control: el sembrado sí dejó las claves.
        #expect(Self.clavesBankEmail(defaults).count == 3)
        #expect(BankEmailSetupStore.isSetUp(defaults: defaults))

        DataWipeService.removeRowDerivedKeys(from: defaults)

        #expect(Self.clavesBankEmail(defaults).isEmpty)
        #expect(!BankEmailSetupStore.isSetUp(defaults: defaults))
        #expect(!BankEmailCreatedIDsStore.contains("d1", defaults: defaults))
        for key in BankEmailLocalState.guideProgressKeys {
            #expect(defaults.object(forKey: key) == nil, "\(key) sobrevivió")
        }
    }

    @Test func elBorradoQueReseteaLosAjustes_tampoco() throws {
        let defaults = try Self.aislado()
        Self.sembrarReenvio(en: defaults)

        DataWipeService.removeUserPreferenceKeys(from: defaults)

        #expect(Self.clavesBankEmail(defaults).isEmpty)
        for key in BankEmailLocalState.guideProgressKeys {
            #expect(defaults.object(forKey: key) == nil, "\(key) sobrevivió")
        }
    }

    @Test func noSeLlevaLasGuiasQueNoSonDelReenvio() throws {
        let defaults = try Self.aislado()
        StepGuideProgressStore.save(StepGuideProgress(total: 3, completed: 2), guideID: StepGuideProgressStore.applePay, defaults: defaults)

        BankEmailLocalState.removeAll(from: defaults)

        #expect(defaults.integer(forKey: StepGuideProgressStore.key(StepGuideProgressStore.applePay)) == 2)
    }

    /// Las claves que hoy usa el código con el prefijo caen en el barrido: si alguien renombra una sin el prefijo, falla.
    @Test func lasClavesDelCodigoLlevanElPrefijo() {
        #expect(BankEmailSetupStore.key.hasPrefix(BankEmailLocalState.keyPrefix))
        #expect(BankEmailCreatedIDsStore.key.hasPrefix(BankEmailLocalState.keyPrefix))
    }
}
