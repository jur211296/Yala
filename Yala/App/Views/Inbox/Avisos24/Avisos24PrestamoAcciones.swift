//
//  Avisos24PrestamoAcciones.swift
//  Yala
//
//  Las dos acciones del recordatorio de un préstamo en Bandeja › Avisos (card YAL-127): «Mandarle recordatorio» abre la
//  imagen para compartir y «Mover fecha» la hoja de la fecha acordada, las mismas de la ficha de la persona. El aviso
//  sigue abriendo la ficha al tocarlo.
//
//  Solo salen con el préstamo todavía por cobrar: saldado o borrado, la tarjeta queda sin acciones, como las demás. Si ya
//  no puedes anotar con esa persona, queda solo «Mandarle recordatorio», como en su ficha.
//

import SwiftData
import SwiftUI
import UserNotifications

// MARK: - El préstamo de un aviso

@MainActor
enum Avisos24Prestamo {

    /// Lo que piden las hojas de préstamos: la ficha de la persona y el préstamo del aviso.
    struct Abierto {
        let ficha: PrestamosFichaModelo
        let prestamo: PrestamosLogic.Prestamo

        var acciones: [Avisos24PrestamoAccion] { ficha.puedeAnotar ? [.recordar, .moverFecha] : [.recordar] }
    }

    /// El préstamo de un aviso guardado, por su id (`GroupSettlementReminderService.idPrestamo`). `nil` si es otro aviso.
    nonisolated static func id(de aviso: AvisoGuardado24) -> UUID? {
        let prefijo = "prestamo-"
        guard aviso.tipo == .prestamoPersona, aviso.id.hasPrefix(prefijo) else { return nil }
        return UUID(uuidString: String(aviso.id.dropFirst(prefijo.count)))
    }

    /// El préstamo del aviso tal como está ahora, si aún te lo deben.
    static func abierto(de aviso: AvisoGuardado24, context: ModelContext) -> Abierto? {
        guard let id = id(de: aviso) else { return nil }
        do {
            var pago = FetchDescriptor<SplitSettlement>(predicate: #Predicate<SplitSettlement> { $0.id == id && $0.isLoan })
            pago.fetchLimit = 1
            guard let zona = try context.fetch(pago).first(where: { !$0.isDeleted })?.groupZoneID else { return nil }
            let grupos = FetchDescriptor<SplitGroup>(predicate: #Predicate<SplitGroup> { $0.cloudKitZoneID == zona })
            guard let grupo = try context.fetch(grupos).first(where: { !$0.isDeleted && !$0.isHiddenForAll && $0.isPerson }) else {
                return nil
            }
            let modelo = GroupDetailViewModel(group: grupo)
            modelo.setContext(context)
            guard let yo = modelo.currentUserMember else { return nil }
            let otros = modelo.members.filter { $0.id != yo.id }
            let ficha = PrestamosFichaModelo(
                persona: otros.first?.displayName ?? grupo.name, group: grupo, viewModel: modelo,
                personMemberIDs: Set(otros.map { $0.id.uuidString }),
                puedeAnotar: modelo.canRecordNewEntries && !grupo.isMigratedFrozen)
            guard let prestamo = ficha.prestamos.first(where: { $0.id == id }),
                  prestamo.sentido == .lePreste, !prestamo.estaLiquidado else { return nil }
            return Abierto(ficha: ficha, prestamo: prestamo)
        } catch {
            #if DEBUG
            print("Avisos24Prestamo: Error: \(error)")
            #endif
            return nil
        }
    }

    /// Con la fecha movida (o sin recordatorio), el aviso de hoy ya no toca.
    nonisolated static func yaNoToca(_ prestamo: PrestamosLogic.Prestamo?, ahora: Date = .now) -> Bool {
        guard let prestamo else { return true }
        return !PrestamosLogic.avisoVencido(prestamo, ahora: ahora)
    }

    /// Fuera de la Bandeja y del Centro de notificaciones. El aviso de la fecha nueva lleva el mismo id (el del préstamo):
    /// con el viejo todavía ahí, no se apuntaría.
    static func retirar(_ aviso: AvisoGuardado24) {
        Avisos24Envio.descartar(aviso.id)
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [aviso.id])
    }
}

// MARK: - Los botones

/// Qué se tocó en la tarjeta de un préstamo.
nonisolated enum Avisos24PrestamoAccion: String, Sendable {
    case recordar, moverFecha
}

/// La tarjeta del aviso de un préstamo: la fila de siempre y, con el préstamo por cobrar, sus botones debajo.
struct Avisos24FilaPrestamo: View {
    let aviso: AvisoGuardado24
    let ahora: Date
    let onOpen: () -> Void
    let onHoja: (Avisos24PrestamoHoja) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @State private var acciones: [Avisos24PrestamoAccion] = []

