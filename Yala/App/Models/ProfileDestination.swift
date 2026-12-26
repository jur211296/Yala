//
//  ProfileDestination.swift
//  Yala
//
//  Navigation destinations for ProfileView NavigationStack.
//

import Foundation

/// Destinations for Profile NavigationStack.
/// Extracted to its own file so other modules (e.g. SessionState) can reference it
/// without depending on ProfileView.
enum ProfileDestination: Hashable {
    case accounts
    case categories
    case tags
    case themes
    case personalization
    case currency
    case appIcon
    case notifications
    case favorites
    case budgets
    case userDataReset
    case faceIDProtectionGuide
    case subscription
    case tips
    case faq
    case iCloudSync
    case siriShortcuts
    /// «Correo del banco» (2.3): la dirección de reenvío y las guías de Gmail, Outlook e iCloud Mail. Solo en la nube.
    case bankEmail
    /// «Avisos del banco» (2.3, B2 del atajo del banco): la automatización de Atajos con la notificación o el correo del
    /// banco. Gratis y también con iCloud.
    case bankNotices
    case aiPrivacy
    /// «Comercios en común» (2.3, 2026-11-22): aportar o no a la lista anónima comercio → tipo, y qué se envía.
    case comerciosEnComun
    /// «Cómo usas Yala» (card p0iu): Yala completo o solo grupos, en las dos direcciones.
    case usageMode
    /// «Permisos de Yala» (UX 2.2 · L16-14): estado de cada permiso y un botón por permiso a Configuración.
    case permissions
    /// Modo Nube (I14): elección/gestión de almacenamiento (iCloud privado ↔ nube). Su fila la gobierna
    /// `StorageRowGateLogic`; en producción sigue oculta por el flag remoto (percent 0), no por
    /// `CloudBackendConfig.isConfigured`, que está abierto desde D-R1 paso 1.
    case storageMode
    /// "Tu cuenta de Yala" (§3.3.5): mapa/explainer del enlace privado ↔ nube (método, dónde viven los
    /// datos, desenlaces). Solo con sesión backend viva (DARK hoy).
    case yalaAccount
    /// «Tu IA» (2.3, «Conecta tu IA»): conectar Claude, ChatGPT o Grok, qué puede hacer y desconectarla. Gratis.
    case conectaTuIA
    /// «Pagos que se repiten» (lote 5 de 2.3): el interruptor de las propuestas y lo descartado, donde lo pone la
    /// definición. La misma pantalla que abren la tarjeta y el pie de Pagos planificados.
    case recurringProposals
    /// «Integraciones» (2.4, parte 1): la última fila de Preferencias, que sustituye a Siri y Atajos, Avisos del banco,
    /// Correo del banco y Tu IA. Esas cuatro pantallas siguen aquí: las abre el detalle de cada integración.
    case integraciones
    /// El detalle de una integración, lo que abre su fila.
    case integracion(IntegracionKind)
    /// La guía de Apple Pay de Tutoriales, abierta con «Empezar» desde el detalle de Apple Pay.
    case integracionGuiaApplePay
    /// La guía de una integración en un paso: el QR de las guías de la web (YAL-55).
    case integracionGuia(IntegracionGuiaDestino)
    /// La cuenta y los ajustes de una app de Avisos (la pantalla de cada banco de hoy).
    case integracionCuentaApp(BankNoticeBank)
}
