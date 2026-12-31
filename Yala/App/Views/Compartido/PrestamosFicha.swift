//
//  PrestamosFicha.swift
//  Yala
//
//  Préstamos con personas (2.4, A1): lo que la ficha de una persona enseña de sus préstamos — el desglose bajo la cifra,
//  «Le presté» / «Me prestó», «Registrar abono», «Recordarle» y la fecha para devolver. La lógica vive en
//  `PrestamosLogic`; aquí se leen los pagos del grupo de dos de la persona y se pintan.
//

import SwiftData
import SwiftUI

/// Los pagos de la persona en su grupo de dos, leídos para `PrestamosLogic`.
enum PrestamosFichaDatos {
    /// Los pagos CONFIRMADOS entre tú y la persona. Uno sin confirmar todavía no movió dinero.
    static func pagos(settlements: [SplitSettlement], myMemberID: String?,
                      personMemberIDs: Set<String>) -> [PrestamosLogic.Pago] {
        guard let me = myMemberID else { return [] }
        return settlements.compactMap { pago in
            guard !pago.isDeleted, pago.isConfirmed else { return nil }
            let deMi = pago.fromMemberID == me && personMemberIDs.contains(pago.toMemberID)
            let deEl = pago.toMemberID == me && personMemberIDs.contains(pago.fromMemberID)
            guard deMi || deEl else { return nil }
            return PrestamosLogic.Pago(
                id: pago.id, deMi: deMi, montoCentimos: PrestamosLogic.centimos(pago.amount),
                divisa: pago.currencyCode, fecha: pago.date, esPrestamo: pago.isLoan,
                fechaAcordada: pago.loanDueDate, recordarme: pago.loanRemindMe, nota: pago.note)
        }
    }

    static func fechaCorta(_ fecha: Date) -> String {
        fecha.formatted(.dateTime.day().month(.abbreviated).locale(LanguageManager.resolved.locale))
    }

    /// `paraMandar`: va en la imagen que recibe la otra persona, en una notificación o en un aviso que se guarda, y lleva la
    /// cifra aunque el ojo esté cerrado (el aviso guardado se tapa al pintarlo).
    static func dinero(_ centimos: Int, _ divisa: String, paraMandar: Bool = false) -> String {
        AmountPrivacy.text(
            YalaFormatterStatic.currency(value: PrestamosLogic.monto(abs(centimos)), currencyCode: divisa, forceFullPrecision: true),
            hidden: !paraMandar && AmountPrivacy.ojoCerrado
        )
    }
}

/// El bloque de préstamos de la ficha, bajo la cifra grande.
struct PrestamosFichaBloque: View {
    let persona: String
    let prestamos: [PrestamosLogic.Prestamo]
    /// El saldo con la persona por moneda, con signo (positivo si te debe): el de la cifra grande.
    let netoPorDivisa: [String: Int]
    /// La persona comparte además grupos: el resto se llama «Lo demás» y no «Sin grupo».
    let tieneOtrosGrupos: Bool
    let puedeAnotar: Bool
    let onNuevo: (PrestamosLogic.Sentido) -> Void
    let onAbono: (PrestamosLogic.Prestamo) -> Void
    let onRecordarle: (PrestamosLogic.Prestamo) -> Void
    let onFecha: (PrestamosLogic.Prestamo) -> Void
    /// Qué parte pinta. En «Gastos» el resumen va en la cabecera y las acciones bajo la fila de «Nuevo gasto», como en
    /// la maqueta; en «Saldos», que no tiene esa fila, todo junto.
    var parte: Parte = .todo

    enum Parte { case todo, resumen, acciones }

    @Environment(\.yalaTheme) private var theme

