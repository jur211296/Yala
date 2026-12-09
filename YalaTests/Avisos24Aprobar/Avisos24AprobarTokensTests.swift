//
//  Avisos24AprobarTokensTests.swift
//  YalaTests
//
//  La extensión de la vista ampliada (`YalaNotificacionAprobar`) no compila con `YalaTests`, así que aquí solo cabe leer
//  su fuente. Tres cosas: sus tokens son copia literal de `DesignTokens.swift` (ningún color ni tamaño nuevo), sus
//  categorías son las que la app registra, y «Aprobar» pide Face ID con el teléfono bloqueado.
//

import Foundation
import Testing
@testable import Yala

struct Avisos24AprobarTokensTests {

    private static func fuente(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    /// Cada `static let` del espejo, línea a línea, está tal cual en `DesignTokens.swift`. Si un token cambia allí, esta
    /// prueba pide cambiarlo en la extensión.
    @Test func losTokensDeLaExtensionSonCopiaLiteral() throws {
        let espejo = try Self.fuente("YalaNotificacionAprobar/DSDeLaExtension.swift")
        let original = Set(try Self.fuente("Yala/App/Theme/DesignTokens.swift")
            .components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) })
        let lineas = espejo.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.hasPrefix("static let ") }
        #expect(lineas.count == 16, "El espejo cambió de tamaño: \(lineas.count) tokens.")
        for linea in lineas {
            #expect(original.contains(linea), "No está en DesignTokens.swift: \(linea)")
        }
    }

    /// La vista solo usa tokens del espejo, y ningún color escrito a mano salvo el de la ficha.
    @Test func laVistaNoTraeColoresNuevos() throws {
        let vista = try Self.fuente("Yala/App/Logic/Avisos24/Avisos24AprobarVista.swift")
        #expect(!vista.contains("Color(red:"))
        #expect(!vista.contains("UIColor("))
        let hexLiterales = vista.matches(of: /Color\(hex: "/).count
        #expect(hexLiterales <= 1, "Solo el fondo oscuro de la tarjeta (#1C1C1E, el de YalaTheme) va escrito en hex.")
    }

    /// Las categorías que abre la extensión son las que la app registra (`Avisos24Categorias`).
    @Test func lasCategoriasDelInfoPlistSonLasRegistradas() throws {
        let plist = try Self.fuente("YalaNotificacionAprobar/Info.plist")
        for categoria in [Avisos24Categorias.pagoListo, Avisos24Categorias.pagoIncompleto,
                          Avisos24Categorias.pagoNoGuardado] {
            #expect(plist.contains("<string>\(categoria)</string>"), "Falta \(categoria) en el Info.plist.")
        }
        #expect(plist.contains("UNNotificationExtensionUserInteractionEnabled"))
        #expect(plist.contains("$(APP_GROUP_IDENTIFIER)"))
    }

    /// «Aprobar» guarda dinero: con el teléfono bloqueado pide Face ID. Y el botón que no se pudo escribir no se cierra.
    @Test func elControladorPideFaceIDYNoCierraSiNoGuardo() throws {
        let controlador = try Self.fuente("YalaNotificacionAprobar/NotificationViewController.swift")
        #expect(controlador.contains("case .autenticado: [.authenticationRequired]"))
        #expect(controlador.contains("completion(.doNotDismiss)"))
        #expect(controlador.contains("modelo.vista = .noGuardado"))
        // El que la vista ampliada abra el almacén de SwiftData pondría dos espejos de CloudKit sobre un mismo archivo.
        #expect(!controlador.contains("import SwiftData"))
        #expect(!controlador.contains("ModelContainer"))
    }
}
