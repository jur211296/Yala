//
//  VueloDelGasto.swift
//  Yala
//
//  Guardar un gasto (YAL-29, opción C): al tocar «Aceptar» en «Gasto guardado», el registro vuela desde la pantalla de
//  éxito hasta su fila en «Últimos registros». Si esa fila no está a la vista (el Panel arriba del todo, otra pantalla, una
//  fecha pasada), termina discreto: baja con la hoja y se desvanece. No toca cómo se guarda ni mueve el Panel.
//
//  Tres piezas: el formulario avisa de qué se guardó y de cuándo se cierra (`preparar`, `lanzar`), la fila dice dónde está
//  y guarda su sitio (`llegadaDelGasto`), y el vuelo va en una ventana propia que no recoge toques.
//

import SwiftData
import SwiftUI
import UIKit

/// Dónde está la fila que espera al gasto.
nonisolated struct MarcoDeLlegada: Equatable, Sendable {
    /// En coordenadas de la ventana.
    var fila: CGRect
    /// «Ocultar montos» del Panel: lo que vuela los oculta igual que la fila.
    var ocultaMontos: Bool
}

/// Cómo acaba el vuelo. Lógica pura para poder probarla.
nonisolated enum FinalDelVuelo: Equatable, Sendable {
    case enLaFila(CGRect)
    case discreto

    /// La fila tiene que verse entera entre las barras: volar hasta media fila tapada dejaría el gasto encima de la barra.
    /// - Parameter hojas: las presentadas en la ventana al aceptar. Con otra debajo del formulario (la Bandeja, una foto),
    ///   al cerrarse se ve esa y no el Panel.
    static func decidir(marco: CGRect?, visor: CGRect?, hojas: Int) -> FinalDelVuelo {
        guard hojas <= 1, let marco, let visor, marco.width > 0, marco.height > 0,
              visor.insetBy(dx: -1, dy: -1).contains(marco) else { return .discreto }
        return .enLaFila(marco)
    }
}

@MainActor
@Observable
final class VueloDelGasto {
    static let shared = VueloDelGasto()

    /// Un registro en una ventana: con dos ventanas de Yala, cada Panel mira solo lo suyo.
    struct Espera: Equatable {
        let registro: PersistentIdentifier
        let ventana: UUID
    }

    /// Lo que se acaba de guardar: su fila dice dónde está. Fuera de eso nadie mide nada al desplazar el Panel.
    private(set) var esperado: Espera?
    /// El gasto va de camino: su fila guarda el sitio, vacía.
    private(set) var enCamino: Espera?
    /// El gasto llegó: su fila se marca un momento.
    private(set) var recienLlegado: Espera?

    @ObservationIgnored private var marco: MarcoDeLlegada?
    /// Lo que se ve del Panel entre las barras, por ventana.
    @ObservationIgnored private var visores: [UUID: CGRect] = [:]
    @ObservationIgnored private var ventana: UIWindow?

    // MARK: Lo que cuentan las vistas

    func preparar(_ registro: PersistentIdentifier, ventana: UUID) {
        marco = nil
        esperado = Espera(registro: registro, ventana: ventana)
    }

    /// La pantalla de éxito se fue sin «Aceptar» (Editar, Registrar otro, deslizar): no hay vuelo.
    func olvidar() {
        esperado = nil
        marco = nil
    }

    func laFilaEsta(_ marco: MarcoDeLlegada?, para espera: Espera) {
        guard esperado == espera else { return }
        self.marco = marco
    }

    func elPanelSeVe(_ visor: CGRect, en ventana: UUID) { visores[ventana] = visor }

    func marcaVista(_ espera: Espera) {
        if recienLlegado == espera { recienLlegado = nil }
    }

    // MARK: El vuelo

    /// Despega. Quien llama cierra el formulario en la misma vuelta.
    func lanzar(_ registro: TransactionItem, tema: YalaTheme, preferencias: AppPreferences) {
        guard let espera = esperado, espera.registro == registro.persistentModelID,
              let escena = SceneRegistry.shared.windowScene(for: espera.ventana) else { return olvidar() }
        let llegada = marco
        let final = FinalDelVuelo.decidir(
            marco: llegada?.fila, visor: visores[espera.ventana],
            hojas: ModalPresentationProbe.presentationDepth(in: escena))
        olvidar()
        retirarVentana()

        let ventana = UIWindow(windowScene: escena)
        // Encima de la hoja que se cierra, por debajo de una alerta del sistema. Como `DraftDiscardUndoNotice`.
        ventana.windowLevel = .normal + 1
        ventana.isUserInteractionEnabled = false
        ventana.accessibilityElementsHidden = true
        if let estilo = escena.keyWindow?.traitCollection.userInterfaceStyle { ventana.overrideUserInterfaceStyle = estilo }
        let raiz = UIViewController()
        raiz.view.backgroundColor = .clear
        ventana.rootViewController = raiz
        ventana.isHidden = false
        self.ventana = ventana

        let ancho: CGFloat = switch final {
        case .enLaFila(let fila): fila.width
        case .discreto: min(ventana.bounds.width - 2 * DS.Spacing.xxl, Boleto.anchoMaximo)
        }
        let boleto = Boleto(
            fila: ContenidoDelBoleto(registro: registro)
                .environment(\.yalaTheme, tema)
                .environment(\.amountsHidden, llegada?.ocultaMontos ?? false)
                .environment(preferencias),
            fondo: TarjetaDelBoleto().environment(\.yalaTheme, tema),
            ancho: ancho)
        raiz.view.addSubview(boleto)

        if case .enLaFila = final { enCamino = espera }
        boleto.volar(en: raiz.view.bounds, hasta: final) { [weak self, weak ventana] in
            // Otro vuelo lo relevó a medio camino (dos ventanas): lo que siga es del otro.
            guard let self, let ventana, self.ventana === ventana else { return }
            if case .enLaFila = final {
                DS.Haptic.light()
                enCamino = nil
                recienLlegado = espera
            }
            // La fila ya está debajo, igual: el boleto se funde sin que se note.
            UIView.animate(withDuration: Boleto.relevo, delay: 0.05, options: .curveEaseOut) {
                boleto.alpha = 0
            } completion: { _ in
                ventana.isHidden = true
                if self.ventana === ventana { self.ventana = nil }
            }
        }
    }