    private var abiertos: [PrestamosLogic.Prestamo] { prestamos.filter { !$0.estaLiquidado } }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            if parte != .acciones {
                ForEach(Array(netoPorDivisa.keys.sorted()), id: \.self) { divisa in
                    desglose(divisa)
                }
                if let principal = abiertos.first {
                    progreso(principal)
                }
            }
            if parte != .resumen, let principal = abiertos.first {
                fecha(principal)
            }
            if parte != .resumen, puedeAnotar { botones }
            if parte != .resumen, let principal = abiertos.first {
                Text(PrestamosTexto.notaSaldo(
                    teDeben: principal.sentido == .lePreste,
                    monto: PrestamosFichaDatos.dinero(principal.pendienteCentimos, principal.divisa)))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(parte == .acciones ? "prestamos_acciones" : "prestamos_bloque")
    }

    @ViewBuilder
    private func desglose(_ divisa: String) -> some View {
        let lineas = PrestamosLogic.desglose(
            netoCentimos: netoPorDivisa[divisa] ?? 0, divisa: divisa, prestamos: prestamos)
        if !lineas.isEmpty {
            VStack(spacing: DS.Spacing.xs) {
                ForEach(lineas) { linea in
                    AdaptiveRowStack {
                        Text(titulo(linea))
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.secondary)
                    } trailing: {
                        Text(PrestamosFichaDatos.dinero(linea.centimos, linea.divisa))
                            .font(DS.Typography.subheadline.monospacedDigit())
                            .foregroundStyle(.primary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("prestamos_desglose")
        }
    }

    private func titulo(_ linea: PrestamosLogic.LineaDesglose) -> String {
        switch linea.tipo {
        case .prestamo(let prestamo): PrestamosTexto.prestamoDel(PrestamosFichaDatos.fechaCorta(prestamo.fecha))
        case .resto: tieneOtrosGrupos ? PrestamosTexto.restoOtros : PrestamosTexto.restoSinGrupo
        }
    }

    private func progreso(_ prestamo: PrestamosLogic.Prestamo) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            if prestamo.abonadoCentimos > 0 {
                Text(PrestamosTexto.abono(
                    deEl: prestamo.sentido == .lePreste,
                    abonado: PrestamosFichaDatos.dinero(prestamo.abonadoCentimos, prestamo.divisa),
                    total: PrestamosFichaDatos.dinero(prestamo.montoCentimos, prestamo.divisa)))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("prestamos_abonado")
            }
            PrestamoBarra(fraccion: prestamo.fraccionAbonada)
        }
    }

    private func fecha(_ prestamo: PrestamosLogic.Prestamo) -> some View {
        Button { onFecha(prestamo) } label: {
            AdaptiveRowStack {
                Text(PrestamosTexto.fechaParaDevolver)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.primary)
            } trailing: {
                Text(prestamo.fechaAcordada.map { PrestamosFichaDatos.fechaCorta($0) } ?? PrestamosTexto.sinFecha)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!puedeAnotar || prestamo.sentido != .lePreste)
        .accessibilityIdentifier("prestamos_fecha")
    }

    private var botones: some View {
        VStack(spacing: DS.Spacing.sm) {
            ViewThatFits {
                HStack(spacing: DS.Spacing.sm) { botonNuevo(.lePreste); botonNuevo(.mePresto) }
                VStack(spacing: DS.Spacing.sm) { botonNuevo(.lePreste); botonNuevo(.mePresto) }
            }
            if let principal = abiertos.first {
                ViewThatFits {
                    HStack(spacing: DS.Spacing.sm) { botonAbono(principal); botonRecordarle(principal) }
                    VStack(spacing: DS.Spacing.sm) { botonAbono(principal); botonRecordarle(principal) }
                }
            }
        }
    }

    private func botonNuevo(_ sentido: PrestamosLogic.Sentido) -> some View {
        PrestamoBoton(
            titulo: sentido == .lePreste ? PrestamosTexto.lePreste : PrestamosTexto.mePresto,
            icono: sentido == .lePreste ? "arrow.up.right" : "arrow.down.left",
            id: sentido == .lePreste ? "prestamos_le_preste" : "prestamos_me_presto"
        ) { onNuevo(sentido) }
    }

    private func botonAbono(_ prestamo: PrestamosLogic.Prestamo) -> some View {
        PrestamoBoton(titulo: PrestamosTexto.registrarAbono, icono: "plus.circle", id: "prestamos_abono") {
            onAbono(prestamo)
        }
    }

    @ViewBuilder
    private func botonRecordarle(_ prestamo: PrestamosLogic.Prestamo) -> some View {
        if prestamo.sentido == .lePreste {
            PrestamoBoton(titulo: PrestamosTexto.recordarle, icono: "square.and.arrow.up", id: "prestamos_recordarle") {
                onRecordarle(prestamo)
            }
        }
    }
}

/// Un botón del bloque: superficie sólida dentro del scroll (`contentControlFill`), sin vidrio.
private struct PrestamoBoton: View {
    let titulo: String
    let icono: String
    let id: String
    let action: () -> Void

