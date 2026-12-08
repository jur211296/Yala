//
//  PerdidaPersonalSinCifraTests.swift
//  YalaTests / LoteL23Nube
//
//  Card «En la nube, aceptar perder tus cambios cuando el aviso no pudo contarlos se lleva también lo que apuntes después»
//  (ticket `personal-loss-without-a-count-covers-own-edits-made-after-the-notice`, opción A recomendada en el triage y
//  aprobada por Jürgen el 2026-12-08: la misma regla que Grupos desde el 2026-10-05).
//
//  Dos mitades del arreglo, cada una con su mutante:
//   1. con los cambios del History sin leer (`uncaptured == nil`) el cierre NO ofrece perder: enseña el atasco sin salida.
//      Mutante: quitar el `guard pending.uncaptured != nil` de `personalUploadBlockDecision` → vuelve `.offerLoss`.
//   2. lo aceptado sin cifra deja de cubrir un cambio nuevo. Mutante: devolver `coversUncaptured` a `lossHalfCovers` → cubre.
//

import Foundation
import Testing

@testable import Yala

@Suite("L23 · sin cifra no se ofrece perder los cambios personales")
struct PerdidaPersonalSinCifraTests {

    private typealias L = CloudSignOutFlowLogic

    @Test func historySinLeer_conAttestOSinSesion_noOfrecePerder() {
        let a = UUID()
        let attest = L.personalUploadBlockDecision(reason: .attestUnavailable, pending: L.PersonalLoss(rows: [a], uncaptured: nil),
                                                   acceptance: nil, ownersSessionIsGone: true)
        #expect(attest == .block(shown: .personalCaptureUnfinished))
        // Sin sesión del dueño, el aviso de volver a entrar (no pierde nada y deja la puerta abierta), sin la salida.
        let sinSesion = L.personalUploadBlockDecision(reason: .cloudSessionExpired,
                                                      pending: L.PersonalLoss(rows: [a], uncaptured: nil),
                                                      acceptance: nil, ownersSessionIsGone: true)
        #expect(sinSesion == .block(shown: .cloudSessionExpired))
    }

    /// Control: con la cifra leída la salida sigue abierta como antes. Sin esto, un `guard` que bloqueara siempre pasaría.
    @Test func historyLeido_siOfrecePerder() {
        let decision = L.personalUploadBlockDecision(reason: .attestUnavailable,
                                                     pending: L.PersonalLoss(rows: [UUID()], uncaptured: ["k"]),
                                                     acceptance: nil, ownersSessionIsGone: true)
        #expect(decision == .offerLoss(shown: .personalAttestUnavailable, cause: .attestUnavailable))
    }

    @Test func aceptadoSinCifra_noCubreUnCambioApuntadoDespues() {
        let a = UUID()
        let aceptado = L.PersonalLossAcceptance(offer: L.PersonalLoss(rows: [a], uncaptured: nil), cause: .attestUnavailable)
        #expect(!aceptado.coversUncaptured(["apuntado-despues"]))
        #expect(!L.residualUncapturedAllowsSignOut(now: ["apuntado-despues"], acceptance: aceptado),
                "el recuento pegado al borrado para el cierre")
        // Y el paso 1 no sigue con lo aceptado: vuelve a bloquear sin salida mientras no se pueda contar.
        #expect(L.personalUploadBlockDecision(reason: .attestUnavailable, pending: L.PersonalLoss(rows: [a], uncaptured: ["n"]),
                                              acceptance: aceptado, ownersSessionIsGone: false)
                == .offerLoss(shown: .personalAttestUnavailable, cause: .attestUnavailable))
        #expect(aceptado.coversUncaptured([]), "sin nada fuera del outbox, lo aceptado sigue valiendo")
    }
}