    /// Un vuelo nuevo con otro a medias: el de antes se quita y su fila vuelve.
    private func retirarVentana() {
        ventana?.isHidden = true
        ventana = nil
        enCamino = nil
    }
}

// MARK: - Lo que vuela

/// La fila de «Últimos registros», sobre una tarjeta que se queda por el camino.
private struct ContenidoDelBoleto: View {
    let registro: TransactionItem

    var body: some View {
        // Borrado a mitad de vuelo (otra ventana, la nube): leerlo aborta la app.
        if !registro.isDeleted, registro.modelContext != nil {
            FilaUltimoRegistro(record: registro)
        }
    }
}

private struct TarjetaDelBoleto: View {
    @Environment(\.yalaTheme) private var theme

    var body: some View {
        // El color crudo y no `.thCard`: su sombra propia se transparentaba al fundirse la tarjeta y la llegada se veía
        // gris. Debajo, el fondo: en los temas oscuros la tarjeta deja ver lo de detrás.
        let forma = RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
        forma.fill(theme.background).overlay(forma.fill(theme.card))
    }
}

/// El movimiento lo lleva Core Animation, no SwiftUI: al cerrarse la hoja el Panel recalcula en el hilo principal, y una
/// animación de SwiftUI se pararía a mitad de camino.
private final class Boleto: UIView {
    static let anchoMaximo: CGFloat = 420
    static let relevo: TimeInterval = 0.16
    private static let aire = UIEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
    private static let despegue: TimeInterval = 0.42
    private static let viaje: TimeInterval = 0.6

    /// Lleva el despegue (escala y giro); la vista de fuera, el viaje. En dos vistas para que sus resortes no se pisen.
    private let cuerpo = UIView()
    /// Aparte de la tarjeta, para irse antes: a la vez, la sombra se transparentaba y ensuciaba la fila.
    private let sombra = UIView()
    private let tarjeta: UIView
    private let anfitriones: [UIViewController]

