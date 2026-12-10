//
//  ComoPedir24DesdeLaBiblioteca.swift
//  Yala
//
//  La fila «Cómo pedirle cosas a Yala IA» de «Aprende Yala» abre la misma hoja que el «?» del chat (tutoriales 2.4,
//  parte 3). Desde aquí no hay campo donde escribir: tocar un ejemplo abre Yala IA con él escrito, sin enviarlo, pasando
//  antes por lo mismo que el botón de Yala IA de Registros —la oferta de Pro, la presentación de Yala IA o el permiso de
//  datos— si falta (`ComoPedir24Catalogo.alTocar`). Sin Pro la hoja se lee igual; el ejemplo abre la oferta.
//
//  Cada presentación espera a que la anterior se cierre (`onDismiss`): dos hojas pedidas en la misma vuelta desde el mismo
//  sitio se pisan (regla de presentaciones de `.claude/rules/swiftui-ds.md`).
//

import SwiftUI

struct ComoPedir24DesdeLaBiblioteca: ViewModifier {
    @Binding var isPresented: Bool

    @Environment(AppPreferences.self) private var appPreferences
    @State private var elegido: String?
    @State private var textoDelChat: String?
    @State private var muestraChat = false
    @State private var muestraOferta = false
    @State private var muestraPresentacion = false
    @State private var abrirChatTrasPresentacion = false
    @State private var muestraPermiso = false

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented, onDismiss: actuar) {
                ComoPedir24Sheet(origen: .biblioteca, tienePro: tienePro) { elegido = $0 }
            }
            .modifier(ComoPedir24Pasos(
                appPreferences: appPreferences,
                textoDelChat: textoDelChat,
                muestraChat: $muestraChat,
                muestraOferta: $muestraOferta,
                muestraPresentacion: $muestraPresentacion,
                abrirChatTrasPresentacion: $abrirChatTrasPresentacion,
                muestraPermiso: $muestraPermiso,
                alDesbloquear: { decidir() }))
    }

    private var tienePro: Bool { FeatureGateService.shared.canAccess(.chatAssistant) }

    /// La hoja de ejemplos ya se cerró: ahora sí se presenta lo siguiente.
    private func actuar() {
        guard let texto = elegido else { return }
        elegido = nil
        textoDelChat = texto
        decidir()
    }

    private func decidir() {
        guard textoDelChat != nil else { return }
        switch ComoPedir24Catalogo.alTocar(
            origen: .biblioteca,
            tienePro: tienePro,
            permisoAceptado: appPreferences.aiChatConsentAccepted,
            presentacionVista: appPreferences.hasShownYalaAIOnboarding
        ) {
        case .ofrecerPro: muestraOferta = true
        case .presentarYalaIA: muestraPresentacion = true
        case .pedirPermiso: muestraPermiso = true
        case .abrirChatConElTexto, .escribirEnElCampo: muestraChat = true
        }
    }
}

/// Las cuatro presentaciones que pueden seguir a un ejemplo, aparte para no cargar la cadena de quien lo monta.
private struct ComoPedir24Pasos: ViewModifier {
    let appPreferences: AppPreferences
    let textoDelChat: String?
    @Binding var muestraChat: Bool
    @Binding var muestraOferta: Bool
    @Binding var muestraPresentacion: Bool
    @Binding var abrirChatTrasPresentacion: Bool
    @Binding var muestraPermiso: Bool
    let alDesbloquear: () -> Void

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $muestraChat) {
                ChatSheetView(initialInput: textoDelChat)
            }
            .proUpgradeSheet(
                isPresented: $muestraOferta, feature: .chatAssistant, context: .proFeature, onUnlocked: alDesbloquear)
            .yalaAIOnboardingSheet(
                isPresented: $muestraPresentacion,
                pendingOpenChat: $abrirChatTrasPresentacion,
                showChatSheet: $muestraChat,
                // El enum de telemetría no tiene «biblioteca»; la presentación es la misma que la del Panel.
                launcher: .panel,
                onPersistFlag: { appPreferences.hasShownYalaAIOnboarding = true })
            .chatConsentAlert(isPresented: $muestraPermiso) { muestraChat = true }
    }
}

extension View {
    /// La hoja «Cómo pedirle cosas a Yala IA» abierta desde «Aprende Yala», con lo que sigue al tocar un ejemplo.
    func comoPedir24DesdeLaBiblioteca(isPresented: Binding<Bool>) -> some View {
        modifier(ComoPedir24DesdeLaBiblioteca(isPresented: isPresented))
    }
}
