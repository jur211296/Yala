//
//  Avisos24AprobarVista.swift
//  Yala · YalaNotificacionAprobar
//
//  La vista ampliada del aviso del pago automático (2.4, parte 2, propuesta B1): el monto, el comercio, las 3 cuentas y
//  las 3 subcategorías más usadas en chips (lo sugerido ya elegido) y «Otra…», que abre Yala. Los botones «Aprobar» y
//  «Cambiar en Yala» son los del sistema, bajo la vista: son los únicos que piden Face ID con el teléfono bloqueado y
//  despiertan Yala sin abrirla.
//
//  La compilan la extensión (`YalaNotificacionAprobar`) y la app, que la enseña en una vitrina de pruebas: XCUITest no
//  puede tocar una notificación del sistema. Los chips copian `SelectionChip` (cápsula, icono y nombre; lo elegido,
//  relleno de su color con texto blanco; lo demás, la superficie blanca con su contorno) sin depender de su tema: la
//  extensión no ve el tema de la app, así que usa los tokens del tema de fábrica.
//

import Observation
import SwiftUI
import UIKit

// MARK: - Modelo

@MainActor
@Observable
final class Avisos24AprobarModelo {
    let ficha: Avisos24AprobarFicha
    var vista: Avisos24AprobarLogica.Vista
    private(set) var cuentaID: String?
    private(set) var subcategoriaID: String?
    /// «Otra…»: abrir Yala en el borrador. Lo pone quien enseña la vista (la extensión, la vitrina).
    @ObservationIgnored var alPedirOtra: (Avisos24AprobarDecision) -> Void = { _ in }

    init(ficha: Avisos24AprobarFicha, resueltos: Set<String>) {
        self.ficha = ficha
        vista = Avisos24AprobarLogica.vistaInicial(ficha: ficha, resueltos: resueltos)
        cuentaID = ficha.cuentaSugerida
        subcategoriaID = ficha.subcategoriaSugerida
    }

    var puedeAprobar: Bool {
        Avisos24AprobarLogica.puedeAprobar(vista: vista, cuentaID: cuentaID, subcategoriaID: subcategoriaID)
    }

    func elegirCuenta(_ id: String) { cuentaID = id }
    func elegirSubcategoria(_ id: String) { subcategoriaID = id }

    func decision(_ accion: Avisos24AprobarDecision.Accion) -> Avisos24AprobarDecision {
        Avisos24AprobarDecision(clave: ficha.clave, cuentaID: cuentaID, subcategoriaID: subcategoriaID, accion: accion)
    }

    func pedirOtra() { alPedirOtra(decision(.abrir)) }

    /// Los botones del sistema que tocan a la vista de ahora.
    var botones: [Avisos24AprobarBoton] { Avisos24AprobarBoton.lista(vista: vista, ficha: ficha) }
}

/// Un botón del sistema bajo la vista, descrito sin `UserNotifications` para que la vitrina lo dibuje igual.
nonisolated struct Avisos24AprobarBoton: Equatable, Identifiable, Sendable {
    nonisolated enum Tipo: Equatable, Sendable {
        /// Pide Face ID con el teléfono bloqueado y despierta Yala sin abrirla.
        case autenticado
        /// Despierta Yala sin abrirla.
        case enSegundoPlano
        /// Abre Yala.
        case abreYala
    }

    var id: String
    var titulo: String
    var icono: String
    var tipo: Tipo

    static func lista(vista: Avisos24AprobarLogica.Vista, ficha: Avisos24AprobarFicha) -> [Avisos24AprobarBoton] {
        let t = ficha.textos
        switch vista {
        case .elegir:
            return [
                .init(id: Avisos24AprobarBotones.aprobar, titulo: t.aprobar, icono: "checkmark", tipo: .autenticado),
                .init(id: Avisos24AprobarBotones.recordar, titulo: t.recordar, icono: "clock", tipo: .enSegundoPlano),
                .init(id: Avisos24AprobarBotones.cambiar, titulo: t.cambiarEnYala, icono: "chevron.right", tipo: .abreYala),
            ].filter { $0.id != Avisos24AprobarBotones.recordar || !ficha.clave.hasPrefix(Avisos24AprobarFicha.prefijoCorreo) }
        case .incompleto:
            return [.init(id: Avisos24AprobarBotones.completar, titulo: t.completarEnYala, icono: "chevron.right",
                          tipo: .abreYala)]
        case .noGuardado:
            return [.init(id: Avisos24AprobarBotones.abrirParaTerminar, titulo: t.abrirParaTerminar,
                          icono: "chevron.right", tipo: .abreYala)]
        case .resuelto:
            return [.init(id: Avisos24AprobarBotones.abrirYala, titulo: t.abrirYala, icono: "chevron.right",
                          tipo: .abreYala)]
        }
    }

    /// Qué deja en la cola cada botón. «Recordar» no deja nada: lo resuelve la app con el aviso tal cual.
    static func accion(paraBoton id: String, vista: Avisos24AprobarLogica.Vista, puedeAprobar: Bool)
        -> Avisos24AprobarDecision.Accion?
    {
        switch id {
        case Avisos24AprobarBotones.aprobar: return vista == .elegir && puedeAprobar ? .aprobar : nil
        case Avisos24AprobarBotones.cambiar: return vista == .elegir ? .abrir : nil
        default: return nil
        }
    }
}

