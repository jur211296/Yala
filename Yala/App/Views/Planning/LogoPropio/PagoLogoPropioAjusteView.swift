//
//  PagoLogoPropioAjusteView.swift
//  Yala
//
//  La pantalla para ajustar la foto del logo propio (pedido de Jürgen del 30-nov-2026). Se abre tras elegir la foto en
//  la galería: la foto llena un cuadrado con el círculo del logo marcado, se mueve arrastrando y se acerca o aleja
//  pellizcando o con el deslizador. Debajo, cómo se verá en la lista de pagos. «Cancelar» no guarda nada; «Usar»
//  guarda el recorte elegido, en el mismo tamaño y formato de siempre (`PagoLogoPropioFoto`).
//
//  Lo que se ve y lo que se guarda salen de la misma cuenta (`PagoLogoPropioAjuste`).
//

import SwiftUI
import UIKit

/// La foto elegida, ya leída y reducida, lista para ajustar.
struct PagoLogoPropioFotoParaAjustar: Identifiable {
    let id = UUID()
    let imagen: UIImage

    /// El tamaño de la foto en píxeles, el que usa la cuenta del recorte.
    var tamano: CGSize {
        guard let cg = imagen.cgImage else { return imagen.size }
        return CGSize(width: cg.width, height: cg.height)
    }
}

/// La foto con un ajuste, recortada a un cuadrado de lado `lado`. La usan el editor y la vista previa.
struct PagoLogoPropioRecorteVista: View {
    let foto: PagoLogoPropioFotoParaAjustar
    let ajuste: PagoLogoPropioAjuste
    let lado: CGFloat

    var body: some View {
        let marco = ajuste.marcoDeLaFoto(foto.tamano, circulo: lado)
        Image(uiImage: foto.imagen)
            .resizable()
            .frame(width: marco.width, height: marco.height)
            .position(x: marco.midX, y: marco.midY)
            .frame(width: lado, height: lado)
            .clipped()
            .accessibilityHidden(true)
    }
}

struct PagoLogoPropioAjusteView: View {
    let foto: PagoLogoPropioFotoParaAjustar
    let nombreDelPago: String
    /// Se llama una sola vez, con lo que decidió la persona.
    let alTerminar: (PagoLogoPropioAjusteDesenlace) -> Void

    @Environment(\.yalaTheme) private var theme
    @State private var ajuste = PagoLogoPropioAjuste.centrado
    /// Lo último que dieron los gestos en curso: cada cambio se aplica como paso sobre el ajuste de ahora, así arrastrar
    /// y pellizcar a la vez se suman.
    @State private var ultimoTraslado: CGSize = .zero
    @State private var ultimoAumento: CGFloat = 1
    /// El valor del deslizador, que sigue al zoom (un pellizco también lo mueve).
    @State private var zoomDelDeslizador: CGFloat = 1
    @State private var guardando = false
    @State private var lado: CGFloat = 0
    @ScaledMetric(relativeTo: .body) private var ladoVistaPrevia: CGFloat = DS.Icon.badgeLarge

