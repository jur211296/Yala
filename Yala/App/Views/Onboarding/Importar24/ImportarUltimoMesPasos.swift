//
//  ImportarUltimoMesPasos.swift
//  Yala
//
//  El contenido de cada paso de «Empieza con tu último mes» (Tutoriales y guías 2.4, parte 2). Solo pintan: lo que pasa
//  al tocar lo decide `ImportarUltimoMesView`.
//

import SwiftData
import SwiftUI

// MARK: - Paso 1 · Elegir

enum Importar24Tipo: String, Equatable {
    case pdf
    case tabla
}

struct Importar24PasoElegir: View {
    @Binding var tipo: Importar24Tipo
    let sinPro: Bool
    let alNoLoTengo: () -> Void
    let alEmpezarEnBlanco: () -> Void
    let alTenerProblemas: () -> Void

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                Text(L10n.Importar24.chooseTitle)
                    .font(DS.Typography.title2)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("importar24_choose_title")
                Text(L10n.Importar24.chooseBody)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: DS.Spacing.md) { tarjetaPDF; tarjetaTabla }
                VStack(spacing: DS.Spacing.md) { tarjetaPDF; tarjetaTabla }
            }
            if sinPro {
                Text(L10n.Importar24.withoutPro)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("importar24_without_pro")
            }
            Label(L10n.Importar24.privacy, systemImage: "lock")
                .font(DS.Typography.caption)
                .foregroundStyle(.thSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                Importar24Enlace(texto: L10n.Importar24.notAtHand, id: "importar24_not_at_hand", accion: alNoLoTengo)
                Importar24Enlace(texto: L10n.Importar24.startBlank, id: "importar24_blank", accion: alEmpezarEnBlanco)
                Importar24Problemas(accion: alTenerProblemas)
            }
        }
    }

    private var tarjetaPDF: some View {
        tarjeta(.pdf, icono: "doc.richtext", color: Color.emphasisPinkFill, titulo: L10n.Importar24.pdf,
                detalle: sinPro ? L10n.Importar24.pdfSubGift : L10n.Importar24.pdfSub)
    }

    private var tarjetaTabla: some View {
        tarjeta(.tabla, icono: "tablecells", color: Color.incomeFill, titulo: L10n.Importar24.table,
                detalle: sinPro ? L10n.Importar24.tableSubFree : L10n.Importar24.tableSub)
    }

    private func tarjeta(_ opcion: Importar24Tipo, icono: String, color: Color, titulo: String,
                         detalle: String) -> some View {
        let elegida = tipo == opcion
        return Button {
            DS.Haptic.selection()
            tipo = opcion
        } label: {
            VStack(spacing: DS.Spacing.sm) {
                Image(systemName: icono)
                    .font(DS.Typography.title3)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(color))
                    .accessibilityHidden(true)
                Text(titulo)
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detalle)
                    .font(DS.Typography.labelSmall)
                    .foregroundStyle(.thSecondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(DS.Spacing.md)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                    .strokeBorder(elegida ? theme.accent : .clear, lineWidth: 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(elegida ? .isSelected : [])
        .accessibilityIdentifier("importar24_choice_\(opcion.rawValue)")
    }
}

// MARK: - Paso 2 · Leer

/// Una línea del avance: hecha, en curso o con un aviso.
struct Importar24LineaDeAvance: Identifiable, Equatable {
    enum Estado: Equatable { case hecha, enCurso, aviso }
    let id: String
    let texto: String
    let estado: Estado
}

/// Lo que el lector ya sabe, para los números de los pasos con la Gota.
struct Importar24Avance: Equatable {
    /// Las páginas que se leen; 0 mientras el archivo se abre y en una tabla.
    var paginas = 0
    /// Los registros que ya salieron de las páginas leídas.
    var registros = 0
    /// Las que no entraron por el tope de la tanda: con alguna, no se dice que se leyeron todas.
    var paginasFuera = 0
}

extension Importar24Avance {
    @MainActor
    init(_ lector: EstadoDeCuentaLector?) {
        guard let lector else {
            self.init()
            return
        }
        self.init(paginas: lector.paginas.count,
                  registros: lector.paginas.reduce(0) { total, pagina in
                      guard case .leida(let registros) = pagina.estado else { return total }
                      return total + registros
                  },
                  paginasFuera: lector.paginasFuera)
    }
}

/// Con la mascota, la Gota grande con un gesto por momento y los tres pasos a la vista desde el principio (maqueta U1 del
/// 22-dic-2026, card YAL-725). Con la mascota apagada, el paso de siempre.
struct Importar24PasoLeer: View {
    let archivo: String
    let detalleArchivo: String?
    let tipo: Importar24Tipo
    let lineas: [Importar24LineaDeAvance]
    var avance = Importar24Avance()
    /// «Leí 28 de las páginas 1 y 2», el error o lo que no entró.
    let nota: String?
    let notaEsError: Bool
    let alTenerProblemas: () -> Void

    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        if appPreferences.muestraMascota(en: .vaciosErroresCarga) {
            conGota
        } else {
            Importar24PasoLeerSinGota(archivo: archivo, detalleArchivo: detalleArchivo, tipo: tipo, lineas: lineas,
                                      nota: nota, notaEsError: notaEsError, alTenerProblemas: alTenerProblemas)
        }
    }

    private var conGota: some View {
        let gesto = Importar24LeerPasos.gesto(lineas: lineas, notaEsError: notaEsError)
        return VStack(spacing: DS.Spacing.lg) {
            GotaDeEspera(estado: gesto, lado: MascotaEsperas1Lado.conArchivo,
                         sigue: Importar24LeerPasos.sigue(lineas: lineas))
                .mascotaContexto(.bienvenida)
            Text(L10n.Importar24.readTitle)
                .font(DS.Typography.title2)
                .foregroundStyle(.thPrimaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("importar24_read_title")
            Importar24TarjetaArchivo(archivo: archivo, detalleArchivo: detalleArchivo, tipo: tipo)
            PasosDeEspera(pasos: Importar24LeerPasos.pasos(archivo: archivo, tipo: tipo, lineas: lineas, avance: avance))
            if let nota {
                Text(nota)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("importar24_read_note")
            }
            Importar24Problemas(accion: alTenerProblemas)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Los tres pasos con la Gota, a partir de las líneas de siempre: solo dicen «hecho» lo que ellas dan por hecho.
enum Importar24LeerPasos {
    private static func linea(_ id: String, en lineas: [Importar24LineaDeAvance]) -> Importar24LineaDeAvance? {
        lineas.first { $0.id == id }
    }

    /// ¿Sigue trabajando? Con algo en curso, sí.
    static func sigue(lineas: [Importar24LineaDeAvance]) -> Bool { lineas.contains { $0.estado == .enCurso } }

    static func gesto(lineas: [Importar24LineaDeAvance], notaEsError: Bool) -> MascotaEstado {
        if notaEsError || linea("open", en: lineas)?.estado == .aviso { return .iaNoPudo }
        if let resultado = linea("result", en: lineas) {
            // Con alguna página sin leer no se celebra: propone seguir con lo leído.
            return resultado.estado == .hecha ? .loHizo : .propone
        }
        return linea("pages", en: lineas) == nil ? .propone : .pensando
    }

    static func pasos(archivo: String, tipo: Importar24Tipo, lineas: [Importar24LineaDeAvance],
                      avance: Importar24Avance) -> [PasoDeEspera] {
        let abrir = linea("open", en: lineas)
        let abierto = abrir?.estado == .hecha
        var pasos = [PasoDeEspera(
            id: "open", texto: abierto ? MascotaEsperas1Texto.archivoAbierto(archivo) : L10n.Importar24.opening(archivo),
            estado: estado(abrir?.estado ?? .enCurso), identificador: "importar24_progress_open")]
        // Si no se pudo abrir, no hay más pasos que prometer.
        guard abrir?.estado != .aviso else { return pasos }

        let resultado = linea("result", en: lineas)
        if tipo == .pdf {
            let paginas = linea("pages", en: lineas)
            // «Leí las 3 páginas» solo si las leyó todas; si alguna falló o quedó fuera, la línea de siempre.
            let todas = paginas?.estado == .hecha && resultado?.estado == .hecha && avance.paginasFuera == 0
            let texto = todas ? MascotaEsperas1Texto.paginasLeidas(avance.paginas)
                : paginas?.texto ?? MascotaEsperas1Texto.paginasPorLeer(avance.paginas)
            let leyendo = paginas?.estado == .enCurso
            pasos.append(PasoDeEspera(
                id: "pages", texto: texto,
                detalle: leyendo && avance.registros > 0 ? MascotaEsperas1Texto.registrosHastaAhora(avance.registros) : nil,
                estado: paginas.map { estado($0.estado) } ?? .falta,
                identificador: "importar24_progress_pages"))
        }
        // El id de siempre solo cuando hay resultado: las pruebas esperan por él.
        pasos.append(resultado.map {
            PasoDeEspera(id: "result", texto: $0.texto, estado: estado($0.estado),
                         identificador: "importar24_progress_result")
        } ?? PasoDeEspera(id: "result", texto: MascotaEsperas1Texto.contarRegistros, estado: .falta,
                          identificador: "importar24_progress_result_pending"))
        return pasos
    }

    private static func estado(_ linea: Importar24LineaDeAvance.Estado) -> PasoDeEspera.Estado {
        switch linea {
        case .hecha: .hecho
        case .enCurso: .activo
        case .aviso: .aviso
        }
    }
}

/// El archivo elegido y sus páginas.
private struct Importar24TarjetaArchivo: View {
    let archivo: String
    let detalleArchivo: String?
    let tipo: Importar24Tipo

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: tipo == .pdf ? "doc.richtext" : "tablecells")
                .font(DS.Typography.subheadline)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Circle().fill(tipo == .pdf ? Color.emphasisPinkFill : Color.incomeFill))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(archivo)
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.thPrimaryText)
                    .lineLimit(2)
                if let detalleArchivo {
                    Text(detalleArchivo)
                        .font(DS.Typography.labelSmall)
                        .foregroundStyle(.thSecondaryText)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(DS.Spacing.md)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// El paso como siempre: las líneas aparecen según se avanza.
private struct Importar24PasoLeerSinGota: View {
    let archivo: String
    let detalleArchivo: String?
    let tipo: Importar24Tipo
    let lineas: [Importar24LineaDeAvance]
    /// «Leí 28 de las páginas 1 y 2», el error o lo que no entró.
    let nota: String?
    let notaEsError: Bool
    let alTenerProblemas: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            Text(L10n.Importar24.readTitle)
                .font(DS.Typography.title2)
                .foregroundStyle(.thPrimaryText)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("importar24_read_title")
            Importar24TarjetaArchivo(archivo: archivo, detalleArchivo: detalleArchivo, tipo: tipo)

            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                ForEach(lineas) { linea in
                    HStack(spacing: DS.Spacing.md) {
                        marca(linea.estado)
                        Text(linea.texto)
                            .font(DS.Typography.body)
                            .foregroundStyle(.thPrimaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(minHeight: 32)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("importar24_progress_\(linea.id)")
                }
            }
            .padding(DS.Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
            .animation(nil, value: lineas)

            if let nota {
                Text(nota)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("importar24_read_note")
            }
            Importar24Problemas(accion: alTenerProblemas)
        }
    }

    @ViewBuilder
    private func marca(_ estado: Importar24LineaDeAvance.Estado) -> some View {
        switch estado {
        case .hecha:
            Image(systemName: "checkmark.circle.fill")
                .font(DS.Typography.title3)
                .foregroundStyle(DS.Semantic.successForeground)
                .accessibilityHidden(true)
        case .enCurso:
            ProgressView()
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
        case .aviso:
            Image(systemName: "exclamationmark.circle.fill")
                .font(DS.Typography.title3)
                .foregroundStyle(DS.Semantic.warningForeground)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Paso 3 · Esto leí

struct Importar24TarjetaCuenta: View {
    @Binding var nombre: String
    @Binding var tipo: FirstAccountFlowLogic.Kind
    @Binding var saldo: String
    let moneda: String
    let fechaDelSaldo: String?

    @Environment(\.yalaTheme) private var theme

    private static let tipos: [FirstAccountFlowLogic.Kind] = [.savings, .checking, .creditCard, .cash]

    private var etiquetaDelSaldo: String {
        guard let fechaDelSaldo else { return L10n.Importar24.balanceNoDate }
        return L10n.Importar24.balanceOn(fechaDelSaldo)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text(L10n.Importar24.accountTitle)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.thPrimaryText)
                .accessibilityAddTraits(.isHeader)
            campo(L10n.Importar24.accountName) {
                TextField(Importar24Guardado.CuentaPropuesta.nombreSugerido(tipo), text: $nombre)
                    .textInputAutocapitalization(.words)
                    .accessibilityLabel(L10n.Importar24.accountName)
                    .accessibilityIdentifier("importar24_account_name")
            }
            campo(L10n.Importar24.accountKind) {
                Picker(L10n.Importar24.accountKind, selection: $tipo) {
                    ForEach(Self.tipos, id: \.self) { tipo in
                        Text(Importar24Guardado.CuentaPropuesta.nombreSugerido(tipo)).tag(tipo)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .tint(theme.accentText)
                .accessibilityLabel(L10n.Importar24.accountKind)
                .accessibilityIdentifier("importar24_account_kind")
            }
            campo(etiquetaDelSaldo) {
                HStack(spacing: DS.Spacing.sm) {
                    Text(CurrencyCode(rawValue: moneda)?.symbol ?? moneda)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thSecondaryText)
                        .accessibilityHidden(true)
                    TextField(etiquetaDelSaldo,
                              text: $saldo, prompt: Text(verbatim: "0.00"))
                        .keyboardType(.numbersAndPunctuation)
                        .accessibilityIdentifier("importar24_account_balance")
                }
            }
            Text(L10n.Importar24.balanceHelp)
                .font(DS.Typography.caption)
                .foregroundStyle(.thSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
                .strokeBorder(theme.accent, lineWidth: 2)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("importar24_account_card")
    }

    private func campo<Contenido: View>(_ titulo: String, @ViewBuilder contenido: () -> Contenido) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(titulo)
                .font(DS.Typography.labelSmall)
                .foregroundStyle(.thSecondaryText)
                .accessibilityHidden(true)
            contenido()
                .frame(minHeight: 44)
                .padding(.horizontal, DS.Spacing.md)
                .background(theme.background.opacity(0.6),
                            in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
        }
    }
}

/// Las filas de un Excel o CSV, por día. Entran todas: la importación de tablas no pasa por la Bandeja.
struct Importar24FilasDeTabla: View {
    let filas: [Importar24Guardado.FilaDeTabla]

    var body: some View {
        let dias = Dictionary(grouping: filas) { Calendar.current.startOfDay(for: $0.fecha) }
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            Text(L10n.Importar24.tableAllRows)
                .font(DS.Typography.caption)
                .foregroundStyle(.thSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(dias.keys.sorted(by: >), id: \.self) { dia in
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    Text(dia.formatted(.dateTime.day().month(.wide)))
                        .font(DS.Typography.caption.weight(.semibold))
                        .foregroundStyle(.thSecondaryText)
                        .textCase(.uppercase)
                        .accessibilityAddTraits(.isHeader)
                    VStack(spacing: 0) {
                        ForEach(dias[dia] ?? []) { fila in
                            AdaptiveRowStack {
                                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                                    Text(fila.nota)
                                        .font(DS.Typography.body)
                                        .foregroundStyle(.thPrimaryText)
                                    Text(fila.categoria)
                                        .font(DS.Typography.labelSmall)
                                        .foregroundStyle(.thSecondaryText)
                                }
                            } trailing: {
                                AmountText(value: fila.monto, currencyCode: fila.moneda, font: DS.Typography.bodyBold)
                            }
                            .padding(.vertical, DS.Spacing.sm)
                            .padding(.horizontal, DS.Spacing.md)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
                }
            }
        }
        .accessibilityIdentifier("importar24_table_rows")
    }
}

// MARK: - Listo

struct Importar24Listo: View {
    let resultado: Importar24Guardado.Resultado
    let alIrAlPanel: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                VStack(spacing: DS.Spacing.lg) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(DS.Typography.amountLarge)
                        .foregroundStyle(DS.Semantic.successForeground)
                        .padding(.top, DS.Spacing.xl)
                        .accessibilityHidden(true)
                    Text(L10n.Importar24.doneTitle)
                        .font(DS.Typography.title)
                        .foregroundStyle(.thPrimaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("importar24_done_title")
                    Text(resultado.destino == .guardar
                         ? L10n.Importar24.doneSaved(account: resultado.cuenta, count: resultado.registros)
                         : L10n.Importar24.doneInbox(account: resultado.cuenta, count: resultado.registros))
                        .font(DS.Typography.body)
                        .foregroundStyle(.thSecondaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("importar24_done_body")
                    Label(L10n.Importar24.doneStep, systemImage: "checkmark")
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thPrimaryText)
                        .padding(DS.Spacing.md)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
                }
                .padding(.horizontal, DS.Spacing.lg)
                .frame(maxWidth: DS.Adaptive.readableWidth)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaBar(edge: .bottom) {
                YalaPrimaryButton(L10n.Importar24.goToPanel, icon: "chevron.right", action: alIrAlPanel)
                    .accessibilityIdentifier("importar24_go_panel")
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.sm)
                    .frame(maxWidth: DS.Adaptive.readableWidth)
                    .frame(maxWidth: .infinity)
            }
            if !reduceMotion {
                ConfettiView()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .onAppear {
            DS.Haptic.success()
            UIAccessibility.post(notification: .announcement, argument: L10n.Importar24.doneTitle)
        }
    }
}