    var body: some View {
        Button {
            DS.Haptic.selection()
            action()
        } label: {
            Label(titulo, systemImage: icono)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, DS.Spacing.md)
                .contentControlFill(Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

/// La barra de lo abonado: el relleno va en el overlay del carril (`swiftui-ds.md`, iPhone Duo).
struct PrestamoBarra: View {
    let fraccion: Double
    @Environment(\.yalaTheme) private var theme

    var body: some View {
        Capsule()
            .fill(Color.secondary.opacity(0.2))
            .frame(height: 6)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(theme.accent)
                        .frame(width: proxy.size.width * max(0, min(1, fraccion)))
                }
            }
            .accessibilityElement()
            .accessibilityValue(Text(fraccion, format: .percent.precision(.fractionLength(0))))
            .accessibilityIdentifier("prestamos_barra")
    }
}

// MARK: - Modelo de la ficha

/// Lo que la ficha sabe de los préstamos con la persona: su grupo de dos, los pagos y quién eres.
@MainActor
struct PrestamosFichaModelo {
    let persona: String
    let group: SplitGroup
    let viewModel: GroupDetailViewModel
    let personMemberIDs: Set<String>
    let puedeAnotar: Bool

    var groupKey: String { group.cloudKitZoneID }
    var divisa: String { group.currencyCode }
    var prestamos: [PrestamosLogic.Prestamo] {
        PrestamosLogic.prestamos(PrestamosFichaDatos.pagos(
            settlements: viewModel.settlements, myMemberID: viewModel.currentMemberID,
            personMemberIDs: personMemberIDs))
    }
    /// El miembro de la persona en su grupo de dos (el de la persona, no el tuyo).
    var personMemberID: String? { personMemberIDs.sorted().first }
    /// Tu nombre tal como lo ve la persona: la imagen habla en tercera persona.
    var miNombre: String { viewModel.currentUserMember?.displayName ?? "" }

    func settlement(_ id: UUID) -> SplitSettlement? {
        viewModel.settlements.first { !$0.isDeleted && $0.id == id }
    }

    /// El bloque sale con «Todos», con «Sin grupo» y con el grupo de dos; con otro grupo elegido, no es suyo.
    static func muestra(filter: CompartidoPersonDetailLogic.Filter, personKey: String) -> Bool {
        switch filter {
        case .all, .noGroup: true
        case .group(let key): key == personKey
        }
    }
}

/// Qué hoja de préstamos abrir.
enum PrestamosFichaHoja: Identifiable {
    case alta(groupKey: String, sentido: PrestamosLogic.Sentido)
    case abono(groupKey: String, prestamo: PrestamosLogic.Prestamo)
    case fecha(groupKey: String, prestamo: PrestamosLogic.Prestamo)
    case imagen(groupKey: String, prestamo: PrestamosLogic.Prestamo)

    var groupKey: String {
        switch self {
        case .alta(let key, _), .abono(let key, _), .fecha(let key, _), .imagen(let key, _): key
        }
    }

    var id: String {
        switch self {
        case .alta(_, let sentido): "alta-\(sentido.rawValue)"
        case .abono(_, let prestamo): "abono-\(prestamo.id)"
        case .fecha(_, let prestamo): "fecha-\(prestamo.id)"
        case .imagen(_, let prestamo): "imagen-\(prestamo.id)"
        }
    }
}
