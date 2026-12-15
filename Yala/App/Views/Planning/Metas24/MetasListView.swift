//
//  MetasListView.swift
//  Yala
//
//  El chip Metas de Planificación (Metas 2.4, lote P06): lo que llevas en tus metas, lo que hay sin asignar en las
//  cuentas que las llenan, cada meta con cuándo llegas, las cuentas con su saldo y su TREA, y las cumplidas. Todo sale
//  de `MetasServicio.leer`; esta vista solo pinta y abre hojas.
//

import SwiftData
import SwiftUI

/// Abrir el detalle de una meta.
struct MetaRuta: Hashable {
    let id: UUID
}

/// Las hojas de Metas, compartidas por la lista y el detalle.
enum MetaHoja: Identifiable {
    case nueva
    case editar(UUID)
    case mover(MetasCalculo.Ajuste.Tipo, meta: UUID?, cuenta: UUID?)
    case usar(UUID)
    case baja
    case interes(UUID)

    var id: String {
        switch self {
        case .nueva: return "nueva"
        case .editar(let id): return "editar-\(id)"
        case .mover(let tipo, let meta, let cuenta):
            return "mover-\(tipo.rawValue)-\(meta?.uuidString ?? "")-\(cuenta?.uuidString ?? "")"
        case .usar(let id): return "usar-\(id)"
        case .baja: return "baja"
        case .interes(let id): return "interes-\(id)"
        }
    }

    @ViewBuilder
    var vista: some View {
        switch self {
        case .nueva: MetaEditorView(goalID: nil)
        case .editar(let id): MetaEditorView(goalID: id)
        case .mover(let tipo, let meta, let cuenta): MetaMoverView(tipo: tipo, metaID: meta, cuentaID: cuenta)
        case .usar(let id): MetaUsarView(metaID: id)
        case .baja: MetaBajaView()
        case .interes(let id): CuentaInteresView(cuentaID: id)
        }
    }
}

