//
//  ConciliadorResultadoView.swift
//  Yala
//
//  El resultado A1 (decisión de Jürgen del 9-dic-2026): lo que falta por día, marcado por defecto; lo que tiene otro
//  monto; lo que solo está en Yala; lo que coincide, plegado. Abajo, el saldo con lo marcado y los dos botones.
//
//  En una tarjeta con dos monedas (card YAL-566) arriba va un selector «Soles · Dólares» con lo que falta en cada una: la
//  lista y la barra siguen a la moneda elegida, y los botones guardan lo marcado de las dos (dicen el total). Las cuotas
//  del banco de compras que Yala ya tiene en cuotas salen aparte, plegadas y desmarcadas. Una cuenta o una tarjeta de una
//  sola moneda se ven como siempre.
//
//  Antes de lo que falta va «¿Son el mismo gasto?» (YAL-712): lo que quizá ya está en Yala con otra fecha, otro nombre o
//  casi el mismo monto. Sin contestar no se registra ni cuenta como falta.
//
//  Las compras en cuotas (YAL-715) van en su tarjeta, antes de los días: `ConciliadorCuotasView`.
//

import SwiftData
import SwiftUI

struct ConciliadorResultadoView: View {
    @Bindable var modelo: ConciliadorModelo
    let alEditar: (Int) -> Void
    let alConfirmar: (ConciliadorLogica.Destino) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.yalaTheme) private var theme

    /// La línea a la vista en una tarjeta con dos monedas; `nil` es la principal. Solo elige qué se ve: perderla si la
    /// hoja se rehace vuelve a la principal sin perder nada marcado (lo marcado vive en el modelo).
    @State private var lineaElegida: UUID?
    @State private var verCuotas = false

    /// Con texto de accesibilidad la barra va al final de la lista: fija, ocupaba la pantalla entera y tapaba lo que
    /// falta (mismo criterio que `ReturnToICloudSheet`). A tamaño normal, fija al pie.
    private var barraEnLaLista: Bool { dynamicTypeSize.isAccessibilitySize }

    /// Con letra más grande que la de fábrica, el aviso de categorías entero hacía que la barra pasara de un tercio de un
    /// iPhone SE: sube a la cabecera y en la barra queda lo justo para saber por qué el botón está apagado.
    private var avisoEnLaLista: Bool { dynamicTypeSize > .large && !barraEnLaLista }

    /// Con letra más grande que la de fábrica, el mes no cabe en la barra junto a «Desmarcar todos» en un iPhone SE («Nove…»,
    /// YAL-773): sube entero a la cabecera, como el ciclo de una tarjeta, y la barra dice «Mes».
    private var mesEnLaCabecera: Bool { dynamicTypeSize > .large }

    /// El resultado de la línea a la vista (el de la cuenta, en una cuenta normal).
    private var lineaVisible: ConciliadorTarjeta.ResultadoLinea? {
        modelo.resultados.first { $0.linea.id == lineaElegida } ?? modelo.resultados.first
    }
    private var resultado: ConciliadorMotor.Resultado { lineaVisible?.resultado ?? ConciliadorMotor.Resultado() }
    private var moneda: String { lineaVisible?.linea.moneda ?? modelo.monedaCuenta }
    private var variasMonedas: Bool { modelo.resultados.count > 1 }

    /// El saldo de la línea a la vista con lo marcado, y el del banco.
    private var saldoFinal: Double { modelo.saldoFinal(resultado) }
    private var saldoBanco: Double { modelo.saldoBanco(resultado) }
    private var cuadraAhora: Bool { ConciliadorMotor.cuadra(saldoFinal, saldoBanco) }

    /// Todo lo que falta, en todas las líneas: lo que marca «Marcar todos».
    private var faltanTodas: Int { modelo.resultados.reduce(0) { $0 + $1.resultado.faltan.count } }
    /// Lo marcado en todas las líneas, cuotas incluidas: lo que guardan los botones.
    private var marcadasTodas: Int { modelo.marcadas.count + modelo.cuotasMarcadas.count }

    /// En una tarjeta que debe, la barra habla de deuda y en positivo, como la hoja de la tarjeta.
    private var esDeuda: Bool {
        AccountType(rawValue: modelo.cuenta.type) == .creditCard
            && PanelAccountCardLogic.amountKind(isExpensesOnlyMode: false, isCreditCard: true, value: saldoFinal) == .toPay
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: DS.Spacing.lg) {
                if variasMonedas { selectorDeMoneda }
                cabecera
                ConciliadorAvisoSignos(modelo: modelo)
                if preguntas.total > 0 { mismoGasto }
                if let lineaVisible, hayCuotas {
                    ConciliadorCuotasView(modelo: modelo, linea: lineaVisible, alEditar: alEditar)
                        .id(lineaVisible.linea.id)
                }
                ForEach(ConciliadorLogica.faltasPorDia(resultado.faltan.filter { resultado.propuestas[$0.id] == nil })) { dia in
                    seccionDia(dia)
                }
                if !resultado.cuotasRegistradas.isEmpty { seccionCuotas }
                if !resultado.montoDistinto.isEmpty { seccionMontos }
                if !resultado.soloEnYala.isEmpty { seccionSoloEnYala }
                if !resultado.coinciden.isEmpty { seccionCoinciden }
                let fuera = resultado.otraMoneda.count + resultado.fueraDelMes.count
                if fuera > 0 {
                    Text(ConciliadorTexto.noComparados(fuera, periodo: modelo.mes))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("conciliador_skipped_note")
                }
                if barraEnLaLista {
                    barra
                        .padding(.top, DS.Spacing.md)
                }
            }
            .padding(DS.Spacing.lg)
            .readableColumn()
        }
        .navigationTitle(ConciliadorTexto.tituloDelResultado(modelo.mes, enLaCabecera: mesEnLaCabecera))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                YalaToolbarTextButton(todasMarcadas ? ConciliadorTexto.quitarTodos : ConciliadorTexto.marcarTodos) {
                    modelo.alternarTodas()
                }
                .accessibilityIdentifier("conciliador_toggle_all")
            }
        }
        .safeAreaBar(edge: .bottom, spacing: DS.Spacing.none) {
            if !barraEnLaLista {
                barra
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.top, DS.Spacing.lg)
                    .padding(.bottom, DS.Spacing.sm)
                    .background { panelDeLaBarra }
            }
        }
        // El panel ya separa la barra de la lista: el difuminado del sistema dejaba ver las tarjetas por debajo.
        .scrollEdgeEffectHidden(true, for: .bottom)
    }

    /// El fondo de la barra: sólido y hasta el borde de la pantalla (Jürgen, 23-dic-2026: transparente se veía «sobrepuesta»).
    /// Debajo del color de tarjeta va el de la pantalla: en los temas oscuros el de tarjeta es translúcido.
    private var panelDeLaBarra: some View {
        let forma = UnevenRoundedRectangle(topLeadingRadius: DS.Radius.xl, topTrailingRadius: DS.Radius.xl, style: .continuous)
        return forma
            .fill(theme.background)
            .shadow(color: .black.opacity(0.10), radius: 12, y: -2)
            .overlay { forma.fill(theme.card) }
            .overlay { forma.stroke(theme.primaryText.opacity(0.08), lineWidth: 0.5) }
            .ignoresSafeArea(edges: .bottom)
    }

    // MARK: - ¿Son el mismo gasto?

    private var preguntas: ConciliadorModelo.Preguntas { modelo.preguntas(en: lineaVisible?.linea.id) }

    private var mismoGasto: some View {
        ConciliadorMismoGastoView(pares: resultado.posibles, preguntas: preguntas, moneda: moneda,
                                  categoria: { modelo.categoria(de: $0) },
                                  alResponder: { modelo.responder($0, $1) },
                                  alDeshacer: { modelo.deshacerRespuesta(en: lineaVisible?.linea.id) })
            // Otra moneda, otras preguntas: sin animar de una a otra.
            .id(lineaVisible?.linea.id)
    }

    /// Alguna compra en cuotas que falta o que ya está como un solo gasto.
    private var hayCuotas: Bool {
        !resultado.convertibles.isEmpty || resultado.faltan.contains { resultado.propuestas[$0.id] != nil }
    }

    private var todasMarcadas: Bool {
        faltanTodas > 0 && modelo.marcadas.count == faltanTodas
    }

    // MARK: - Las monedas (tarjeta con dos líneas)

    private var selectorDeMoneda: some View {
        ConciliadorSelectorMoneda(
            opciones: modelo.resultados.map { linea in
                ConciliadorSelectorMoneda.Opcion(
                    id: linea.linea.id, codigo: linea.linea.moneda,
                    nombre: ConciliadorTexto.nombreDeMoneda(linea.linea.moneda),
                    faltan: linea.resultado.faltan.count,
                    cuadra: linea.resultado.faltan.isEmpty
                        && ConciliadorMotor.cuadra(modelo.saldoFinal(linea.resultado), modelo.saldoBanco(linea.resultado)))
            },
            elegida: lineaVisible?.linea.id,
            alElegir: { lineaElegida = $0 })
    }

    // MARK: - Cabecera

    private var cabecera: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            if ConciliadorTexto.esCiclo(modelo.mes) || mesEnLaCabecera {
                Text(ConciliadorTexto.mesTitulo(modelo.mes))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("conciliador_result_cycle")
            }
            Text(ConciliadorTexto.faltan(resultado.faltan.count))
                .font(DS.Typography.title2)
                .foregroundStyle(.thPrimaryText)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("conciliador_result_title")
            Text(ConciliadorTexto.resumen(coinciden: resultado.coinciden.count,
                                          montoDistinto: resultado.montoDistinto.count,
                                          soloEnYala: resultado.soloEnYala.count))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("conciliador_result_summary")
            if avisoEnLaLista, modelo.marcadasSinCategoria > 0 {
                Text(ConciliadorTexto.faltaCategoria)
                    .font(DS.Typography.caption)
                    .foregroundStyle(Color.conciliadorAmbarTexto)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, DS.Spacing.xs)
                    .accessibilityIdentifier("conciliador_need_category_detail")
            }
        }
    }

    // MARK: - Lo que falta

    private func seccionDia(_ dia: ConciliadorLogica.Dia) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            AdaptiveRowStack {
                Text(ConciliadorTexto.diaLargo(dia.fecha))
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.thSecondaryText)
            } trailing: {
                AmountText(value: dia.total, currencyCode: moneda, font: DS.Typography.subheadline,
                           tint: .secondary, forceSign: true)
            }
            .accessibilityElement(children: .combine)
            VStack(spacing: 0) {
                ForEach(Array(dia.filas.enumerated()), id: \.element.id) { indice, fila in
                    if indice > 0 { Divider().padding(.leading, DS.Spacing.formIndent) }
                    filaFalta(fila)
                }
            }
            .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        }
    }

    private func filaFalta(_ fila: ConciliadorMotor.FilaBanco) -> some View {
        let marcada = modelo.marcadas.contains(fila.id)
        let borrador = modelo.borrador(fila)
        let sinCategoria = borrador?.subcategory == nil
        let nombre = borrador?.note.isEmpty == false ? (borrador?.note ?? fila.nombre) : fila.nombre
        return HStack(spacing: DS.Spacing.md) {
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

            Button { alEditar(fila.id) } label: {
                // Con texto de accesibilidad el importe baja bajo el nombre: a su lado, los dos se cortaban.
                AdaptiveRowStack(spacing: DS.Spacing.md) {
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text(nombre)
                            .font(DS.Typography.body)
                            .foregroundStyle(.thPrimaryText)
                            .lineLimit(barraEnLaLista ? nil : 2)
                        Text(sinCategoria ? ConciliadorTexto.eligeCategoria
                                          : "\(borrador?.subcategory?.name ?? "") · \(ConciliadorTexto.dia(fila.fecha))")
                            .font(DS.Typography.caption)
                            .foregroundStyle(sinCategoria && marcada ? AnyShapeStyle(Color.conciliadorAmbarTexto)
                                                                     : AnyShapeStyle(ThemeColor.thSecondaryText))
                    }
                } trailing: {
                    AmountText(value: fila.monto, currencyCode: moneda,
                               tint: fila.monto > 0 ? .color(Color.incomeAmount) : .primary, forceSign: true)
                }
                .padding(.vertical, DS.Spacing.sm)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("conciliador_row_\(fila.id)")
        }
        .padding(.horizontal, DS.Spacing.sm)
    }

    // MARK: - Cuotas ya registradas

    private var seccionCuotas: some View {
        let cuotas = resultado.cuotasRegistradas
        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Button {
                verCuotas.toggle()
            } label: {
                HStack {
                    Text(L10n.ConciliadorTarjeta.seccionCuotas(cuotas.count))
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Text(verCuotas ? ConciliadorTexto.ocultar : ConciliadorTexto.ver)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thAccentText)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("conciliador_installments_toggle")
            if verCuotas {
                VStack(spacing: 0) {
                    ForEach(Array(cuotas.enumerated()), id: \.element.banco.id) { indice, cuota in
                        if indice > 0 { Divider().padding(.leading, DS.Spacing.formIndent) }
                        filaCuota(cuota)
                    }
                }
                .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
                .transition(.opacity)
            }
        }
        .dsAnimation(DS.Animation.appear, value: verCuotas, reduceMotion: reduceMotion)
    }

    private func filaCuota(_ cuota: ConciliadorMotor.CuotaRegistrada) -> some View {
        let fila = cuota.banco
        let marcada = modelo.cuotasMarcadas.contains(fila.id)
        let compra = cuota.compra.nombre
        let marca = cuota.numero.map { L10n.ConciliadorTarjeta.marcaCuota(numero: $0, de: cuota.de, compra: compra) }
            ?? L10n.ConciliadorTarjeta.marcaCuotaSinNumero(de: cuota.de, compra: compra)
        return HStack(alignment: .top, spacing: DS.Spacing.md) {
            Button {
                if marcada { modelo.cuotasMarcadas.remove(fila.id) } else { modelo.cuotasMarcadas.insert(fila.id) }
            } label: {
                Image(systemName: marcada ? "checkmark.circle.fill" : "circle")
                    .font(DS.Typography.title3)
                    .foregroundStyle(marcada ? Color.accentColor : Color.secondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(ConciliadorTexto.marcar(fila.nombre))
            .accessibilityValue(L10n.ConciliadorTarjeta.cuotaVoz(marca))
            .accessibilityAddTraits(marcada ? .isSelected : [])
            .accessibilityIdentifier("conciliador_installment_mark_\(fila.id)")
            .sensoryFeedback(.selection, trigger: marcada)

            AdaptiveRowStack(spacing: DS.Spacing.md) {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(fila.nombre)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thPrimaryText)
                        .lineLimit(barraEnLaLista ? nil : 2)
                    Text(marca)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    if !marcada {
                        Label(L10n.ConciliadorTarjeta.avisoCuota, systemImage: "exclamationmark.circle")
                            .font(DS.Typography.caption)
                            .foregroundStyle(Color.conciliadorAmbarTexto)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } trailing: {
                AmountText(value: fila.monto, currencyCode: moneda, tint: .secondary, forceSign: true)
            }
            .padding(.vertical, DS.Spacing.sm)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("conciliador_installment_\(fila.id)")
        }
        .padding(.horizontal, DS.Spacing.sm)
    }

    // MARK: - Monto distinto

    private var seccionMontos: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            encabezado(ConciliadorTexto.seccionMonto)
            VStack(spacing: 0) {
                ForEach(Array(resultado.montoDistinto.enumerated()), id: \.element.banco.id) { indice, par in
                    if indice > 0 { Divider() }
                    filaMonto(par)
                }
            }
            .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        }
    }

    private func filaMonto(_ par: ConciliadorMotor.MontoDistinto) -> some View {
        let usaElDelBanco = modelo.corregidos.contains(par.banco.id)
        return AdaptiveRowStack {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(par.yala.nombre)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thPrimaryText)
                Text(ConciliadorTexto.montoDetalle(yala: monto(par.yala.monto), banco: monto(par.banco.monto)))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thSecondaryText)
            }
        } trailing: {
            Button {
                if usaElDelBanco { modelo.corregidos.remove(par.banco.id) } else { modelo.corregidos.insert(par.banco.id) }
            } label: {
                Text(usaElDelBanco ? ConciliadorTexto.dejarElMio : ConciliadorTexto.usarElDelBanco)
                    .font(DS.Typography.label)
                    .padding(.horizontal, DS.Spacing.md)
                    .padding(.vertical, DS.Spacing.xs)
                    .contentControlFill(Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("conciliador_amount_\(par.banco.id)")
        }
        .padding(DS.Spacing.md)
    }

    // MARK: - Solo en Yala

    private var seccionSoloEnYala: some View {
        let destinos = modelo.cuentasDestino(context: modelContext)
        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            encabezado(ConciliadorTexto.seccionSolo)
            VStack(spacing: 0) {
                ForEach(Array(resultado.soloEnYala.enumerated()), id: \.element.id) { indice, registro in
                    if indice > 0 { Divider() }
                    filaSolo(registro, destinos: destinos)
                }
            }
            .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        }
    }

    private func filaSolo(_ registro: ConciliadorMotor.RegistroYala, destinos: [Account]) -> some View {
        let movido = modelo.movidos[registro.id]
        // El botón de mover va bajo el nombre, a todo el ancho: junto al importe se cortaba y no se veía a qué cuenta va.
        return VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            AdaptiveRowStack {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(registro.nombre)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thPrimaryText)
                    Text(ConciliadorTexto.soloDetalle(ConciliadorTexto.dia(registro.fecha)))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                }
            } trailing: {
                AmountText(value: registro.monto, currencyCode: moneda, font: DS.Typography.subheadline,
                           tint: .primary, forceSign: true)
            }
            if !destinos.isEmpty {
                Menu {
                    ForEach(destinos, id: \.persistentModelID) { cuenta in
                        Button(ConciliadorTexto.moverA(cuenta.name)) { modelo.movidos[registro.id] = cuenta }
                    }
                    if movido != nil {
                        Button(ConciliadorTexto.dejarloAqui) { modelo.movidos[registro.id] = nil }
                    }
                } label: {
                    Text(movido.map { ConciliadorTexto.movidoA($0.name) }
                         ?? ConciliadorTexto.moverA(destinos[0].name))
                        .font(DS.Typography.label)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, DS.Spacing.md)
                        .padding(.vertical, DS.Spacing.xs)
                        .contentControlFill(Capsule())
                }
                .tint(Color.primary)
                .accessibilityIdentifier("conciliador_move_\(registro.id)")
            }
        }
        .padding(DS.Spacing.md)
    }

    // MARK: - Coinciden

    private var seccionCoinciden: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Button {
                modelo.verCoinciden.toggle()
            } label: {
                HStack {
                    Text(ConciliadorTexto.seccionCoinciden(resultado.coinciden.count))
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.thSecondaryText)
                    Spacer()
                    Text(modelo.verCoinciden ? ConciliadorTexto.ocultar : ConciliadorTexto.ver)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thAccentText)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("conciliador_matches_toggle")
            if modelo.verCoinciden {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(paresVisibles.enumerated()), id: \.element.banco.id) { indice, par in
                        if indice > 0 { Divider() }
                        filaCoincide(par)
                    }
                    if paresRepetidos > 0 {
                        Text(ConciliadorTexto.yMas(paresRepetidos))
                            .font(DS.Typography.caption)
                            .foregroundStyle(.thSecondaryText)
                            .padding(DS.Spacing.md)
                    }
                }
                .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
                .transition(.opacity)
                if resultado.coinciden.contains(where: \.otroNombre) {
                    Text(ConciliadorTexto.notaCoinciden)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .dsAnimation(DS.Animation.appear, value: modelo.verCoinciden, reduceMotion: reduceMotion)
    }

    /// Lo que coincide con el mismo nombre, monto y día se cuenta una vez: «y 3 más con el mismo nombre…».
    private var paresVisibles: [ConciliadorMotor.Pareja] {
        var vistos = Set<String>()
        return resultado.coinciden.filter { par in
            let clave = "\(par.yala.nombre)|\(par.yala.monto)|\(Calendar.current.startOfDay(for: par.yala.fecha))"
            return vistos.insert(clave).inserted
        }
    }

    private var paresRepetidos: Int { resultado.coinciden.count - paresVisibles.count }

    private func filaCoincide(_ par: ConciliadorMotor.Pareja) -> some View {
        AdaptiveRowStack {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(par.yala.nombre)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thPrimaryText)
                if par.otroNombre {
                    Text("\(ConciliadorTexto.enElBanco(par.banco.crudo)) · \(ConciliadorTexto.otroNombre)")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                        .lineLimit(2)
                }
            }
        } trailing: {
            AmountText(value: par.yala.monto, currencyCode: moneda, font: DS.Typography.subheadline,
                       tint: .secondary, forceSign: true)
        }
        .padding(DS.Spacing.md)
    }

    // MARK: - La barra de abajo

    private var barra: some View {
        VStack(spacing: DS.Spacing.md) {
            AdaptiveRowStack {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(esDeuda ? L10n.ConciliadorTarjeta.deudaTerminaria : ConciliadorTexto.saldoTerminaria)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                    AmountText(value: esDeuda ? abs(saldoFinal) : saldoFinal, currencyCode: moneda,
                               font: DS.Typography.headline, isEstimate: modelo.esAproximado(resultado, delBanco: false),
                               animatesValue: true)
                    Text(ConciliadorTexto.bancoDice(appPreferences.currency(
                        esDeuda ? abs(saldoBanco) : saldoBanco, currencyCode: moneda, 
                        isEstimate: modelo.esAproximado(resultado, delBanco: true))))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                }
            } trailing: {
                etiquetaSaldo
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("conciliador_balance_bar")
            if modelo.marcadasSinCategoria > 0 {
                Text(avisoEnLaLista ? ConciliadorTexto.eligeCategoria : ConciliadorTexto.faltaCategoria)
                    .font(DS.Typography.caption)
                    .foregroundStyle(Color.conciliadorAmbarTexto)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: avisoEnLaLista ? .infinity : nil, alignment: .leading)
                    .accessibilityIdentifier("conciliador_need_category")
            }
            botones {
                YalaSecondaryButton(ConciliadorTexto.aLaBandeja, isDisabled: marcadasTodas == 0) {
                    alConfirmar(.bandeja)
                }
                .accessibilityIdentifier("conciliador_to_inbox")
                YalaPrimaryButton(tituloRegistrar,
                                  isDisabled: !puedeRegistrar, keepsDisabledToneInBar: true) {
                    alConfirmar(.registrar)
                }
                .accessibilityIdentifier("conciliador_register")
            }
        }
    }

    /// Lado a lado a tamaño normal, con más ancho para el que lo necesite; uno sobre otro con texto de accesibilidad, que
    /// si no se cortan los dos.
    private var botones: AnyLayout {
        barraEnLaLista ? AnyLayout(VStackLayout(spacing: DS.Spacing.sm)) : AnyLayout(FilaDeBotones(spacing: DS.Spacing.sm))
    }

    /// «Registrar los N»; sin nada marcado, «Guardar» si queda algo que aplicar (un monto, un movimiento, un par) y
    /// «Registrar», apagado, si no.
    private var tituloRegistrar: String {
        if marcadasTodas == 0, puedeRegistrar { return L10n.Action.save }
        return ConciliadorTexto.registrar(marcadasTodas, todos: todasMarcadas && modelo.cuotasMarcadas.isEmpty)
    }

    /// «Registrar» con nada marcado solo tiene sentido si hay montos o movimientos que aplicar.
    private var puedeRegistrar: Bool {
        guard modelo.marcadasSinCategoria == 0 else { return false }
        return marcadasTodas > 0 || !modelo.corregidos.isEmpty || !modelo.movidos.isEmpty || modelo.hayIgualesPorGuardar
            || !modelo.convertidos.isEmpty
    }

    private var etiquetaSaldo: some View {
        let cuadra = cuadraAhora
        let texto = cuadra ? ConciliadorTexto.cuadra
                           : ConciliadorTexto.aDiferencia(monto(abs(saldoBanco - saldoFinal)))
        return Text(texto)
            .font(DS.Typography.labelSmall)
            .foregroundStyle(cuadra ? Color.white : Color.black)
            .padding(.horizontal, DS.Spacing.sm)
            .padding(.vertical, DS.Spacing.xxs)
            .background(Capsule().fill(cuadra ? Color.incomeFill : Color.essentialNeed))
            .accessibilityIdentifier("conciliador_balance_tag")
    }

    // MARK: - Ayudas

    private func encabezado(_ texto: String) -> some View {
        Text(texto)
            .font(DS.Typography.subheadlineEmphasized)
            .foregroundStyle(.thSecondaryText)
            .accessibilityAddTraits(.isHeader)
    }

    @Environment(AppPreferences.self) private var appPreferences

    private func monto(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: moneda)
    }
}