// MARK: - Vista

struct Avisos24AprobarVista: View {
    @Bindable var modelo: Avisos24AprobarModelo

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            cabecera
            switch modelo.vista {
            case .elegir:
                fila(titulo: modelo.ficha.textos.cuenta, opciones: modelo.ficha.cuentas, elegida: modelo.cuentaID,
                     otraVoz: modelo.ficha.textos.voOtraCuenta, id: "cuenta") { modelo.elegirCuenta($0) }
                fila(titulo: modelo.ficha.textos.subcategoria, opciones: modelo.ficha.subcategorias,
                     elegida: modelo.subcategoriaID, otraVoz: modelo.ficha.textos.voOtraSubcategoria,
                     id: "subcategoria") { modelo.elegirSubcategoria($0) }
            case .incompleto:
                Label(modelo.ficha.textos.motivo, systemImage: "info.circle")
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("avisos24_aprobar_motivo")
            case .noGuardado:
                estado(icono: "exclamationmark.triangle.fill", color: DS.Semantic.warningForeground,
                       fondo: DS.Semantic.warningBackground, titulo: modelo.ficha.textos.noGuardadoTitulo,
                       detalle: modelo.ficha.textos.noGuardadoDetalle, id: "avisos24_aprobar_no_guardado")
            case .resuelto:
                estado(icono: "checkmark.circle.fill", color: DS.Semantic.successForeground,
                       fondo: DS.Semantic.successBackground, titulo: modelo.ficha.textos.resueltoTitulo,
                       detalle: modelo.ficha.textos.resueltoDetalle, id: "avisos24_aprobar_resuelto")
            }
        }
        .padding(DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var cabecera: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(modelo.ficha.textos.encabezado)
                .font(DS.Typography.labelSmall)
                .foregroundStyle(.secondary)
            Text(modelo.ficha.monto)
                .font(DS.Typography.amountLarge)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            Text(modelo.ficha.textos.comercioYFecha)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("avisos24_aprobar_cabecera")
    }

    private func fila(titulo: String, opciones: [Avisos24AprobarOpcion], elegida: String?, otraVoz: String,
                      id: String, elegir: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(titulo)
                .font(DS.Typography.labelSmall)
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            Avisos24FilaDeChips(espacio: DS.Spacing.sm) {
                ForEach(Array(opciones.enumerated()), id: \.element.id) { indice, opcion in
                    Avisos24ChipOpcion(opcion: opcion, elegida: opcion.id == elegida,
                                       voSeleccionada: modelo.ficha.textos.voSeleccionada) {
                        elegir(opcion.id)
                    }
                    .accessibilityIdentifier("avisos24_aprobar_\(id)_\(indice)")
                }
                Avisos24ChipOtra(texto: modelo.ficha.textos.otra, voz: otraVoz) { modelo.pedirOtra() }
                    .accessibilityIdentifier("avisos24_aprobar_otra_\(id)")
            }
        }
    }

    private func estado(icono: String, color: Color, fondo: Color, titulo: String, detalle: String,
                        id: String) -> some View {
        HStack(alignment: .top, spacing: DS.Spacing.md) {
            Image(systemName: icono)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(color)
                .frame(width: 32, height: 32)
                .background(Circle().fill(fondo))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(titulo)
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.primary)
                Text(detalle)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }
}

// MARK: - Chips

/// La superficie de un chip sin elegir: blanca con contorno finísimo y sombra suave en claro (`surfaceEdge` del tema de
/// fábrica), la tarjeta oscura con su borde en oscuro.
private struct Avisos24SuperficieChip: ViewModifier {
    @Environment(\.colorScheme) private var esquema
    @Environment(\.colorSchemeContrast) private var contraste

