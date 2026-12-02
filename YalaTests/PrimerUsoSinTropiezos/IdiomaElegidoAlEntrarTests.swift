//
//  IdiomaElegidoAlEntrarTests.swift
//  YalaTests
//
//  Lote L07 · primer uso sin tropiezos (2-dic-2026), ticket `groups-only-sign-up-drops-a-language-chosen-just-before-it`.
//  Con el idioma del iPhone sin traducción, la app pregunta el idioma antes del Welcome; quien entraba después por un
//  grupo lo perdía en el reinicio de preferencias del alta solo-grupos y la app volvía a preguntarlo. Ahora el selector
//  deja una marca local y el reinicio conserva ESE idioma; el de un dueño anterior se sigue retirando.
//

import Foundation
import Testing
@testable import Yala

@Suite("El alta por un grupo conserva el idioma recién elegido")
@MainActor
struct IdiomaElegidoAlEntrarTests {

    private let key = PrefSyncKey.appLanguageOverride.rawValue
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func stores(_ prefix: String) -> GroupsOnlySignUpPreferenceReset.Stores {
        .init(standard: makeIsolatedDefaults(prefix: "\(prefix).std"),
              language: makeIsolatedDefaults(prefix: "\(prefix).lang"),
              appGroup: makeIsolatedDefaults(prefix: "\(prefix).group"))
    }

    @Test func elegidoEnElSelector_seQueda() {
        let s = stores("idioma.elegido")
        s.language.set("de", forKey: key)
        LanguageChosenAtEntryMark.record("de", defaults: s.standard, now: now.addingTimeInterval(-60))

        let removed = GroupsOnlySignUpPreferenceReset.removeLocal(from: s, now: now)

        #expect(s.language.string(forKey: key) == "de")
        // No lo cuenta como retirado: así no se avisa `languageDidChange` y la app no cambia de idioma a mitad del alta.
        #expect(!removed.contains(.appLanguageOverride))
    }

    @Test func sinMarca_seRetiraComoSiempre() {
        let s = stores("idioma.sinmarca")
        s.language.set("de", forKey: key)

        let removed = GroupsOnlySignUpPreferenceReset.removeLocal(from: s, now: now)

        #expect(s.language.object(forKey: key) == nil)
        #expect(removed.contains(.appLanguageOverride))
    }

    /// El arranque neutro aplicó el idioma del dueño del Apple ID, distinto al marcado: es del dueño y se retira.
    @Test func otroIdiomaQueElMarcado_esDelDuenoYSeRetira() {
        let s = stores("idioma.otro")
        s.language.set("fr", forKey: key)
        LanguageChosenAtEntryMark.record("de", defaults: s.standard, now: now.addingTimeInterval(-60))

        GroupsOnlySignUpPreferenceReset.removeLocal(from: s, now: now)

        #expect(s.language.object(forKey: key) == nil)
    }

    @Test func marcaCaducada_seRetira() {
        let s = stores("idioma.caducada")
        s.language.set("de", forKey: key)
        LanguageChosenAtEntryMark.record(
            "de", defaults: s.standard, now: now.addingTimeInterval(-LanguageChosenAtEntryMark.lifetime - 1))

        GroupsOnlySignUpPreferenceReset.removeLocal(from: s, now: now)

        #expect(s.language.object(forKey: key) == nil)
    }

    /// Con el idioma conservado, el resto del reinicio sigue igual: las demás preferencias del dueño se van.
    @Test func conElIdiomaConservado_elRestoSeRetira() {
        let s = stores("idioma.resto")
        s.language.set("de", forKey: key)
        s.standard.set("EUR", forKey: PrefSyncKey.defaultCurrencyCode.rawValue)
        LanguageChosenAtEntryMark.record("de", defaults: s.standard, now: now)

        GroupsOnlySignUpPreferenceReset.removeLocal(from: s, now: now)

        #expect(s.standard.object(forKey: PrefSyncKey.defaultCurrencyCode.rawValue) == nil)
        #expect(s.language.string(forKey: key) == "de")
    }

    @Test func laMarca_noEsUnaPreferenciaSincronizada() {
        let sincronizadas = Set(PrefSyncKey.allCases.map(\.rawValue))
        #expect(!sincronizadas.contains(LanguageChosenAtEntryMark.codeKey))
        #expect(!sincronizadas.contains(LanguageChosenAtEntryMark.dateKey))
    }

    // MARK: - En la frontera de persona (review del lote L07)

    /// Un cierre de sesión (o «Empezar de cero», «Vaciar datos») pasa por `removeUserPreferenceKeys`: la persona siguiente
    /// no hereda la marca, y con ella tampoco el idioma de la anterior.
    @Test func elBarridoDeFrontera_retiraLasMarcas() {
        let d = makeIsolatedDefaults(prefix: "idioma.frontera")
        LanguageChosenAtEntryMark.record("de", defaults: d, now: now)
        GroupsOrganizerRelaunchIntent.record(defaults: d, now: now)

        DataWipeService.removeUserPreferenceKeys(from: d)

        #expect(d.object(forKey: LanguageChosenAtEntryMark.codeKey) == nil)
        #expect(d.object(forKey: LanguageChosenAtEntryMark.dateKey) == nil)
        #expect(d.object(forKey: GroupsOrganizerRelaunchIntent.dateKey) == nil)
    }

    /// La vuelta al neutro de la puerta de Grupos es de la misma persona: las marcas se quedan para el arranque siguiente.
    @Test func laVueltaAlNeutroDeLaPuertaDeGrupos_lasConserva() {
        for destination in [WelcomeMirrorRelaunchLogic.Destination.groupsOrganizer, .groupsInvite,
                            .cloudSignInGoogleKeepingICloudAside, .cloudSignInAppleKeepingICloudAside] {
            let d = makeIsolatedDefaults(prefix: "idioma.puerta.\(destination.rawValue)")
            LanguageChosenAtEntryMark.record("de", defaults: d, now: now)
            WelcomePendingDestinationStore.set(destination, defaults: d)

            DataWipeService.removeUserPreferenceKeys(from: d)

            #expect(d.string(forKey: LanguageChosenAtEntryMark.codeKey) == "de", "\(destination)")
        }
    }

    // MARK: - Cableado

    @Test func elSelector_dejaLaMarcaAlElegir() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let code = try String(
            contentsOf: root.appendingPathComponent("Yala/App/Views/Onboarding/LanguageSelectionView.swift"),
            encoding: .utf8)
        let set = try #require(code.range(of: "LanguageManager.overrideLanguage = selectedLanguage"))
        let mark = try #require(code.range(of: "LanguageChosenAtEntryMark.record(selectedLanguage)"))
        #expect(set.lowerBound < mark.lowerBound)
    }
}
