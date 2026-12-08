//
//  IntegracionesSemillaUITest.swift
//  Yala
//
//  SOLO DEBUG. Los estados de Ajustes › Integraciones para XCUITest y capturas, sin tocar `UITestHooks` (es de todos).
//  Con `-uitest-integraciones` la página lee Avisos, Apple Pay y las preferencias del correo de un almacén APARTE
//  (`integraciones24.uitest`), que se vacía en el primer uso de cada arranque. Así una pausa que la prueba deja puesta
//  no le quita Avisos ni Apple Pay a las demás pruebas: el App Group del simulador sobrevive a `-uitest-reset`.
//
//  Argumentos (todos con `-uitest-integraciones`):
//  - `-uitest-integraciones-avisos yape,bcp`: esas apps ya preparadas; la primera con un aviso leído hoy.
//  - `-uitest-integraciones-avisos-callada bcp`: esa app lleva 30 días sin avisos, tras avisar cada día.
//  - `-uitest-integraciones-applepay`: Apple Pay ya llegó una vez (hace una hora).
//  - `-uitest-integraciones-correo`: el correo ya está preparado (con `-uitest-bank-email` para la cuenta y la dirección).
//  Las IA usan `-uitest-conecta-tu-ia-demo` (Claude y ChatGPT conectados).
//

import Foundation

enum IntegracionesSemillaUITest {
    static let argumento = "-uitest-integraciones"
    static let suite = "integraciones24.uitest"

    static var isActive: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains(argumento)
        #else
        return false
        #endif
    }

    /// El App Group aislado de las pruebas, o `nil` fuera de ellas.
    static var appGroup: UserDefaults? { almacen }

    /// Las preferencias aisladas de las pruebas, o `nil` fuera de ellas.
    static var local: UserDefaults? { almacen }

    private static let almacen: UserDefaults? = {
        #if DEBUG
        guard isActive, let defaults = UserDefaults(suiteName: suite) else { return nil }
        defaults.removePersistentDomain(forName: suite)
        sembrar(defaults, argumentos: UserDefaults.standard, now: .now)
        return defaults
        #else
        return nil
        #endif
    }()

    #if DEBUG
    /// Escribe los estados pedidos. Pública para sus pruebas unitarias.
    static func sembrar(_ defaults: UserDefaults, argumentos: UserDefaults, now: Date) {
        let apps = lista(argumentos.string(forKey: "uitest-integraciones-avisos"))
        let calladas = Set(lista(argumentos.string(forKey: "uitest-integraciones-avisos-callada")))
        for (indice, bank) in apps.enumerated() {
            var settings = BankNoticeSettings()
            settings.isSetUp = true
            BankNoticeActivityStore.save(settings, for: bank, defaults: defaults)
            if calladas.contains(bank) {
                for dia in 30..<40 {
                    let fecha = now.addingTimeInterval(-Double(dia) * 86_400)
                    BankNoticeActivityStore.record(.notUnderstood, bank: bank, at: fecha, defaults: defaults)
                }
            } else if indice == 0 {
                BankNoticeActivityStore.record(.notUnderstood, bank: bank, at: now.addingTimeInterval(-300), defaults: defaults)
            }
        }
        if argumentos.bool(forKey: "uitest-integraciones-applepay") {
            defaults.set(now.addingTimeInterval(-3_600).timeIntervalSince1970, forKey: ApplePayPendingStore.lastArrivalKey)
        }
        if argumentos.bool(forKey: "uitest-integraciones-correo") {
            BankEmailSetupStore.markSetUp(defaults: defaults)
        }
    }

    private static func lista(_ raw: String?) -> [BankNoticeBank] {
        (raw ?? "").split(separator: ",").compactMap { BankNoticeBank(rawValue: $0.trimmingCharacters(in: .whitespaces)) }
    }
    #endif
}
