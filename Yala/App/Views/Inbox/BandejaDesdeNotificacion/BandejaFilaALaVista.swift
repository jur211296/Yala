//
//  BandejaFilaALaVista.swift
//  Yala
//
//  Tocar la notificación de algo que está en la Bandeja (el movimiento del banco o el pago automático) abre la Bandeja con
//  ESA fila a la vista, no la hoja del registro suelto (card YAL-364, pedido de Jürgen del 10-dic-2026). Desde la hoja de
//  un solo registro no se pueden unir dos que son el mismo gasto, y era fácil aprobar uno sin unir el otro. Ahora la lista
//  se desplaza hasta la fila y la resalta unos segundos; para VoiceOver, el foco va a esa fila.
//
//  La búsqueda del movimiento que aún no llegó (`BusquedaAvisoBanco`) no cambia: cuando llega, la Bandeja pide la fila por
//  aquí en vez de abrir el registro. Si el registro ya no está pendiente, no se pide nada y queda la Bandeja.
//

import SwiftData
import SwiftUI

/// Lo puro: qué fila de la lista contiene un borrador y cuánto dura cada cosa.
nonisolated enum BandejaFilaALaVistaLogica {

    /// Cuánto se ve el resalte (segundos).
    static let duracionResalte: Double = 4

    /// Cuánto espera una petición a que su fila aparezca en la lista (segundos). Pasado, se olvida: un resalte que salta
    /// mucho después del toque sorprende más de lo que ayuda.
    static let caducidadPeticion: Double = 10

    /// La segunda vuelta del desplazamiento (segundos): la primera calcula con alturas estimadas de lo que aún no se pintó
    /// y puede quedarse corta (`swiftui-ds.md`, «`scrollTo` hacia algo lejano»).
    static let segundaVuelta: Double = 0.08

    /// La fila que enseña ese borrador: la suya, o la tarjeta que lo lleva junto a otro («¿Es el mismo gasto?», «¿Es tu
    /// pago X?»). `nil` si no está en la lista.
    static func filaQueContiene<ID>(_ borrador: PersistentIdentifier,
                                    en filas: [(id: ID, borradores: [PersistentIdentifier])]) -> ID? {
        filas.first { $0.borradores.contains(borrador) }?.id
    }

    /// ¿Sigue valiendo una petición hecha en `pedidaEn`?
    static func sigueVigente(pedidaEn: Date, ahora: Date) -> Bool {
        ahora.timeIntervalSince(pedidaEn) <= caducidadPeticion
    }
}

extension InboxListItem {
    /// Los borradores que enseña la fila.
    var borradoresQueEnsena: [PersistentIdentifier] {
        switch self {
        case .draft(let draft): [draft.persistentModelID]
        case .pair(let pair): [pair.holder.persistentModelID, pair.arriving.persistentModelID]
        case .planned(let question): question.drafts.map(\.persistentModelID)
        }
    }
}

/// La petición de dejar una fila a la vista y la fila resaltada. Vive en la Bandeja (`@State`): un toque es de esa Bandeja.
@MainActor
@Observable
final class BandejaFilaALaVista {

    /// El borrador cuya fila hay que enseñar.
    private(set) var borradorPedido: PersistentIdentifier?
    private var pedidoEn: Date?

    /// La fila resaltada ahora, o `nil`.
    private(set) var resaltada: InboxListItem.ID?

    /// Cuántas veces se pidió: el desplazamiento se repite por cada toque, aunque sea el mismo borrador.
    private(set) var revision = 0

    private var apagarResalte: Task<Void, Never>?

    func pedir(_ borrador: PersistentIdentifier, ahora: Date = .now) {
        borradorPedido = borrador
        pedidoEn = ahora
        revision += 1
    }

    /// La lista la llama con sus filas. Si la petición sigue vigente y su fila ya está, resalta esa fila, suelta la
    /// petición y la devuelve para desplazarse hasta ella. Si su fila aún no está, la petición espera (hasta caducar).
    func resolver(en filas: [(id: InboxListItem.ID, borradores: [PersistentIdentifier])],
                  ahora: Date = .now) -> InboxListItem.ID? {
        guard let borrador = borradorPedido, let pedidoEn else { return nil }
        guard BandejaFilaALaVistaLogica.sigueVigente(pedidaEn: pedidoEn, ahora: ahora) else {
            soltarPeticion()
            return nil
        }
        guard let fila = BandejaFilaALaVistaLogica.filaQueContiene(borrador, en: filas) else { return nil }
        soltarPeticion()
        resaltar(fila)
        return fila
    }

    private func soltarPeticion() {
        borradorPedido = nil
        pedidoEn = nil
    }

    private func resaltar(_ fila: InboxListItem.ID) {
        resaltada = fila
        apagarResalte?.cancel()
        apagarResalte = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(BandejaFilaALaVistaLogica.duracionResalte))
            } catch { return }
            self?.resaltada = nil
        }
    }
}

/// En la lista de la Bandeja: cuando hay petición y su fila ya está, se desplaza hasta ella (sin animar con «Reducir
/// movimiento»). Se mira al aparecer la lista, al pedirse y cada vez que cambian las filas (el movimiento llegó tarde).
struct BandejaDesplazaALaFila: ViewModifier {
    let modelo: BandejaFilaALaVista
    let items: [InboxListItem]
    let proxy: ScrollViewProxy
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        content
            .onAppear { desplazarSiToca() }
            .onChange(of: modelo.revision) { _, _ in desplazarSiToca() }
            .onChange(of: items.map(\.id)) { _, _ in desplazarSiToca() }
    }

    private func desplazarSiToca() {
        let filas = items.map { (id: $0.id, borradores: $0.borradoresQueEnsena) }
        guard let fila = modelo.resolver(en: filas) else { return }
        desplazar(a: fila)
        Task { @MainActor in
            do {
                try await Task.sleep(for: .seconds(BandejaFilaALaVistaLogica.segundaVuelta))
            } catch { return }
            desplazar(a: fila)
        }
    }

    private func desplazar(a fila: InboxListItem.ID) {
        if reduceMotion {
            proxy.scrollTo(fila, anchor: .center)
        } else {
            withAnimation(DS.Animation.appear) { proxy.scrollTo(fila, anchor: .center) }
        }
    }
}

/// El resalte de la fila: un contorno del acento sobre la tarjeta, que se funde al irse (en seco con «Reducir
/// movimiento»). Para VoiceOver, el foco va a la fila al resaltarse.
struct BandejaFilaResaltada: ViewModifier {
    let activa: Bool
    let reduceMotion: Bool

    @AccessibilityFocusState private var enfocada: Bool

    func body(content: Content) -> some View {
        content
            .accessibilityFocused($enfocada)
            .overlay {
                RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
                    .strokeBorder(.thAccent, lineWidth: 2)
                    .opacity(activa ? 1 : 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .dsAnimation(DS.Animation.appear, value: activa, reduceMotion: reduceMotion)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(activa ? "inbox_fila_resaltada" : "inbox_fila")
            .onAppear { if activa { enfocada = true } }
            .onChange(of: activa) { _, nueva in if nueva { enfocada = true } }
    }
}
