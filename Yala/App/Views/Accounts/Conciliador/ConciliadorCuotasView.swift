//
//  ConciliadorCuotasView.swift
//  Yala
//
//  Las compras en cuotas del estado de cuenta en el resultado del conciliador (opción B, elegida por Jürgen el 23-dic-2026):
//  una tarjeta por compra, con el avance, la cuota de este mes y su interés, y la elección ahí mismo. Dos secciones:
//  - las que faltan: «Compra completa» (elegida) o «Solo esta cuota»;
//  - las que Yala ya tiene como un solo gasto: «Pasarla a cuotas» o «Dejarla como está». Si el banco no dice el total,
//    pregunta y no viene nada elegido.
//  Maqueta: docs/propuestas/2026-12-23-conciliacion-cuotas/. Lo elegido vive en el modelo.
//

import SwiftUI

struct ConciliadorCuotasView: View {
    let modelo: ConciliadorModelo
    let linea: ConciliadorTarjeta.ResultadoLinea
    let alEditar: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences

    private typealias Texto = L10n.ConciliadorTarjeta
    private var apilado: Bool { dynamicTypeSize.isAccessibilitySize }
    private var moneda: String { linea.linea.moneda }
    private var faltan: [ConciliadorMotor.FilaBanco] { linea.resultado.faltan.filter { linea.resultado.propuestas[$0.id] != nil } }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            if !linea.resultado.convertibles.isEmpty {
                seccion(Texto.yaSonGasto, cuantas: linea.resultado.convertibles.count) {
                    ForEach(linea.resultado.convertibles, id: \.banco.id) { tarjetaDelGasto($0) }
                }
            }
            ForEach(modelo.separadas(en: linea.linea.id), id: \.banco.id) { par in
                AdaptiveRowStack(spacing: DS.Spacing.sm) {
                    Text(Texto.noEraTuGasto(par.yala.nombre))
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                } trailing: {
                    Button(L10n.UXL19.undo) {
                        DS.Haptic.selection()
                        modelo.deshacerSeparar(par.banco.id)
                    }
                    .foregroundStyle(.thAccentText)
                    .buttonStyle(.plain)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("conciliador_own_undo_\(par.banco.id)")
                }
                .font(DS.Typography.subheadline)
            }
            if !faltan.isEmpty {
                seccion(Texto.comprasQueFaltan, cuantas: faltan.count) {
                    ForEach(faltan) { fila in
                        if let compra = linea.resultado.propuestas[fila.id] { tarjetaQueFalta(fila, compra) }
                    }
                }
            }
        }
        .dsAnimation(DS.Animation.appear, value: linea.resultado.convertibles.map(\.banco.id), reduceMotion: reduceMotion)
    }

    private func seccion<Contenido: View>(_ titulo: String, cuantas: Int,
                                          @ViewBuilder contenido: () -> Contenido) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            AdaptiveRowStack {
                Text(titulo)
                    .font(DS.Typography.subheadlineEmphasized)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            } trailing: {
                Text(cuantas, format: .number)
                    .font(DS.Typography.subheadline)
            }
            .foregroundStyle(.thSecondaryText)
            contenido()
        }
    }

    // MARK: - La compra que falta

    private func tarjetaQueFalta(_ fila: ConciliadorMotor.FilaBanco,
                                 _ compra: ConciliadorTarjeta.CompraPropuesta) -> some View {
        let completa = modelo.comprasCompletas.contains(fila.id)
        let marcada = modelo.marcadas.contains(fila.id)
        let borrador = modelo.borrador(fila)
        let nombre = borrador?.note.isEmpty == false ? (borrador?.note ?? fila.nombre) : fila.nombre
        let sinCategoria = borrador?.subcategory == nil
        let cuando = completa
            ? (compra.fechaAproximada ? Texto.compraHacia(Self.fecha(compra.fecha)) : Texto.compraDel(Self.fecha(compra.fecha)))
            : ConciliadorTexto.dia(fila.fecha)
        return tarjeta {
            Button {
                if marcada { modelo.marcadas.remove(fila.id) } else { modelo.marcadas.insert(fila.id) }
            } label: {
                Image(systemName: marcada ? "checkmark.circle.fill" : "circle")
                    .font(DS.Typography.title3)
                    .foregroundStyle(marcada ? Color.accentColor : Color.secondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(ConciliadorTexto.marcar(nombre))
            .accessibilityAddTraits(marcada ? .isSelected : [])
            .accessibilityIdentifier("conciliador_mark_\(fila.id)")
            .sensoryFeedback(.selection, trigger: marcada)
        } cabecera: {
            Button { alEditar(fila.id) } label: {
                cabecera(nombre, detalle: "\(cuando) · \(sinCategoria ? ConciliadorTexto.eligeCategoria : borrador?.subcategory?.name ?? "")",
                         avisa: sinCategoria && marcada, monto: completa ? -compra.monto : fila.monto,
                         aproximado: completa && compra.montoAproximado)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("conciliador_row_\(fila.id)")
        } detalle: {
            avance(compra)
            if let interes = interes(compra) { nota(interes) }
            if let aviso = aviso(compra, completa: completa) {
                Label(aviso, systemImage: "exclamationmark.circle")
                    .font(DS.Typography.caption)
                    .foregroundStyle(Color.conciliadorAmbarTexto)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("conciliador_purchase_warning_\(fila.id)")
            }
        } eleccion: {
            ConciliadorEleccion(
                rotulo: nombre,
                opciones: [.init(id: "conciliador_purchase_whole_\(fila.id)", texto: Texto.compraCompleta, elegida: completa),
                           .init(id: "conciliador_purchase_single_\(fila.id)", texto: Texto.soloEstaCuota, elegida: !completa)],
                alElegir: { modelo.elegirCompra(fila.id, completa: $0 == 0) })
        }
        .accessibilityIdentifier("conciliador_purchase_\(fila.id)")
    }

    private func interes(_ compra: ConciliadorTarjeta.CompraPropuesta) -> String? {
        if let interes = compra.interesDelMes { return Texto.incluyeInteres(dinero(interes)) }
        return compra.montoAproximado || compra.tea > 0 ? nil : Texto.sinIntereses
    }

    private func aviso(_ compra: ConciliadorTarjeta.CompraPropuesta, completa: Bool) -> String? {
        switch compra.aviso {
        case .cuotasComoGastos(let cuantas): Texto.avisoCuotasSueltas(cuantas)
        case .antesDelSaldo: Texto.avisoAntesDelSaldo
        case .registroParecido: Texto.avisoRegistroParecido
        case nil: completa && compra.montoAproximado ? Texto.avisoSinTotal : nil
        }
    }

    // MARK: - El gasto que ya está

    private func tarjetaDelGasto(_ par: ConciliadorMotor.Convertible) -> some View {
        let id = par.banco.id
        let pasa = modelo.convertidos.contains(id)
        let pregunta = !par.segura && !modelo.reconocidas.contains(id)
        let conInteres = par.compra.tea > 0
        let porque = pregunta ? Texto.esEstaCompra
            : pasa ? (conInteres ? Texto.mismoGastoConInteres : Texto.mismoGastoEnCuotas) : Texto.sigueComoGasto
        let detalle = [Texto.tuGastoDel(Self.fecha(par.yala.fecha)), modelo.categoria(de: par.yala)]
            .compactMap { $0 }.joined(separator: " · ")
        return tarjeta {
            Image(systemName: "creditcard.fill")
                .font(DS.Typography.body)
                .foregroundStyle(.thAccentText)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityHidden(true)
        } cabecera: {
            cabecera(par.yala.nombre, detalle: detalle, avisa: false, monto: par.yala.monto, aproximado: false)
                .accessibilityElement(children: .combine)
        } detalle: {
            avance(par.compra)
            nota(porque, avisa: pregunta)
                .accessibilityIdentifier("conciliador_own_reason_\(id)")
        } eleccion: {
            ConciliadorEleccion(
                rotulo: par.yala.nombre,
                opciones: pregunta
                    ? [.init(id: "conciliador_own_convert_\(id)", texto: Texto.siPasarla, elegida: false),
                       .init(id: "conciliador_own_other_\(id)", texto: Texto.noEsEsta, elegida: false)]
                    : [.init(id: "conciliador_own_convert_\(id)", texto: Texto.pasarla, elegida: pasa),
                       .init(id: "conciliador_own_keep_\(id)", texto: Texto.dejarla, elegida: !pasa)],
                alElegir: { indice in
                    if pregunta, indice == 1 { modelo.separar(id) } else { modelo.convertir(id, indice == 0) }
                })
        }
        .accessibilityIdentifier("conciliador_own_\(id)")
    }

    // MARK: - Las piezas de la tarjeta

    private func tarjeta<Icono: View, Cabecera: View, Detalle: View, Eleccion: View>(
        @ViewBuilder icono: () -> Icono, @ViewBuilder cabecera: () -> Cabecera, @ViewBuilder detalle: () -> Detalle,
        @ViewBuilder eleccion: () -> Eleccion
    ) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(alignment: apilado ? .top : .center, spacing: DS.Spacing.md) {
                icono()
                cabecera()
            }
            // Bajo el nombre; con texto de accesibilidad, a todo el ancho.
            VStack(alignment: .leading, spacing: DS.Spacing.sm) { detalle() }
                .padding(.leading, apilado ? DS.Spacing.sm : 44 + DS.Spacing.md)
            eleccion()
                .padding(.leading, DS.Spacing.xs)
        }
        .padding(.vertical, DS.Spacing.sm)
        .padding(.leading, DS.Spacing.sm)
        .padding(.trailing, DS.Spacing.md)
        .padding(.bottom, DS.Spacing.xs)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private func cabecera(_ nombre: String, detalle: String, avisa: Bool, monto: Double, aproximado: Bool) -> some View {
        AdaptiveRowStack(spacing: DS.Spacing.md) {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(nombre)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thPrimaryText)
                    .lineLimit(apilado ? nil : 2)
                Text(detalle)
                    .font(DS.Typography.caption)
                    .foregroundStyle(avisa ? AnyShapeStyle(Color.conciliadorAmbarTexto) : AnyShapeStyle(ThemeColor.thSecondaryText))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
        } trailing: {
            AmountText(value: monto, currencyCode: moneda, tint: .primary, forceSign: true, isEstimate: aproximado)
        }
        .contentShape(Rectangle())
    }

    /// El avance: un tramo por cuota (una barra seguida si son muchas), «Cuota 3 de 12» y lo que se cobra este mes.
    private func avance(_ compra: ConciliadorTarjeta.CompraPropuesta) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            HStack(spacing: compra.cuotas > 24 ? 0 : 3) {
                ForEach(0..<compra.cuotas, id: \.self) { indice in
                    RoundedRectangle(cornerRadius: compra.cuotas > 24 ? 0 : 3)
                        .fill(theme.accent.opacity(indice < compra.numero ? 1 : 0.18))
                        .frame(height: 5)
                }
            }
            .clipShape(Capsule())
            .accessibilityHidden(true)
            AdaptiveRowStack {
                Text(Texto.cuotaDe(compra.numero, de: compra.cuotas))
                    .foregroundStyle(.thPrimaryText)
            } trailing: {
                Text(Texto.esteMes(dinero(compra.cuotaDelMes)))
                    .foregroundStyle(.thSecondaryText)
            }
            .font(DS.Typography.caption)
            .accessibilityElement(children: .combine)
        }
    }

    private func nota(_ texto: String, avisa: Bool = false) -> some View {
        Text(texto)
            .font(DS.Typography.caption)
            .foregroundStyle(avisa ? AnyShapeStyle(Color.conciliadorAmbarTexto) : AnyShapeStyle(ThemeColor.thSecondaryText))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func dinero(_ valor: Double) -> String { appPreferences.currency(valor, currencyCode: moneda) }

    /// «14 sep»; con el año si no es el de hoy.
    static func fecha(_ fecha: Date, ahora: Date = .now, locale: Locale = LanguageManager.resolved.locale) -> String {
        let formato = DateFormatter()
        formato.locale = locale
        let mismoAnio = Calendar.current.isDate(fecha, equalTo: ahora, toGranularity: .year)
        formato.setLocalizedDateFormatFromTemplate(mismoAnio ? "dMMM" : "dMMMy")
        return formato.string(from: fecha)
    }
}

