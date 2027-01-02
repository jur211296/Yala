//
//  Paridad3PerfilAjustesTests.swift
//  YalaTests
//
//  Lo que Yala web lee del iPhone en Ajustes (YAL-883): el tema (AJU-27), los interruptores de la mascota (AJU-38) y los textos
//  de ayuda (AJU-18). Y el título de «Editar perfil» (AJU-37). La otra mitad está en `webapp/test/paridad3-perfil-ajustes/`.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("El tema para la web")
struct TemaEnLaCuentaTests {

    private func upload(_ defaults: UserDefaults, canPublish: Bool = true) -> [String] {
        var published: [String] = []
        TemaEnLaCuenta.uploadOnce(defaults: defaults, canPublish: canPublish) { published.append($0) }
        return published
    }

    @Test("Cada tema viaja con el nombre que entiende la web, y ninguno se repite")
    func names() throws {
        let todos = AppTheme.allCases.filter { $0 != .translucent }.map { TemaEnLaCuenta.texto($0, variante: .indigo) }
            + TranslucentVariant.allCases.map { TemaEnLaCuenta.texto(.translucent, variante: $0) }
        #expect(Set(todos).count == 11)
        let raiz = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let web = try String(contentsOf: raiz.appending(path: "webapp/src/worker/lecturas/preferencias.ts"), encoding: .utf8)
        for nombre in todos {
            #expect(web.contains("\"\(nombre)\":") || web.contains("  \(nombre):"), "La web no conoce el tema «\(nombre)»")
        }
    }

    @Test("Con Rosa elegido, sube «rosa» una sola vez")
    func once() {
        let defaults = makeIsolatedDefaults(prefix: "tema")
        defaults.set(AppTheme.rosa.rawValue, forKey: "userTheme")
        #expect(upload(defaults, canPublish: false).isEmpty)
        #expect(upload(defaults) == ["rosa"])
        #expect(upload(defaults).isEmpty)
    }

    @Test("Traslúcido lleva su variante; quien nunca eligió tema no sube nada")
    func variantAndUntouched() {
        let defaults = makeIsolatedDefaults(prefix: "tema")
        defaults.set(AppTheme.translucent.rawValue, forKey: "userTheme")
        defaults.set(TranslucentVariant.teal.rawValue, forKey: "translucentVariant")
        #expect(upload(defaults) == ["translucent.teal"])
        #expect(upload(makeIsolatedDefaults(prefix: "tema")).isEmpty)
    }

    @Test("Con otro iPhone ya en la cuenta, el tema viejo de este no pisa el que se eligió allí")
    func anotherPhoneChoseLater() {
        let defaults = makeIsolatedDefaults(prefix: "tema")
        defaults.set(AppTheme.rosa.rawValue, forKey: "userTheme")
        TemaEnLaCuenta.noteArrived(defaults: defaults)
        #expect(upload(defaults).isEmpty)
    }

    @Test("El tema que llega de otro aparato no cambia el de este teléfono: su clave no es la de ThemeManager")
    func doesNotChangeThisPhone() {
        #expect(PrefSyncKey.temaDeLaApp.rawValue != "userTheme")
        #expect(!PrefSyncKey.allCases.map(\.rawValue).contains("userTheme"))
        #expect(PreferenceMergeLogic.decide(key: .temaDeLaApp, remote: .string("teal"), local: nil).signal == nil)
    }
}

@MainActor
@Suite("La mascota y los textos de ayuda en la cuenta")
struct MascotaEnLaCuentaTests {

    static let claves: [PrefSyncKey] = [.showWidgetHints, .mascotaVisible, .mascotaEnVacios, .mascotaEnPresupuestos, .mascotaEnGrupos]

    @Test("Viajan con las claves que ya usaba el teléfono", arguments: claves)
    func keysAndMerge(key: PrefSyncKey) {
        #expect(key.family == .boolPresence)
        #expect(InsightsVisibilityUpload.keys.contains(key))
        #expect(PreferenceMergeLogic.decide(key: key, remote: .bool(false), local: nil) == PrefMergeDecision(write: .set(.bool(false)), signal: nil))
        #expect([AppPreferences.Keys.showWidgetHints, AppPreferences.Keys.mascotaVisible, AppPreferences.Keys.mascotaEnVacios,
                 AppPreferences.Keys.mascotaEnPresupuestos, AppPreferences.Keys.mascotaEnGrupos].contains(key.rawValue))
    }

    @Test("Apagada en el teléfono antes de que viajara, sube una vez; lo que nadie tocó no")
    func uploadsWhatWasChanged() {
        let defaults = makeIsolatedDefaults(prefix: "mascota")
        defaults.set(false, forKey: AppPreferences.Keys.mascotaEnGrupos)
        var published: [String: Bool] = [:]
        InsightsVisibilityUpload.uploadOnce(defaults: defaults, canPublish: true) { published[$0.rawValue] = $1 }
        #expect(published == ["mascotaEnGrupos": false])
    }

    @Test("Apagada en la web, la mascota deja de salir en Grupos y sigue en lo demás")
    func remoteValueHidesIt() {
        let defaults = makeIsolatedDefaults(prefix: "mascota")
        defaults.set(false, forKey: AppPreferences.Keys.mascotaEnGrupos)
        let prefs = AppPreferences(defaults: defaults)
        #expect(!prefs.muestraMascota(en: .grupos))
        #expect(prefs.muestraMascota(en: .vaciosErroresCarga))
    }
}

@Suite("Editar perfil")
struct EditarPerfilTituloTests {
    @Test("La pantalla se llama como el botón que la abre")
    func title() throws {
        let raiz = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let vista = try String(contentsOf: raiz.appending(path: "Yala/App/Views/Profile/PersonalDetailsView.swift"), encoding: .utf8)
        #expect(vista.contains(".navigationTitle(L10n.Profile.edit)"))
    }
}