/// El selector «Soles · Dólares» de una tarjeta con dos monedas: cada segmento dice lo que falta en esa moneda, o
/// «Cuadra». Cápsula que se desliza, como `GenericSegmentedPill`, con un id por moneda para las pruebas. A tamaños de
/// accesibilidad los segmentos se apilan: en fila partían «Dóla-res».
private struct ConciliadorSelectorMoneda: View {
    struct Opcion: Identifiable {
        let id: UUID
        let codigo: String
        let nombre: String
        let faltan: Int
        let cuadra: Bool
    }

    let opciones: [Opcion]
    let elegida: UUID?
    let alElegir: (UUID) -> Void

    @Namespace private var namespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var apilado: Bool { dynamicTypeSize.isAccessibilitySize }
    private var forma: RoundedRectangle {
        RoundedRectangle(cornerRadius: apilado ? DS.Radius.lg : 999, style: .continuous)
    }
    private var disposicion: AnyLayout {
        apilado ? AnyLayout(VStackLayout(spacing: DS.Spacing.none)) : AnyLayout(HStackLayout(spacing: DS.Spacing.none))
    }

    /// «Soles · 2» si falta algo; «Soles · Cuadra» si no falta nada y el saldo cuadra; solo «Soles» si no falta nada
    /// pero queda otra diferencia (un monto distinto, algo solo en Yala).
    private func texto(_ opcion: Opcion) -> String {
        if opcion.faltan > 0 { return L10n.ConciliadorTarjeta.segmentoPendiente(opcion.nombre, opcion.faltan) }
        return opcion.cuadra ? L10n.ConciliadorTarjeta.segmentoCuadra(opcion.nombre) : opcion.nombre
    }