    func body(content: Content) -> some View {
        let claro = esquema == .light
        let alto = contraste == .increased
        content
            .background(Capsule().fill(claro ? Color.white : Color(hex: "#1C1C1E")))
            .overlay(
                Capsule().stroke(
                    claro ? Color.black.opacity(alto ? 0.4 : 0.16) : Color.white.opacity(alto ? 0.3 : 0.08),
                    lineWidth: 0.5)
            )
            .shadow(color: claro ? Color.black.opacity(alto ? 0.08 : 0.06) : .clear, radius: 6, y: 2)
    }
}

private struct Avisos24ChipOpcion: View {
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @Environment(\.dynamicTypeSize) private var tamanoDeLetra
    let opcion: Avisos24AprobarOpcion
    let elegida: Bool
    let voSeleccionada: String
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: opcion.icono)
                    .font(DS.Typography.labelSmall)
                    .symbolEffect(.bounce, value: reducirMovimiento ? false : elegida)
                Text(opcion.nombre)
                    .font(DS.Typography.label)
                    .lineLimit(tamanoDeLetra.isAccessibilitySize ? 3 : 1)
                    .multilineTextAlignment(.leading)
            }
            .foregroundStyle(elegida ? Color.white : Color.secondary)
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.sm)
            .frame(minHeight: 36)
            .modifier(Avisos24RellenoChip(elegida: elegida, relleno: Color(hex: opcion.rellenoHex)))
            // El área de toque llega a 44 pt sin que el chip se vea más alto.
            .padding(.vertical, DS.Spacing.xs)
            .contentShape(Rectangle())
            .animation(reducirMovimiento ? .easeInOut(duration: DS.Animation.fast)
                                         : .spring(response: 0.3, dampingFraction: 0.7), value: elegida)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(opcion.etiquetaVoz)
        .accessibilityValue(elegida ? voSeleccionada : "")
    }
}

private struct Avisos24RellenoChip: ViewModifier {
    let elegida: Bool
    let relleno: Color

    func body(content: Content) -> some View {
        if elegida {
            content.background(Capsule().fill(relleno))
        } else {
            content.modifier(Avisos24SuperficieChip())
        }
    }
}

private struct Avisos24ChipOtra: View {
    @Environment(\.dynamicTypeSize) private var tamanoDeLetra
    let texto: String
    let voz: String
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            HStack(spacing: DS.Spacing.xs) {
                Text(texto)
                    .font(DS.Typography.label)
                    .lineLimit(tamanoDeLetra.isAccessibilitySize ? 2 : 1)
                Image(systemName: "chevron.right")
                    .font(DS.Typography.labelSmall)
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.sm)
            .frame(minHeight: 36)
            .modifier(Avisos24SuperficieChip())
            .padding(.vertical, DS.Spacing.xs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(voz)
    }
}

/// Los chips en filas que se parten: cada uno con su ancho, y a la línea siguiente cuando no cabe. Un chip más ancho que
/// la fila (letra muy grande) ocupa la fila entera y su texto se parte dentro.
struct Avisos24FilaDeChips: Layout {
    var espacio: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ancho = proposal.width ?? .infinity
        return posiciones(subviews: subviews, ancho: ancho).tamano
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let resultado = posiciones(subviews: subviews, ancho: bounds.width)
        for (indice, subvista) in subviews.enumerated() {
            let marco = resultado.marcos[indice]
            subvista.place(at: CGPoint(x: bounds.minX + marco.minX, y: bounds.minY + marco.minY), anchor: .topLeading,
                           proposal: ProposedViewSize(width: marco.width, height: marco.height))
        }
    }

    private func posiciones(subviews: Subviews, ancho: CGFloat) -> (marcos: [CGRect], tamano: CGSize) {
        var marcos: [CGRect] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var altoDeFila: CGFloat = 0
        var anchoMaximo: CGFloat = 0
        for subvista in subviews {
            var tamano = subvista.sizeThatFits(ProposedViewSize(width: nil, height: nil))
            if tamano.width > ancho {
                tamano = subvista.sizeThatFits(ProposedViewSize(width: ancho, height: nil))
                tamano.width = min(tamano.width, ancho)
            }
            if x > 0, x + tamano.width > ancho {
                x = 0
                y += altoDeFila
                altoDeFila = 0
            }
            marcos.append(CGRect(origin: CGPoint(x: x, y: y), size: tamano))
            x += tamano.width + espacio
            altoDeFila = max(altoDeFila, tamano.height)
            anchoMaximo = max(anchoMaximo, x - espacio)
        }
        return (marcos, CGSize(width: anchoMaximo, height: y + altoDeFila))
    }
}