    var body: some View {
        VStack(spacing: DS.Spacing.none) {
            Avisos24Fila(aviso: aviso, ahora: ahora, enTarjeta: false, onOpen: onOpen)
            if !acciones.isEmpty {
                // Lado a lado si caben en una línea, el primero con su ancho y el segundo con el resto; si no (texto
                // grande, idiomas largos), uno debajo del otro.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: DS.Spacing.sm) { botones(enFila: acciones.count > 1) }
                    VStack(spacing: DS.Spacing.sm) { botones(enFila: false) }
                }
                .padding(.horizontal, DS.ListRow.paddingH)
                .padding(.bottom, DS.ListRow.paddingV)
            }
        }
        .modifier(Avisos24Tarjeta(leido: aviso.leido))
        .onAppear(perform: medir)
        .onChange(of: SessionState.shared.dataVersion) { medir() }
    }

    private func medir() {
        acciones = Avisos24Prestamo.abierto(de: aviso, context: modelContext)?.acciones ?? []
    }

    /// Se relee al tocar: pudo saldarse o borrarse con la tarjeta a la vista, y entonces los botones se van.
    private func tocar(_ accion: Avisos24PrestamoAccion) {
        guard let abierto = Avisos24Prestamo.abierto(de: aviso, context: modelContext),
              abierto.acciones.contains(accion) else {
            DS.Haptic.warning()
            medir()
            return
        }
        DS.Haptic.selection()
        AvisosGuardados24Almacen.marcarLeido(aviso.id)
        onHoja(Avisos24PrestamoHoja(aviso: aviso, abierto: abierto, accion: accion))
    }

    @ViewBuilder private func botones(enFila: Bool) -> some View {
        ForEach(acciones, id: \.self) { accion in
            switch accion {
            case .recordar:
                boton(PrestamosTexto.mandarRecordatorio, tinta: theme.onAccent, relleno: theme.accent, accion: accion)
                    .fixedSize(horizontal: enFila, vertical: false)
            case .moverFecha:
                boton(PrestamosTexto.moverFecha, tinta: theme.accentText, relleno: theme.accent.opacity(0.12), accion: accion)
            }
        }
    }

    /// `.plain` cada uno: dos botones en una fila de `List` con el estilo automático se reparten mal el toque en el
    /// iPhone.
    private func boton(_ titulo: String, tinta: Color, relleno: Color, accion: Avisos24PrestamoAccion) -> some View {
        Button { tocar(accion) } label: {
            Text(titulo)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(tinta)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Spacing.sm)
                .padding(.horizontal, DS.Spacing.md)
                .background(Capsule().fill(relleno))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("avisos24_prestamo_\(accion.rawValue)")
    }
}

// MARK: - Las hojas

/// La hoja de una acción, con lo que necesita ya leído.
struct Avisos24PrestamoHoja: Identifiable {
    let aviso: AvisoGuardado24
    let abierto: Avisos24Prestamo.Abierto
    let accion: Avisos24PrestamoAccion

    var id: String { "\(aviso.id)-\(accion.rawValue)" }

    var ruta: PrestamosFichaHoja {
        switch accion {
        case .recordar: .imagen(groupKey: abierto.ficha.groupKey, prestamo: abierto.prestamo)
        case .moverFecha: .fecha(groupKey: abierto.ficha.groupKey, prestamo: abierto.prestamo)
        }
    }
}

/// Presenta la hoja sobre la Bandeja. Aparte de `InboxView`: su cadena de hojas ya está al límite de lo que compila el CI.
struct Avisos24PrestamoHojas: ViewModifier {
    @Binding var hoja: Avisos24PrestamoHoja?
    @State private var movido: AvisoGuardado24?

    func body(content: Content) -> some View {
        content.sheet(item: $hoja, onDismiss: retirarMovido) { hoja in
            PrestamosHojaRouter(hoja: hoja.ruta, ficha: hoja.abierto.ficha) { guardado(hoja) }
        }
    }

    /// La ficha se relee antes de volver: el router reprograma el aviso con lo que ella diga.
    private func guardado(_ hoja: Avisos24PrestamoHoja) {
        let ficha = hoja.abierto.ficha
        ficha.viewModel.loadData()
        let prestamo = ficha.prestamos.first { $0.id == hoja.abierto.prestamo.id }
        movido = Avisos24Prestamo.yaNoToca(prestamo) ? hoja.aviso : nil
    }

    /// Con la hoja ya cerrada: retirar el aviso puede vaciar la lista de la que cuelga.
    private func retirarMovido() {
        guard let aviso = movido else { return }
        movido = nil
        Avisos24Prestamo.retirar(aviso)
    }
}