    private func voz(_ opcion: Opcion) -> String {
        if opcion.faltan > 0 { return L10n.ConciliadorTarjeta.segmentoPendienteVoz(opcion.nombre, opcion.faltan) }
        return opcion.cuadra ? L10n.ConciliadorTarjeta.segmentoCuadraVoz(opcion.nombre) : opcion.nombre
    }

    var body: some View {
        disposicion {
            ForEach(opciones) { opcion in
                let activa = opcion.id == elegida
                Button {
                    guard !activa else { return }
                    DS.Haptic.selection()
                    alElegir(opcion.id)
                } label: {
                    Text(texto(opcion))
                        .font(DS.Typography.label.weight(activa ? .semibold : .medium))
                        .foregroundStyle(activa ? theme.onAccent : Color.primary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, DS.Spacing.md)
                        .padding(.vertical, DS.Chip.paddingV)
                        .frame(maxWidth: .infinity)
                        .background {
                            if activa {
                                forma
                                    .fill(theme.accent)
                                    .matchedGeometryEffect(id: "moneda", in: namespace)
                            }
                        }
                        .contentShape(forma)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(voz(opcion))
                .accessibilityAddTraits(activa ? .isSelected : [])
                .accessibilityIdentifier("conciliador_currency_\(opcion.codigo)")
            }
        }
        .padding(DS.Spacing.xs)
        .background(forma.fill(.thCard))
        .overlay(forma.stroke(theme.cardBorder, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.ConciliadorTarjeta.moneda)
        .dsAnimation(DS.Animation.selection, value: elegida, reduceMotion: reduceMotion)
    }
}
