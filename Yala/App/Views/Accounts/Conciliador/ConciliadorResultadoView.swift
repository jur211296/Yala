//
//  ConciliadorResultadoView.swift
//  Yala
//
//  El resultado A1 (decisión de Jürgen del 9-dic-2026): lo que falta por día, marcado por defecto; lo que tiene otro
//  monto; lo que solo está en Yala; lo que coincide, plegado. Abajo, el saldo con lo marcado y los dos botones.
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

    /// Con texto de accesibilidad la barra va al final de la lista: fija, ocupaba la pantalla entera y tapaba lo que
    /// falta (mismo criterio que `ReturnToICloudSheet`). A tamaño normal, fija al pie.
    private var barraEnLaLista: Bool { dynamicTypeSize.isAccessibilitySize }

    private var resultado: ConciliadorMotor.Resultado { modelo.resultado ?? ConciliadorMotor.Resultado() }
    private var moneda: String { modelo.monedaCuenta }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: DS.Spacing.lg) {
                cabecera
                ForEach(ConciliadorLogica.faltasPorDia(resultado.faltan)) { dia in
                    seccionDia(dia)
                }
                if !resultado.montoDistinto.isEmpty { seccionMontos }
                if !resultado.soloEnYala.isEmpty { seccionSoloEnYala }
                if !resultado.coinciden.isEmpty { seccionCoinciden }
                let fuera = resultado.otraMoneda.count + resultado.fueraDelMes.count
                if fuera > 0 {
                    Text(ConciliadorTexto.noComparados(fuera))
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
        .navigationTitle(ConciliadorTexto.mesTitulo(modelo.mes))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                YalaToolbarTextButton(todasMarcadas ? ConciliadorTexto.quitarTodos : ConciliadorTexto.marcarTodos) {
                    modelo.alternarTodas()
                }
                .accessibilityIdentifier("conciliador_toggle_all")
            }
        }
        .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) {
            if !barraEnLaLista {
                barra
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.bottom, DS.Spacing.sm)
            }
        }
    }

    private var todasMarcadas: Bool {
        !resultado.faltan.isEmpty && modelo.marcadas.count == resultado.faltan.count
    }

    // MARK: - Cabecera

    private var cabecera: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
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
        VStack(spacing: DS.Spacing.sm) {
            AdaptiveRowStack {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(ConciliadorTexto.saldoTerminaria)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                    AmountText(value: modelo.saldoFinal, currencyCode: moneda, font: DS.Typography.headline,
                               animatesValue: true)
                    Text(ConciliadorTexto.bancoDice(monto(modelo.saldoBanco)))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                }
            } trailing: {
                etiquetaSaldo
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("conciliador_balance_bar")
            if modelo.marcadasSinCategoria > 0 {
                Text(ConciliadorTexto.faltaCategoria)
                    .font(DS.Typography.caption)
                    .foregroundStyle(Color.conciliadorAmbarTexto)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("conciliador_need_category")
            }
            botones {
                YalaSecondaryButton(ConciliadorTexto.aLaBandeja, isDisabled: modelo.marcadas.isEmpty) {
                    alConfirmar(.bandeja)
                }
                .accessibilityIdentifier("conciliador_to_inbox")
                YalaPrimaryButton(ConciliadorTexto.registrar(max(modelo.marcadas.count, 1), todos: todasMarcadas),
                                  isDisabled: !puedeRegistrar, keepsDisabledToneInBar: true) {
                    alConfirmar(.registrar)
                }
                .accessibilityIdentifier("conciliador_register")
            }
        }
    }

    /// Lado a lado a tamaño normal; uno sobre otro con texto de accesibilidad, que si no se cortan los dos.
    private var botones: AnyLayout {
        barraEnLaLista ? AnyLayout(VStackLayout(spacing: DS.Spacing.sm)) : AnyLayout(HStackLayout(spacing: DS.Spacing.sm))
    }

    /// «Registrar» con nada marcado solo tiene sentido si hay montos o movimientos que aplicar.
    private var puedeRegistrar: Bool {
        guard modelo.marcadasSinCategoria == 0 else { return false }
        return !modelo.marcadas.isEmpty || !modelo.corregidos.isEmpty || !modelo.movidos.isEmpty
    }

    private var etiquetaSaldo: some View {
        let cuadra = modelo.cuadraAhora
        let texto = cuadra ? ConciliadorTexto.cuadra
                           : ConciliadorTexto.aDiferencia(monto(abs(modelo.saldoBanco - modelo.saldoFinal)))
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
