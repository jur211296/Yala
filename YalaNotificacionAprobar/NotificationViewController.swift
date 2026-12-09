//
//  NotificationViewController.swift
//  YalaNotificacionAprobar
//
//  La vista ampliada del aviso del pago automático (2.4, parte 2). Al mantener pulsado el aviso «Netflix · S/ 44.90
//  listo para aprobar» enseña las cuentas y categorías más usadas en chips, con lo sugerido ya elegido.
//
//  Qué hace y qué no:
//  - Dibuja la ficha que la app mandó con el aviso (`Avisos24AprobarFicha`). No lee el almacén de Yala.
//  - Rehace los botones del sistema según lo que enseña: «Aprobar S/ 44.90» (Face ID con el teléfono bloqueado),
//    «Recordar en 1 hora» y «Cambiar en Yala»; con el borrador incompleto, solo «Completar en Yala».
//  - Al pulsar «Aprobar» o «Cambiar en Yala» deja lo elegido en la cola del App Group y pasa el botón a la app, que lo
//    aplica (`Avisos24PagoAutomatico.aprobar`). Si la cola no se puede escribir, se queda abierta con «No se pudo
//    guardar» y «Abrir Yala para terminar».
//  - «Otra…» deja lo elegido y abre Yala en el borrador.
//

import SwiftUI
import UIKit
import UserNotifications
import UserNotificationsUI

final class NotificationViewController: UIViewController, UNNotificationContentExtension {

    private var modelo: Avisos24AprobarModelo?
    private var anfitrion: UIViewController?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
    }

    func didReceive(_ notification: UNNotification) {
        let contenido = notification.request.content
        guard let ficha = Avisos24AprobarFicha.de(userInfo: contenido.userInfo) else {
            // Un aviso sin ficha (de una versión anterior): su texto, tal cual, sin botones nuevos.
            montar(AnyView(Avisos24AvisoSinFicha(titulo: contenido.title, cuerpo: contenido.body)))
            return
        }
        let modelo = Avisos24AprobarModelo(ficha: ficha, resueltos: Avisos24AprobarAlmacen.resueltos())
        modelo.alPedirOtra = { [weak self] decision in self?.abrirYala(con: decision) }
        self.modelo = modelo
        montar(AnyView(Avisos24AprobarVista(modelo: modelo)))
        actualizarBotones()
    }

    func didReceive(_ response: UNNotificationResponse,
                    completionHandler completion: @escaping (UNNotificationContentExtensionResponseOption) -> Void) {
        guard let modelo else {
            completion(.dismissAndForwardAction)
            return
        }
        if let accion = Avisos24AprobarBoton.accion(paraBoton: response.actionIdentifier, vista: modelo.vista,
                                                    puedeAprobar: modelo.puedeAprobar),
           !Avisos24AprobarAlmacen.encolar(modelo.decision(accion)) {
            modelo.vista = .noGuardado
            actualizarBotones()
            completion(.doNotDismiss)
            return
        }
        completion(.dismissAndForwardAction)
    }

    // MARK: - Privado

    private func montar(_ raiz: AnyView) {
        anfitrion?.willMove(toParent: nil)
        anfitrion?.view.removeFromSuperview()
        anfitrion?.removeFromParent()

        let nuevo = UIHostingController(rootView: raiz)
        nuevo.sizingOptions = .preferredContentSize
        nuevo.view.backgroundColor = .clear
        addChild(nuevo)
        nuevo.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(nuevo.view)
        NSLayoutConstraint.activate([
            nuevo.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            nuevo.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            nuevo.view.topAnchor.constraint(equalTo: view.topAnchor),
            nuevo.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        nuevo.didMove(toParent: self)
        anfitrion = nuevo
        ajustarAlto(nuevo)
    }

    override func preferredContentSizeDidChange(forChildContentContainer container: any UIContentContainer) {
        super.preferredContentSizeDidChange(forChildContentContainer: container)
        if let anfitrion { ajustarAlto(anfitrion) }
    }

    /// El alto que pide la vista para el ancho de la notificación: cabe entera, sin cortar, con letra grande incluida.
    private func ajustarAlto(_ hijo: UIViewController) {
        let ancho = view.bounds.width > 0 ? view.bounds.width : (view.window?.windowScene?.screen.bounds.width ?? 0)
        guard ancho > 0 else { return }
        let alto = hijo.view.systemLayoutSizeFitting(
            CGSize(width: ancho, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        preferredContentSize = CGSize(width: ancho, height: ceil(alto))
    }

    private func actualizarBotones() {
        guard let modelo else { return }
        extensionContext?.notificationActions = modelo.botones.map { boton in
            let opciones: UNNotificationActionOptions = switch boton.tipo {
            case .autenticado: [.authenticationRequired]
            case .enSegundoPlano: []
            case .abreYala: [.foreground]
            }
            return UNNotificationAction(identifier: boton.id, title: boton.titulo, options: opciones,
                                        icon: UNNotificationActionIcon(systemImageName: boton.icono))
        }
        if let anfitrion { ajustarAlto(anfitrion) }
    }

    /// «Otra…»: lo elegido viaja a la app por la cola; si no se pudo dejar, Yala se abre igual en el borrador.
    private func abrirYala(con decision: Avisos24AprobarDecision) {
        Avisos24AprobarAlmacen.encolar(decision)
        extensionContext?.performNotificationDefaultAction()
    }
}

/// Lo que se ve si el aviso no trae ficha: su título y su texto, con la letra de Yala.
private struct Avisos24AvisoSinFicha: View {
    let titulo: String
    let cuerpo: String

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(titulo).font(DS.Typography.subheadlineEmphasized)
            Text(cuerpo).font(DS.Typography.subheadline).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
