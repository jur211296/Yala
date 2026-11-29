//
//  AppleSignInCancelTests.swift
//  YalaTests / Finde23CuentaYGateway
//
//  Lote «Cuenta y gateway 2.3», punto 2: cancelar el inicio de sesión de Apple en la puerta de «Iniciar sesión»
//  se registraba como error. El cancel de SIWA llegaba como `ASAuthorizationError` crudo; el de Google ya era
//  `CloudAuthError.cancelled`, que las pantallas de entrada consumen sin alert.
//

import AuthenticationServices
import Foundation
import Testing

@testable import Yala

@Suite("Finde 2.3 · cancelar el inicio de sesión de Apple")
struct AppleSignInCancelTests {

    // MARK: - Traducción pura

    @Test func cancelBridgedEnum_becomesCloudAuthCancelled() {
        let failure = CloudAuthService.appleAuthorizationFailure(ASAuthorizationError(.canceled))
        #expect(failure as? CloudAuthError == .cancelled)
    }

    @Test func cancelRawNSError_becomesCloudAuthCancelled() {
        let raw = NSError(domain: ASAuthorizationError.errorDomain, code: ASAuthorizationError.canceled.rawValue)
        #expect(CloudAuthService.isAppleCancellation(raw))
        #expect(CloudAuthService.appleAuthorizationFailure(raw) as? CloudAuthError == .cancelled)
    }

    /// Control: un fallo de verdad sigue siendo un fallo, con su error de siempre.
    @Test func otherAppleErrors_passThroughUntouched() {
        for code in [ASAuthorizationError.failed, .invalidResponse, .notHandled, .unknown] {
            let error = ASAuthorizationError(code)
            #expect(!CloudAuthService.isAppleCancellation(error))
            let failure = CloudAuthService.appleAuthorizationFailure(error) as NSError
            #expect(failure.domain == ASAuthorizationError.errorDomain)
            #expect(failure.code == code.rawValue)
        }
    }

    /// El mismo número en otro dominio no es un cancel de Apple.
    @Test func sameCodeOtherDomain_isNotACancel() {
        let other = NSError(domain: NSURLErrorDomain, code: ASAuthorizationError.canceled.rawValue)
        #expect(!CloudAuthService.isAppleCancellation(other))
        #expect(!CloudAuthService.isAppleCancellation(CloudAuthError.cancelled))
    }

    // MARK: - Cableado del delegate

    /// El delegate es el único sitio por el que sale el error de la hoja nativa, y no se puede invocar con la
    /// continuación viva desde un test. Se fija su cuerpo: traduce el error y deja rastro solo si NO es un cancel.
    @Test func delegateTranslatesAndSkipsTheBreadcrumbOnCancel() throws {
        let source = try FindeSource.read("Yala/Services/CloudSync/CloudAuthService.swift")
        let start = try #require(source.range(of: "didCompleteWithError error: Error"))
        let body = String(source[start.upperBound...].prefix(600))
        #expect(body.contains("if !Self.isAppleCancellation(error) {"))
        #expect(body.contains("CloudSyncBreadcrumb.authSignInFailed(reason: \"apple-authorization\")"))
        #expect(body.contains("finishSignIn(.failure(Self.appleAuthorizationFailure(error)))"))
        #expect(!body.contains("finishSignIn(.failure(error))"))
    }
}

/// Lectura del código fuente para las pruebas de cableado de este lote.
enum FindeSource {
    static func read(_ relativePath: String, file: StaticString = #filePath) throws -> String {
        let root = URL(fileURLWithPath: "\(file)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }
}
