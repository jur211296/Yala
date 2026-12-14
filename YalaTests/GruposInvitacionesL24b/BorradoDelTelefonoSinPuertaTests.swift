//
//  BorradoDelTelefonoSinPuertaTests.swift
//  YalaTests
//
//  Lote L24b · YAL-81 (`private-gate-device-wipe-navigates-after-its-gate-unmounted`).
//
//  «Es mi primera vez → privado» sobre un teléfono con datos: la persona confirma el borrado y, mientras borra, abre una
//  invitación de grupo. La invitación sustituye el paso del Welcome y desmonta la puerta, que cancela su `.task`. Hasta
//  este lote `wipeDevice` navegaba igual al terminar (`onProceed()` o `continueWithoutValidating()`) y la app salía por
//  el camino privado encima de la invitación. Desde aquí sigue el molde de `wipe()`: la cancelación se lee UNA vez tras
//  el borrado, lo durable se aplica siempre y la navegación solo con la puerta montada.
//

import Foundation
import Testing

@testable import Yala

@Suite("L24b · YAL-81 · el borrado del teléfono no sale si la puerta ya no está")
struct BorradoDelTelefonoSinPuertaTests {

    private static let ruta = "Yala/App/Views/Onboarding/WelcomePrivateICloudGateView.swift"

    private static func fuente() throws -> String {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    /// Cuerpo de la función que abre en `cabecera`, contando llaves.
    private static func cuerpo(de cabecera: String, en texto: String) throws -> String {
        let inicio = try #require(texto.range(of: cabecera))
        var profundidad = 0
        var dentro = false
        var fin = inicio.upperBound
        for indice in texto[inicio.lowerBound...].indices {
            let c = texto[indice]
            if c == "{" { profundidad += 1; dentro = true }
            if c == "}" { profundidad -= 1 }
            if dentro && profundidad == 0 { fin = texto.index(after: indice); break }
        }
        return String(texto[inicio.lowerBound..<fin])
    }

    /// La regla: con la puerta desmontada (la `.task` cancelada) no se navega; montada, sí.
    @Test func navegaSoloConLaPuertaMontada() {
        #expect(WelcomePrivateICloudGateView.deviceWipeNavigates(cancelled: false))
        #expect(!WelcomePrivateICloudGateView.deviceWipeNavigates(cancelled: true))
    }

    /// `wipeDevice` lee la cancelación UNA vez, justo tras el borrado y antes de cualquier efecto, y con ella decide
    /// las dos salidas: la de iCloud sin comprobar (lo durable siempre, la navegación según la puerta) y la normal.
    @Test func wipeDeviceLeeLaCancelacionUnaVezYNoNavegaSinPuerta() throws {
        let src = try Self.fuente()
        let funcion = try Self.cuerpo(de: "private func wipeDevice(iCloudUnverified: Bool) async {", en: src)
        #expect(funcion.components(separatedBy: "Task.isCancelled").count - 1 == 1,
                "La cancelación se lee una sola vez: leída dos veces, las dos salidas pueden discrepar.")
        let borrado = try #require(funcion.range(of: "await deviceCorpus.wipe()"))
        let lectura = try #require(funcion.range(of: "let cancelled = Task.isCancelled"))
        #expect(borrado.upperBound <= lectura.lowerBound, "La cancelación se lee DESPUÉS del borrado.")
        #expect(funcion.contains("continueWithoutValidating(navigates: navigates)"))
        #expect(funcion.contains("let navigates = Self.deviceWipeNavigates(cancelled: cancelled)"))
        // `onProceed()` sin mirar la puerta es justo el bug: solo puede ir dentro de `if navigates`.
        #expect(funcion.components(separatedBy: "onProceed()").count - 1 == 1)
        let rama = try #require(funcion.range(of: "if navigates {"))
        let salida = try #require(funcion.range(of: "onProceed()"))
        #expect(rama.lowerBound < salida.lowerBound)
    }

    /// Lo durable del camino sin comprobar va ANTES de la decisión de navegar, en el único escritor del testigo.
    @Test func loDurableSeAplicaAunqueNoSeNavegue() throws {
        let src = try Self.fuente()
        let helper = try Self.cuerpo(de: "private func continueWithoutValidating(navigates: Bool = true) {", en: src)
        let testigo = try #require(helper.range(of: "markPrivateChoseWithoutICloud()"))
        let guarda = try #require(helper.range(of: "guard navigates else { return }"))
        let salida = try #require(helper.range(of: "onProceed()"))
        #expect(testigo.upperBound <= guarda.lowerBound)
        #expect(guarda.upperBound <= salida.lowerBound)
    }
}