struct MetasListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(SessionState.self) private var sessionState
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.isRootPageShown) private var isRootPageShown

    @State private var lectura: MetasServicio.Lectura?
    @State private var hoja: MetaHoja?
    @State private var recargaApuntada = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                if let lectura {
                    if lectura.leyoMal {
                        // Leer falló: no es «Sin metas» (YAL-130). Quien tiene metas creía que se habían borrado.
                        loadErrorState
                    } else if lectura.foto.filas.isEmpty {
                        emptyState(hayCuentas: !lectura.cuentas.isEmpty)
                    } else {
                        contenido(lectura)
                    }
                }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.md)
            .padding(.bottom, DS.Spacing.xxl)
        }
        .yalaScreenBackground(.panel)
        .sheet(item: $hoja, onDismiss: reload) { $0.vista }
        .navigationDestination(for: MetaRuta.self) { ruta in
            MetaDetailView(metaID: ruta.id)
                .announcesShownInDetailColumn()
        }
        .onAppear(perform: reload)
        .modifier(RecargaApuntadaAlVolver(
            dataVersion: sessionState.dataVersion, paginaVisible: isRootPageShown,
            recargaApuntada: $recargaApuntada, recargar: reload))
    }

    // MARK: - Partes

    private var loadErrorState: some View {
        YalaEmptyState(
            icon: "exclamationmark.triangle",
            title: Metas24Text.loadErrorTitle,
            message: Metas24Text.loadErrorMessage,
            actionTitle: L10n.Action.retry,
            action: reload,
            actionAccessibilityIdentifier: "metas_load_error_retry"
        )
        .frame(maxWidth: .infinity)
        .padding(.top, DS.Spacing.xxl)
    }

    private func emptyState(hayCuentas: Bool) -> some View {
        YalaEmptyState(
            icon: "target",
            title: hayCuentas ? Metas24Text.emptyTitle : Metas24Text.noAccountsTitle,
            message: hayCuentas ? Metas24Text.emptyMessage : Metas24Text.noAccountsMessage,
            actionTitle: hayCuentas ? Metas24Text.add : nil,
            action: hayCuentas ? { hoja = .nueva } : nil,
            actionAccessibilityIdentifier: "metas_empty_add_button"
        )
        .frame(maxWidth: .infinity)
        .padding(.top, DS.Spacing.xxl)
    }

    @ViewBuilder
    private func contenido(_ lectura: MetasServicio.Lectura) -> some View {
        let foto = lectura.foto
        let activas = foto.filas.filter { !$0.cumplida }
        let cumplidas = foto.filas.filter(\.cumplida)

        hero(foto)
        if let baja = foto.baja, let cuenta = lectura.cuenta(baja.cuenta) {
            avisoBaja(baja, cuenta: cuenta)
        }
        if let (cuenta, monto) = mayorSinAsignar(lectura) {
            avisoSinAsignar(cuenta: cuenta, monto: monto)
        }
        if !activas.isEmpty {
            SectionBox(title: Metas24Text.sectionGoals) {
                filas(activas, cuentas: lectura)
            }
        }
        cuentasSection(lectura)
        if !cumplidas.isEmpty {
            SectionBox(title: Metas24Text.sectionDone) {
                filas(cumplidas, cuentas: lectura)
            }
        }
        VStack(spacing: DS.Spacing.sm) {
            YalaPrimaryButton(Metas24Text.add, icon: "plus") { hoja = .nueva }
                .accessibilityIdentifier("metas_add_button")
        }
    }

    /// «En tus metas S/ 13,700 de S/ 55,000 · Metas: 3 · Este mes apartaste el 21 % de lo que entró». Una línea por divisa.
    private func hero(_ foto: MetasServicio.Foto) -> some View {
        let porDivisa = Dictionary(grouping: foto.filas, by: \.divisa)
        return VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text(Metas24Text.heroLabel)
                .font(DS.Typography.label)
                .foregroundStyle(.secondary)
            ForEach(porDivisa.keys.sorted(), id: \.self) { divisa in
                let filas = porDivisa[divisa] ?? []
                let actual = filas.reduce(0) { $0 + $1.actual }
                let objetivo = filas.reduce(0) { $0 + $1.objetivo }
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    AmountText(value: actual, currencyCode: divisa, font: DS.Typography.panelHeroAmount, animatesValue: true)
                        .accessibilityIdentifier("metas_hero_amount")
                    ProgressView(value: objetivo > 0 ? min(1, actual / objetivo) : 0)
                        .accessibilityHidden(true)
                    Text(Metas24Text.heroOf(appPreferences.currency(objetivo, currencyCode: divisa)))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Text(heroPie(foto))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("metas_hero_rate")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func heroPie(_ foto: MetasServicio.Foto) -> String {
        var partes = [Metas24Text.heroCount(foto.filas.count)]
        if let tasa = foto.tasaDeAhorro { partes.append(Metas24Text.heroRate(Metas24Text.percent(tasa))) }
        return partes.joined(separator: " · ")
    }

    private func avisoBaja(_ baja: MetasCalculo.Baja, cuenta: Account) -> some View {
        Button { hoja = .baja } label: {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(Metas24Text.dropNotice(
                    appPreferences.currency(MetasCalculo.importe(baja.faltan), currencyCode: cuenta.currencyCode,
                                            forceFullPrecision: true),
                    cuenta.name))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                Text(Metas24Text.dropAction + " ›")
                    .font(DS.Typography.label)
                    .foregroundStyle(Color.hotPink)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DS.Spacing.lg)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .solidCard()
        .accessibilityIdentifier("metas_drop_notice")
    }

    private func avisoSinAsignar(cuenta: Account, monto: Int64) -> some View {
        Button { hoja = .mover(.agregar, meta: nil, cuenta: cuenta.shortcutID) } label: {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(Metas24Text.unassigned(
                    appPreferences.currency(MetasCalculo.importe(monto), currencyCode: cuenta.currencyCode,
                                            forceFullPrecision: true),
                    cuenta.name))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                Text(Metas24Text.unassignedAction + " ›")
                    .font(DS.Typography.label)
                    .foregroundStyle(.tint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DS.Spacing.lg)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .solidCard()
        .accessibilityIdentifier("metas_unassigned_notice")
    }

    @ViewBuilder
    private func filas(_ filas: [MetasServicio.Fila], cuentas: MetasServicio.Lectura) -> some View {
        ForEach(filas) { fila in
            NavigationLink(value: MetaRuta(id: fila.id)) {
                MetaFilaView(fila: fila, cuentas: fila.porCuenta.compactMap { cuentas.cuenta($0.cuenta)?.name })
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("metas_row")
            if fila.id != filas.last?.id { Divider().padding(.leading, DS.Spacing.lg) }
        }
    }

    @ViewBuilder
    private func cuentasSection(_ lectura: MetasServicio.Lectura) -> some View {
        let cuentas = cuentasDeMetas(lectura)
        if !cuentas.isEmpty {
            SectionBox(title: Metas24Text.sectionAccounts) {
                ForEach(cuentas, id: \.shortcutID) { cuenta in
                    Button { hoja = .interes(cuenta.shortcutID) } label: {
                        cuentaFila(cuenta, foto: lectura.foto)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("metas_account_row")
                    if cuenta.shortcutID != cuentas.last?.shortcutID { Divider().padding(.leading, DS.Spacing.lg) }
                }
            }
        }
    }

    private func cuentaFila(_ cuenta: Account, foto: MetasServicio.Foto) -> some View {
        let saldo = MetasCalculo.importe(foto.saldos[cuenta.shortcutID] ?? 0)
        let libre = foto.sinAsignar[cuenta.shortcutID] ?? 0
        var detalle = [Metas24Text.accountBalance(appPreferences.currency(saldo, currencyCode: cuenta.currencyCode))]
        if let trea = cuenta.annualYieldRate, trea > 0 { detalle.append(Metas24Text.accountRate(Metas24Text.percent(trea))) }
        return AdaptiveRowStack {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(cuenta.name)
                    .font(DS.Typography.label)
                Text(detalle.joined(separator: " · "))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
            }
        } trailing: {
            if libre > 0 {
                Text(Metas24Text.accountUnassigned(
                    appPreferences.currency(MetasCalculo.importe(libre), currencyCode: cuenta.currencyCode)))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(DS.Spacing.lg)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Datos

    private func cuentasDeMetas(_ lectura: MetasServicio.Lectura) -> [Account] {
        var vistas = Set<UUID>()
        return lectura.foto.metas.flatMap(\.cuentas).compactMap { id in
            guard vistas.insert(id).inserted else { return nil }
            return lectura.cuenta(id)
        }
    }

    /// La cuenta con más dinero sin meta, para el aviso de «Repartir».
    private func mayorSinAsignar(_ lectura: MetasServicio.Lectura) -> (Account, Int64)? {
        let candidata = lectura.foto.sinAsignar
            .filter { $0.value > 0 }
            .max { ($0.value, $1.key.uuidString) < ($1.value, $0.key.uuidString) }
        guard let candidata, let cuenta = lectura.cuenta(candidata.key) else { return nil }
        return (cuenta, candidata.value)
    }

    private func reload() {
        lectura = MetasServicio.leer(context: modelContext)
    }
}

/// Una meta en la lista: iniciales, nombre, «S/ 7,400 de S/ 12,000 · A tu ritmo llegas en sep 2027», barra y cuentas.
struct MetaFilaView: View {
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    let fila: MetasServicio.Fila
    let cuentas: [String]

    var body: some View {
        HStack(alignment: .top, spacing: DS.Spacing.md) {
            // Decorativo (VoiceOver lo salta) y en un círculo fijo: con texto de accesibilidad las iniciales no cabían y
            // salían como «…». Se quedan en una línea y encogen.
            Text(MetaFilaTexto.iniciales(fila.nombre))
                .font(DS.Typography.label)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(theme.onFill(Color(hex: fila.colorHex)))
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color(hex: fila.colorHex)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(fila.nombre)
                    .font(DS.Typography.label)
                    .lineLimit(2)
                Text(Metas24Text.rowOf(
                    appPreferences.currency(fila.actual, currencyCode: fila.divisa),
                    appPreferences.currency(fila.objetivo, currencyCode: fila.divisa))
                     + " · " + MetaFilaTexto.subtitulo(fila, dinero: { appPreferences.currency($0, currencyCode: fila.divisa) }))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("metas_row_subtitle")
                ProgressView(value: fila.progreso)
                    .tint(fila.cumplida ? Color.secondary : theme.accent)
                    .accessibilityHidden(true)
                if !cuentas.isEmpty {
                    Text(cuentas.joined(separator: " · "))
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
        .padding(DS.Spacing.lg)
        .accessibilityElement(children: .combine)
    }
}

/// Los textos de una fila de meta, aparte para probarlos sin vista.
enum MetaFilaTexto {
    static func iniciales(_ nombre: String) -> String {
        let palabras = nombre.split(whereSeparator: \.isWhitespace).prefix(2)
        let letras = palabras.compactMap(\.first).map { String($0).uppercased() }.joined()
        return letras.isEmpty ? "·" : letras
    }

    /// Cumplida · sin fecha (cuándo llegas a tu ritmo) · con fecha (a tiempo o cuánto falta al mes).
    static func subtitulo(_ fila: MetasServicio.Fila, dinero: (Double) -> String, calendar: Calendar = .current) -> String {
        if fila.cumplida { return Metas24Text.rowDone }
        guard let fecha = fila.fechaObjetivo else {
            guard let llegas = fila.llegas else { return Metas24Text.rowNever }
            return Metas24Text.rowArrives(Metas24Text.month(llegas))
        }
        let mesObjetivo = MetasCalculo.Mes.de(fecha, calendar: calendar)
        if let llegas = fila.llegas, llegas <= mesObjetivo {
            return Metas24Text.rowOnTime(Metas24Text.month(llegas))
        }
        return Metas24Text.rowShort(dinero(fila.necesitasAlMes ?? 0), Metas24Text.month(mesObjetivo))
    }
}