    /// Lo que mueve una acción de VoiceOver: una décima del círculo.
    private static let pasoAccesible: CGFloat = 0.1

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.Spacing.xl) {
                    Text(PagoLogoPropioText.adjustHelp)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                    editor
                    zoomSlider
                    vistaPrevia
                }
                .padding(DS.Spacing.lg)
                .readableColumn()
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationTitle(PagoLogoPropioText.adjustTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    YalaToolbarTextButton(L10n.Action.cancel) { alTerminar(.cancelado) }
                        .accessibilityIdentifier("logo_photo_adjust_cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    YalaToolbarTextButton(PagoLogoPropioText.use) { usar() }
                        .fontWeight(.semibold)
                        .disabled(guardando)
                        .accessibilityIdentifier("logo_photo_adjust_use")
                }
            }
        }
        .yalaScreenBackground(.subtle)
        .interactiveDismissDisabled()
    }

    // MARK: - Editor

    /// La foto en un cuadrado con el círculo marcado: lo de fuera del círculo se oscurece y no se guarda.
    private var editor: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 360)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { lado = $0 }
            .overlay {
                if lado > 0 {
                    ZStack {
                        PagoLogoPropioRecorteVista(foto: foto, ajuste: ajuste, lado: lado)
                        // Fuera del círculo, oscurecido: lo de dentro es el logo.
                        Rectangle()
                            .fill(Color.black.opacity(0.45))
                            .mask {
                                Rectangle()
                                    .overlay(Circle().blendMode(.destinationOut))
                                    .compositingGroup()
                            }
                            .allowsHitTesting(false)
                        Circle()
                            .strokeBorder(Color.white.opacity(0.9), lineWidth: 1.5)
                            .allowsHitTesting(false)
                    }
                    .frame(width: lado, height: lado)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
            .contentShape(Rectangle())
            .gesture(arrastrar.simultaneously(with: pellizcar))
            .frame(maxWidth: .infinity)
            .accessibilityElement()
            .accessibilityLabel(PagoLogoPropioText.adjustArea)
            .accessibilityValue(porcentaje)
            .accessibilityAdjustableAction { direccion in
                switch direccion {
                case .increment: cambiarZoom(ajuste.zoom + 0.25)
                case .decrement: cambiarZoom(ajuste.zoom - 0.25)
                @unknown default: break
                }
            }
            .accessibilityAction(named: PagoLogoPropioText.moveUp) { mover(0, -Self.pasoAccesible) }
            .accessibilityAction(named: PagoLogoPropioText.moveDown) { mover(0, Self.pasoAccesible) }
            .accessibilityAction(named: PagoLogoPropioText.moveLeft) { mover(-Self.pasoAccesible, 0) }
            .accessibilityAction(named: PagoLogoPropioText.moveRight) { mover(Self.pasoAccesible, 0) }
            .accessibilityIdentifier("logo_photo_adjust_area")
    }

    private var arrastrar: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { valor in
                let paso = CGSize(width: valor.translation.width - ultimoTraslado.width,
                                  height: valor.translation.height - ultimoTraslado.height)
                ultimoTraslado = valor.translation
                ajuste = ajuste.moviendo(paso, circulo: lado, foto: foto.tamano)
            }
            .onEnded { _ in ultimoTraslado = .zero }
    }

    private var pellizcar: some Gesture {
        MagnifyGesture()
            .onChanged { valor in
                guard ultimoAumento > 0 else { return }
                let paso = valor.magnification / ultimoAumento
                ultimoAumento = valor.magnification
                cambiarZoom(ajuste.zoom * paso)
            }
            .onEnded { _ in ultimoAumento = 1 }
    }

    private var porcentaje: String {
        Double(ajuste.zoom).formatted(.percent.precision(.fractionLength(0)))
    }

    // MARK: - Tamaño

    private var zoomSlider: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "minus.magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Slider(
                value: $zoomDelDeslizador,
                in: PagoLogoPropioAjuste.zoomMinimo...PagoLogoPropioAjuste.zoomMaximo
            ) {
                Text(PagoLogoPropioText.size)
            }
            .onChange(of: zoomDelDeslizador) { _, nuevo in
                if abs(nuevo - ajuste.zoom) > 0.001 { cambiarZoom(nuevo) }
            }
            .accessibilityValue(porcentaje)
            .accessibilityIdentifier("logo_photo_adjust_zoom")
            Image(systemName: "plus.magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: 360)
    }

    // MARK: - Vista previa

    /// Cómo queda en la lista de pagos: el logo redondo junto al nombre del pago.
    private var vistaPrevia: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(PagoLogoPropioText.preview)
                .font(DS.Typography.subheadlineEmphasized)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: DS.Spacing.md) {
                PagoLogoPropioRecorteVista(foto: foto, ajuste: ajuste, lado: ladoVistaPrevia)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(Color(.separator), lineWidth: 0.5))
                Text(verbatim: nombreDelPago.isEmpty ? PagoLogoPropioText.yourPhoto : nombreDelPago)
                    .font(DS.Typography.body)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: DS.Spacing.sm)
            }
            .padding(DS.Spacing.md)
            .background(theme.card, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("logo_photo_adjust_preview")
        }
        .frame(maxWidth: 360, alignment: .leading)
    }

    // MARK: - Acciones

    private func cambiarZoom(_ nuevo: CGFloat) {
        ajuste = ajuste.conZoom(nuevo, foto: foto.tamano)
        if abs(zoomDelDeslizador - ajuste.zoom) > 0.001 { zoomDelDeslizador = ajuste.zoom }
    }

    private func mover(_ x: CGFloat, _ y: CGFloat) {
        guard lado > 0 else { return }
        ajuste = ajuste.moviendo(CGSize(width: x * lado, height: y * lado), circulo: lado, foto: foto.tamano)
    }

    /// Recorta fuera del hilo principal y entrega la foto. Si no se pudo, «Cancelar» con aviso lo decide el selector.
    private func usar() {
        guard !guardando else { return }
        guardando = true
        let imagen = foto.imagen
        let elegido = ajuste
        Task {
            let datos = await Self.recortar(imagen, elegido)
            guard let datos else {
                guardando = false
                DS.Haptic.error()
                return
            }
            DS.Haptic.success()
            alTerminar(.usar(datos))
        }
    }

    @concurrent
    private static func recortar(_ imagen: UIImage, _ ajuste: PagoLogoPropioAjuste) async -> Data? {
        PagoLogoPropioFoto.datosParaGuardar(imagen: imagen, ajuste: ajuste)
    }
}