    init(fila: some View, fondo: some View, ancho: CGFloat) {
        let anfitrionFila = UIHostingController(rootView: fila)
        let anfitrionFondo = UIHostingController(rootView: fondo)
        // Sin esto cada una se aparta de la barra de estado al pasar cerca.
        anfitrionFila.safeAreaRegions = []
        anfitrionFondo.safeAreaRegions = []
        anfitriones = [anfitrionFila, anfitrionFondo]
        tarjeta = anfitrionFondo.view
        let alto = anfitrionFila.sizeThatFits(in: CGSize(width: ancho, height: .greatestFiniteMagnitude)).height
        let aire = Self.aire
        let caja = CGRect(x: 0, y: 0, width: ancho + aire.left + aire.right, height: alto + aire.top + aire.bottom)
        super.init(frame: caja)

        cuerpo.frame = caja
        addSubview(cuerpo)
        sombra.frame = caja
        sombra.layer.shadowColor = UIColor.black.cgColor
        sombra.layer.shadowOpacity = 0.22
        sombra.layer.shadowRadius = 22
        sombra.layer.shadowOffset = CGSize(width: 0, height: 12)
        sombra.layer.shadowPath = UIBezierPath(roundedRect: caja, cornerRadius: DS.Radius.xl).cgPath
        cuerpo.addSubview(sombra)
        tarjeta.frame = caja
        tarjeta.backgroundColor = .clear
        cuerpo.addSubview(tarjeta)
        anfitrionFila.view.frame = caja.inset(by: aire)
        anfitrionFila.view.backgroundColor = .clear
        cuerpo.addSubview(anfitrionFila.view)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    func volar(en campo: CGRect, hasta final: FinalDelVuelo, alLlegar: @escaping () -> Void) {
        // Sale de donde la pantalla de éxito enseña el importe.
        center = CGPoint(x: campo.midX, y: campo.minY + campo.height * 0.4)
        alpha = 0
        cuerpo.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
        UIView.animate(withDuration: 0.12, delay: 0, options: .curveEaseOut) { self.alpha = 1 }

        switch final {
        case .enLaFila(let fila):
            UIView.animate(springDuration: 0.35, bounce: 0.3) {
                self.cuerpo.transform = CGAffineTransform(rotationAngle: -.pi / 60).scaledBy(x: 0.94, y: 0.94)
            }
            // Todo pedido de una vez: aunque el hilo principal se ocupe a medio vuelo, el resto ya está en marcha.
            UIView.animate(springDuration: Self.viaje, bounce: 0.2, delay: Self.despegue) {
                self.cuerpo.transform = .identity
                self.center = CGPoint(x: fila.midX, y: fila.midY)
            }
            UIView.animate(withDuration: 0.24, delay: Self.despegue + 0.08, options: .curveEaseIn) {
                self.sombra.alpha = 0
            }
            UIView.animate(withDuration: 0.2, delay: Self.despegue + 0.34, options: .curveEaseIn) {
                self.tarjeta.alpha = 0
            }
            // No en el final del resorte: UIKit lo da medio segundo después de que ya se ve quieto.
            Task { @MainActor in
                do { try await Task.sleep(for: .seconds(Self.despegue + Self.viaje)) } catch { /* llega igual */ }
                alLlegar()
            }
        case .discreto:
            UIView.animate(springDuration: 0.35, bounce: 0.3) {
                self.cuerpo.transform = CGAffineTransform(scaleX: 0.94, y: 0.94)
            }
            UIView.animate(withDuration: 0.32, delay: 0.3, options: .curveEaseIn) {
                self.cuerpo.transform = CGAffineTransform(translationX: 0, y: 90).scaledBy(x: 0.7, y: 0.7)
                self.cuerpo.alpha = 0
            } completion: { _ in alLlegar() }
        }
    }
}

// MARK: - La fila que lo recibe

extension EnvironmentValues {
    /// Solo la fila del Panel recibe el gasto que llega volando. La hoja de una cuenta lo apaga: pinta la misma fila.
    @Entry var recibeElVueloDelGasto = true
}

private struct LlegadaDelGasto: ViewModifier {
    let registro: PersistentIdentifier
    @Environment(\.recibeElVueloDelGasto) private var recibeElVuelo

    /// Opcional: la vista previa del «?» y las pruebas no llevan navegación.
    @Environment(SceneNavigation.self) private var navigation: SceneNavigation?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var espera: VueloDelGasto.Espera? {
        guard recibeElVuelo else { return nil }
        return navigation.map { VueloDelGasto.Espera(registro: registro, ventana: $0.id) }
    }

    func body(content: Content) -> some View {
        let vuelo = VueloDelGasto.shared
        let marcada = espera != nil && vuelo.recienLlegado == espera
        content
            .background {
                RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                    .fill(.thAccent)
                    .opacity(marcada ? 0.14 : 0)
                    .padding(-DS.Spacing.sm)
            }
            .background {
                if let espera, vuelo.esperado == espera { MedidorDeLlegada(espera: espera) }
            }
            .scaleEffect(marcada ? 1.03 : 1)
            .animation(marcada ? .spring(duration: 0.3, bounce: 0.4) : .easeOut(duration: 0.7), value: marcada)
            // Fuera de esa animación: la fila aparece de golpe bajo lo que llega. Fundida, las dos se veían a medias.
            .opacity(espera != nil && vuelo.enCamino == espera ? 0 : 1)
            .task(id: marcada) {
                guard marcada, let espera else { return }
                do { try await Task.sleep(for: .milliseconds(700)) } catch { /* la fila se fue: se desmarca igual */ }
                vuelo.marcaVista(espera)
            }
    }
}

/// Mide la fila solo mientras se espera su gasto, y solo con el Panel a la vista.
private struct MedidorDeLlegada: View {
    let espera: VueloDelGasto.Espera

    @Environment(\.isRootPageShown) private var isRootPageShown
    @Environment(\.amountsHidden) private var amountsHidden

    var body: some View {
        let seVe = isRootPageShown
        let oculta = amountsHidden
        Color.clear
            .onGeometryChange(for: MarcoDeLlegada?.self) {
                seVe ? MarcoDeLlegada(fila: $0.frame(in: .global), ocultaMontos: oculta) : nil
            } action: { VueloDelGasto.shared.laFilaEsta($0, para: espera) }
    }
}

extension View {
    /// La fila donde aterriza el gasto recién guardado.
    func llegadaDelGasto(_ registro: PersistentIdentifier) -> some View {
        modifier(LlegadaDelGasto(registro: registro))
    }

    /// El trozo del Panel que queda a la vista entre las barras: decide si el gasto puede volar hasta su fila.
    func visorDelVuelo(en ventana: UUID) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
            VueloDelGasto.shared.elPanelSeVe($0, en: ventana)
        }
    }
}
