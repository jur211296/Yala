//
//  ConciliadorMismoGastoView.swift
//  Yala
//
//  «¿Son el mismo gasto?» en el resultado del conciliador (opción B, elegida por Jürgen el 23-dic-2026): una sola tarjeta
//  con el cobro del banco y el registro de Yala lado a lado, el motivo y dos respuestas. Al contestar pasa al siguiente par
//  y se puede deshacer; al terminar queda una línea con lo contestado. Va antes de lo que falta, y ocupa lo mismo con un par
//  que con ocho. Maqueta: docs/propuestas/2026-12-22-conciliacion-ia-parejas/. Los botones, como los de «¿Es el mismo
//  gasto?» de la Bandeja.
//

import SwiftUI

struct ConciliadorMismoGastoView: View {
    let pares: [ConciliadorMotor.ParPosible]
    let preguntas: ConciliadorModelo.Preguntas
    let moneda: String
    let categoria: (ConciliadorMotor.RegistroYala) -> String?
    let alResponder: (ConciliadorMotor.Pregunta, ConciliadorMotor.Respuesta) -> Void
    let alDeshacer: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences

    private var apilado: Bool { dynamicTypeSize.isAccessibilitySize }
    private typealias Texto = L10n.ConciliadorTarjeta

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            if let par = pares.first {
                cabecera(par)
                tarjeta(par)
                    .id(par.id)
                    .transition(.stateSwap)
            } else {
                resumen
                    .transition(.stateSwap)
            }
        }
        .dsAnimation(DS.Animation.appear, value: preguntas.contestadas, reduceMotion: reduceMotion)
    }

    // MARK: - La pregunta

    private func cabecera(_ par: ConciliadorMotor.ParPosible) -> some View {
        AdaptiveRowStack {
            Text(par.banco.monto > 0 ? Texto.mismoIngreso : Texto.mismoGasto)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.thSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("conciliador_same_title")
        } trailing: {
            HStack(spacing: DS.Spacing.sm) {
                if preguntas.contestadas > 0 { deshacer }
                if preguntas.total > 1 {
                    Text(Texto.mismoCuenta(preguntas.contestadas + 1, de: preguntas.total))
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thSecondaryText)
                        .accessibilityIdentifier("conciliador_same_count")
                }
            }
        }
    }

    private func tarjeta(_ par: ConciliadorMotor.ParPosible) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            if preguntas.total > 1 { tramos }
            comparacion(par)
            Label {
                Text(motivo(par))
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "sparkles").foregroundStyle(.thAccentText)
            }
            .font(DS.Typography.caption)
            .accessibilityIdentifier("conciliador_same_reason")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.Spacing.sm) { botones(par, enFila: true) }
                VStack(spacing: DS.Spacing.sm) { botones(par, enFila: false) }
            }
        }
        .padding(DS.Card.paddingCompact)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("conciliador_same_card")
    }

    private var tramos: some View {
        HStack(spacing: DS.Spacing.xs) {
            ForEach(0..<preguntas.total, id: \.self) { indice in
                Capsule()
                    .fill(theme.accent.opacity(indice <= preguntas.contestadas ? 1 : 0.2))
                    .frame(height: 4)
            }
        }
        .accessibilityHidden(true)
    }

    /// Lado a lado; uno sobre otro con texto de accesibilidad.
    @ViewBuilder
    private func comparacion(_ par: ConciliadorMotor.ParPosible) -> some View {
        let varia = par.motivo.deMas != 0
        let banco = lado(Texto.mismoEnElBanco, nombre: par.banco.crudo, detalle: ConciliadorTexto.dia(par.banco.fecha),
                         monto: par.banco.monto, varia: varia)
        let yala = lado(Texto.mismoEnYala, nombre: par.yala.nombre, detalle: detalleYala(par),
                        monto: par.yala.monto, varia: varia)
        if apilado {
            banco
            Divider()
            yala
        } else {
            HStack(alignment: .top, spacing: DS.Spacing.xxxl) {
                banco
                yala
            }
            .fixedSize(horizontal: false, vertical: true)
            .overlay { nudo(varia: varia) }
        }
    }

    private func detalleYala(_ par: ConciliadorMotor.ParPosible) -> String {
        let dia = ConciliadorTexto.dia(par.yala.fecha)
        // Un registro sin nota se llama como su categoría: no se repite.
        guard let categoria = categoria(par.yala), categoria != par.yala.nombre else { return dia }
        return "\(dia) · \(categoria)"
    }

    private func lado(_ rotulo: String, nombre: String, detalle: String, monto: Double, varia: Bool) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(rotulo)
                .font(DS.Typography.caption)
                .foregroundStyle(.thSecondaryText)
            Text(nombre)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.thPrimaryText)
                .lineLimit(apilado ? nil : 3)
                .fixedSize(horizontal: false, vertical: true)
            Text(detalle)
                .font(DS.Typography.caption)
                .foregroundStyle(.thSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
            if !apilado { Spacer(minLength: DS.Spacing.xs) }
            AmountText(value: monto, currencyCode: moneda,
                       tint: varia ? .color(Color.conciliadorAmbarTexto) : .primary, forceSign: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func nudo(varia: Bool) -> some View {
        ZStack {
            // Vertical a mano: un `Divider` en un `ZStack` sale horizontal y cruza los nombres.
            Rectangle()
                .fill(theme.primaryText.opacity(0.12))
                .frame(width: 0.5)
            Image(systemName: varia ? "plusminus.circle.fill" : "equal.circle.fill")
                .font(DS.Typography.body)
                .foregroundStyle(.thAccentText)
                .padding(DS.Spacing.xxs)
                .background(.thCard, in: Circle())
        }
        .accessibilityHidden(true)
    }

    // MARK: - El motivo

    private func motivo(_ par: ConciliadorMotor.ParPosible) -> String {
        let m = par.motivo
        guard m.deMas != 0 else {
            let porque = m.intermediario ? Texto.mismoPorIntermediario : Texto.mismoPorDias(max(m.dias, 0))
            // El «Sí» cambia un registro de la persona: se dice antes de que conteste.
            return par.deshaceAjuste ? "\(porque) \(Texto.mismoDeshaceAjuste)" : porque
        }
        let diferencia = dinero(abs(m.deMas))
        let porque: String
        if m.porTipoDeCambio {
            porque = Texto.mismoPorTipoDeCambio(diferencia)
        } else if par.banco.monto > 0 {
            porque = Texto.mismoVaria(diferencia)
        } else {
            porque = Texto.mismoPorMonto(diferencia, deMas: m.deMas > 0, otroNombre: m.otroNombre)
        }
        return "\(porque) \(Texto.mismoQuedaEn(dinero(abs(par.banco.monto))))"
    }

    private func dinero(_ valor: Double) -> String { appPreferences.currency(valor, currencyCode: moneda) }

    // MARK: - Las respuestas

    @ViewBuilder
    private func botones(_ par: ConciliadorMotor.ParPosible, enFila: Bool) -> some View {
        boton(Texto.mismoSi, relleno: theme.accent, tinta: theme.onAccent, enFila: enFila) {
            alResponder(par.id, .esElMismo)
        }
        .accessibilityHint(Texto.mismoSiPista)
        .accessibilityIdentifier("conciliador_same_yes")
        boton(Texto.mismoNo, relleno: theme.accent.opacity(0.12), tinta: theme.accentText, enFila: enFila) {
            alResponder(par.id, .aparte)
        }
        .accessibilityHint(Texto.mismoNoPista)
        .accessibilityIdentifier("conciliador_same_no")
    }

    private func boton(_ titulo: String, relleno: Color, tinta: Color, enFila: Bool,
                       accion: @escaping () -> Void) -> some View {
        Button {
            DS.Haptic.selection()
            accion()
        } label: {
            Text(titulo)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(tinta)
                .multilineTextAlignment(.center)
                .lineLimit(enFila ? 1 : nil)
                .padding(.horizontal, DS.Spacing.sm)
                .padding(.vertical, DS.Spacing.md)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(relleno))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var deshacer: some View {
        Button(L10n.UXL19.undo) {
            DS.Haptic.selection()
            alDeshacer()
        }
        .font(DS.Typography.subheadline)
        .foregroundStyle(.thAccentText)
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .accessibilityIdentifier("conciliador_same_undo")
    }

    /// Todo contestado: «2 eran el mismo gasto · 1 se agrega aparte».
    private var resumen: some View {
        AdaptiveRowStack(spacing: DS.Spacing.sm) {
            Label {
                Text(Texto.mismoResumen(iguales: preguntas.iguales, aparte: preguntas.aparte))
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.incomeAmount)
            }
            .font(DS.Typography.subheadline)
            .accessibilityIdentifier("conciliador_same_done")
        } trailing: {
            deshacer
        }
        .padding(DS.Card.paddingCompact)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
    }
}

/// El permiso de IA del conciliador, solo con los datos en iCloud privado (`ConciliadorIAServicio.permiso`).
struct ConciliadorPermisoIA: ViewModifier {
    @Bindable var modelo: ConciliadorModelo

    func body(content: Content) -> some View {
        content.alert(L10n.ConciliadorTarjeta.permisoTitulo, isPresented: $modelo.pidePermisoIA) {
            Button(L10n.ConciliadorTarjeta.permisoSi) { Task { await modelo.contestarPermisoIA(true) } }
                .accessibilityIdentifier("conciliador_ai_allow")
            Button(L10n.ConciliadorTarjeta.permisoNo, role: .cancel) { Task { await modelo.contestarPermisoIA(false) } }
                .accessibilityIdentifier("conciliador_ai_not_now")
        } message: {
            Text(L10n.ConciliadorTarjeta.permisoTexto)
        }
    }
}
