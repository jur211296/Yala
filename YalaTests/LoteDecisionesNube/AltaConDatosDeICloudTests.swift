//
//  AltaConDatosDeICloudTests.swift
//  YalaTests
//
//  Lote 2.4 de decisiones de la nube, pieza 2 · ticket `born-cloud-sign-up-over-mirror-imported-rows-skips-the-corpus-check`,
//  opción A de Jürgen (2026-12-09): crear una cuenta nueva en la nube en un teléfono con datos del iCloud privado deja
//  iCloud aparte ANTES de firmar, igual que entrar. Hasta ese día el alta se saltaba esa puerta y armaba la nube sobre lo
//  que el espejo había bajado del Apple ID del teléfono: el primer drain lo habría subido a la cuenta nueva.
//
//  La decisión es la función pura de siempre (`WelcomeLeaveICloudBeforeSignIn`) y lo nuevo es el CABLEADO: que las dos
//  entradas del alta la consulten antes de abrir la hoja de inicio de sesión, y la de los botones además antes del
//  consentimiento. Con el código de antes, los escaneos de cableado caen.
//

import Foundation
import Testing
@testable import Yala

@Suite("Lote nube 2.4 · el alta con datos de iCloud: qué decide la puerta")
struct AltaConDatosDeICloudLogicTests {

    @Test("Alta sin datos en el teléfono: sigue igual, se firma y se crea la cuenta")
    func altaSinDatos_sigueIgual() {
        // Sin datos, ni con la copia de iCloud lista se deja nada aparte: el alta de siempre.
        #expect(!WelcomeLeaveICloudBeforeSignIn.leavesICloudAsideFirst(
            hasLocalData: false, restoreInProgress: false, hasClaimSeal: false, asideExit: .leaveICloudAside))
        #expect(!WelcomeLeaveICloudBeforeSignIn.leavesICloudAsideFirst(
            hasLocalData: false, restoreInProgress: false, hasClaimSeal: false, asideExit: .staysBlocked))
    }

    @Test("Alta con datos del iCloud privado con copia: se deja iCloud aparte antes de firmar")
    func altaConDatos_dejaICloudAparte() {
        #expect(WelcomeLeaveICloudBeforeSignIn.leavesICloudAsideFirst(
            hasLocalData: true, restoreInProgress: false, hasClaimSeal: false, asideExit: .leaveICloudAside))
    }

    @Test("Tras reabrir, la entrada retoma con el MISMO método, por la puerta que vuelve a medir")
    func trasReabrir_retomaConElMismoMetodo() {
        for provider in [CloudSignInProvider.apple, .google] {
            let destino = ICloudAsideEntryLogic.destination(after: provider)
            #expect(ICloudAsideEntryLogic.provider(resuming: destino) == provider)
        }
    }

    @Test("Y en el acceso único, una cuenta que no existe se ofrece crear: no hace falta pantalla nueva")
    func accesoUnicoSinCuenta_ofreceCrearla() {
        #expect(UnifiedAccessLogic.phaseWithoutAccount(isUnifiedAccess: true, offersSignUp: true) == .createAccount)
    }
}

@Suite("Lote nube 2.4 · el alta con datos de iCloud: cableado de la pantalla")
struct AltaConDatosDeICloudWiringTests {

    private func viewSource() throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(
            "Yala/App/Views/Onboarding/WelcomeCloudSignInView.swift"), encoding: .utf8)
    }

    /// El cuerpo de una función privada, de su firma a la siguiente `private `.
    private func body(of signature: String, in source: String) throws -> Substring {
        let start = try #require(source.range(of: signature))
        let rest = source[start.upperBound...]
        let end = rest.range(of: "    private ")?.lowerBound ?? rest.endIndex
        return rest[..<end]
    }

    @Test("La comprobación ya no excluye el alta")
    func laComprobacionNoExcluyeElAlta() throws {
        let fn = try body(of: "private func leavesICloudAsideInsteadOfSigningIn()", in: try viewSource())
        #expect(!fn.contains("bornCloud"))
        #expect(fn.contains("guard !CloudAuthService.shared.hasSession else { return false }"),
                "Con la sesión viva no hay hoja que ahorrar: el reintento del alta no puede dejar iCloud aparte.")
    }

    @Test("Los botones del alta dejan iCloud aparte ANTES del consentimiento, que si no se pediría dos veces")
    func losBotonesDelAltaMiranAntesDelConsentimiento() throws {
        let fn = try body(of: "private func beginBornCloudSignUp(with provider: CloudSignInProvider) {", in: try viewSource())
        let check = try #require(fn.range(of: "if leavesICloudAsideInsteadOfSigningIn() {"))
        let consent = try #require(fn.range(of: "showConsent = true"))
        #expect(check.lowerBound < consent.lowerBound)
        #expect(fn[check.upperBound...].hasPrefix("\n            onLeaveICloudAside(provider)\n            return"))
    }

    @Test("Toda entrada al alta mira el corpus de iCloud antes de abrir la hoja de inicio de sesión")
    func elFlujoDelAltaMiraAntesDeFirmar() throws {
        let fn = try body(of: "private func runBornCloudFlow() async {", in: try viewSource())
        let check = try #require(fn.range(of: "if leavesICloudAsideInsteadOfSigningIn() {"))
        let signIn = try #require(fn.range(of: "guard await ensureSignedIn() else { return }"))
        #expect(check.lowerBound < signIn.lowerBound, "La hoja de inicio de sesión del alta se abría antes de dejar iCloud aparte.")
        #expect(fn[check.upperBound...].hasPrefix("\n            onLeaveICloudAside(provider)\n            return"))
    }
}