/// Dos respuestas en una cápsula, con ninguna, una u otra elegida. Con texto de accesibilidad, una bajo otra: en fila se
/// partían las palabras (el mismo criterio que el selector de monedas).
private struct ConciliadorEleccion: View {
    struct Opcion: Identifiable {
        let id: String
        let texto: String
        let elegida: Bool
    }

    let rotulo: String
    let opciones: [Opcion]
    let alElegir: (Int) -> Void

    @Namespace private var namespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.yalaTheme) private var theme

    private var apilado: Bool { dynamicTypeSize.isAccessibilitySize }
    private var forma: RoundedRectangle {
        RoundedRectangle(cornerRadius: apilado ? DS.Radius.lg : 999, style: .continuous)
    }
    private var disposicion: AnyLayout {
        apilado ? AnyLayout(VStackLayout(spacing: DS.Spacing.none)) : AnyLayout(HStackLayout(spacing: DS.Spacing.none))
    }

    var body: some View {
        disposicion {
            ForEach(Array(opciones.enumerated()), id: \.offset) { indice, opcion in
                Button {
                    guard !opcion.elegida else { return }
                    DS.Haptic.selection()
                    alElegir(indice)
                } label: {
                    Text(opcion.texto)
                        .font(DS.Typography.label.weight(opcion.elegida ? .semibold : .medium))
                        .foregroundStyle(opcion.elegida ? theme.onAccent : Color.primary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, DS.Spacing.sm)
                        .padding(.vertical, DS.Chip.paddingV)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background {
                            if opcion.elegida {
                                forma
                                    .fill(theme.accent)
                                    .matchedGeometryEffect(id: "eleccion", in: namespace)
                            }
                        }
                        .contentShape(forma)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(opcion.elegida ? .isSelected : [])
                .accessibilityIdentifier(opcion.id)
            }
        }
        .padding(DS.Spacing.xxs)
        .background(forma.fill(theme.background))
        .overlay(forma.stroke(theme.primaryText.opacity(0.12), lineWidth: 0.5))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(rotulo)
        .dsAnimation(DS.Animation.selection, value: opciones.firstIndex(where: \.elegida), reduceMotion: reduceMotion)
    }
}
