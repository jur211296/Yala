//
//  ConversacionProponeLoRestauradoTests.swift
//  YalaTests
//
//  Pulido de la build 14: Bienvenida › Entrar con iCloud privado › Traer mis datos con el perfil a medias. El resumen
//  saludaba con el nombre guardado y la conversación de tres preguntas lo volvía a pedir en blanco: `ContentView`
//  guardaba lo que trajo la copia (`prefilledOnboardingData`) y no se lo pasaba. Ahora la conversación sigue haciendo
//  las tres preguntas y propone el nombre y la moneda de la copia.
//

import Foundation
import Testing

@testable import Yala

@Suite("Pulido 3 · tras «Traer mis datos», la conversación propone lo que trajo la copia")
struct ConversacionProponeLoRestauradoTests {

    @Test("con el perfil a medias (nombre guardado, sin proveedor), se propone el nombre de la copia")
    func proponeElNombre() {
        #expect(WelcomeConversationLogic.proposedName(providerName: nil, restoredName: "Jürgen") == "Jürgen")
    }

    @Test("sin nombre en la copia, se propone el del proveedor o nada, como antes")
    func sinNombreEnLaCopia() {
        #expect(WelcomeConversationLogic.proposedName(providerName: "Ana García", restoredName: nil) == "Ana")
        #expect(WelcomeConversationLogic.proposedName(providerName: nil, restoredName: nil) == nil)
    }

    @Test("la moneda de la copia se propone; sin ella, la de la región")
    func proponeLaMoneda() {
        let copia = WelcomeConversationLogic.proposedCurrency(restoredCode: "USD", region: .pen)
        #expect(copia.currency == .usd)
        #expect(!copia.fromRegion)
        #expect(WelcomeConversationLogic.proposedCurrency(restoredCode: nil, region: .pen).currency == .pen)
    }

    @Test("ContentView le pasa a la conversación el nombre y la moneda de la copia")
    func cableado() throws {
        let contenido = try FuenteDelLote.codigo("Yala/App/ContentView.swift")
        let cover = try FuenteDelLote.cuerpo(de: "private var onboardingCover: some View {", en: contenido)
        #expect(cover.contains("restoredName: prefilledOnboardingData?.userName"))
        #expect(cover.contains("restoredCurrencyCode: prefilledOnboardingData?.primaryCurrencyCode"))
        let vista = try FuenteDelLote.codigo("Yala/App/Views/Onboarding/WelcomeConversationView.swift")
        #expect(vista.contains("proposedName(providerName: providerName, restoredName: restoredName)"))
        #expect(vista.contains("proposedCurrency(restoredCode: restoredCurrencyCode, region: regionCurrency)"))
    }
}
