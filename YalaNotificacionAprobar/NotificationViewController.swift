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
//  `UserNotificationsUI.framework` va enlazado A MANO en el target. De él solo se usa un protocolo, sin símbolos, y el
//  enlazador lo descarta si solo lo pide el `import`: iOS no encuentra entonces la clase con la que abre la extensión, la
//  cierra antes de `viewDidLoad` y el aviso queda en un recuadro vacío (YAL-465). Lo vigila `NotificacionAprobarVistaTests`.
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
        NotificationCenter.default.addObserver(self, selector: #selector(tecladoOculto),
                                               name: UIResponder.keyboardDidHideNotification, object: nil)
    }

    func didReceive(_ notification: UNNotification) {
        let contenido = notification.request.content
        let ficha: Avisos24AprobarFicha
        switch Avisos24AprobarContenido.de(userInfo: contenido.userInfo, titulo: contenido.title,
                                           cuerpo: contenido.body) {
        case .texto(let titulo, let cuerpo):
            // Un aviso sin ficha, o con la ficha a medias: su texto, tal cual, sin botones nuevos.
            modelo = nil
            montar(AnyView(Avisos24AvisoSinFicha(titulo: titulo, cuerpo: cuerpo)))
            return
        case .ficha(let recibida):
            ficha = recibida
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

    /// Al abrir el aviso iOS puede asomar el teclado un instante: recorta la vista a lo que queda libre, la baja hasta el
    /// final y, al irse el teclado, no la vuelve a medir (el monto quedaba cortado arriba). Pedir otro alto la re-mide.
    @objc private func tecladoOculto() {
        guard let anfitrion else { return }
        preferredContentSize.height += 1
        DispatchQueue.main.async { [weak self] in self?.ajustarAlto(anfitrion) }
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
            if !titulo.isEmpty { Text(titulo).font(DS.Typography.subheadlineEmphasized) }
            if !cuerpo.isEmpty { Text(cuerpo).font(DS.Typography.subheadline).foregroundStyle(.secondary) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
