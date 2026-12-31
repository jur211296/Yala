//
//  VerEnRegistros.swift
//  Yala
//
//  «Ver en Registros» desde una cuenta, una categoría o una etiqueta, como en Yala web (YAL-888: CTA-40 y CTA-61). Deja
//  puesto solo ese filtro y su período; quien lo llama se cierra y abre Registros.
//

import SwiftData
import SwiftUI

enum VerEnRegistros {

    enum Filtro {
        /// Una tarjeta con varias divisas va por su principal: la sesión le añade sus líneas. Una línea sola se respeta.
        case cuenta(PersistentIdentifier)
        case categoria(PersistentIdentifier)
        case etiqueta(PersistentIdentifier)
    }

    /// Los filtros de antes se van: con uno puesto, «ver los de esta categoría» enseñaría solo una parte.
    @MainActor
    static func preparar(
        _ filtro: Filtro, periodo: DetailPeriod = .allTime, rango: DateInterval? = nil, en sesion: SessionState
    ) {
        sesion.clearFilters()
        switch filtro {
        case .cuenta(let id): sesion.selectedAccountIDs = [id]
        case .categoria(let id): sesion.selectedCategoryIDs = [id]
        case .etiqueta(let id): sesion.selectedTags = [id]
        }
        sesion.choosePeriod(periodo, customRange: rango)
    }

    /// «Ver todos los registros» de la hoja de una cuenta. Registros no enseña una cuenta excluida, y sin registros no hay
    /// nada que ver.
    static func ofreceVerTodos(cuentaExcluida: Bool, hayRegistros: Bool) -> Bool {
        !cuentaExcluida && hayRegistros
    }
}

/// Cierra Ajustes, con lo que tenga abierto encima, y abre Registros. Lo pone `ProfileView`, que es quien sabe cerrarse.
/// `nil` donde no hay Registros adonde ir (las categorías abiertas desde Yala IA, «Solo grupos»): el botón no sale.
struct SalirARegistrosAction {
    let salir: @MainActor () -> Void
}

extension EnvironmentValues {
    @Entry var salirARegistros: SalirARegistrosAction? = nil
}

/// La fila «Ver en Registros» del detalle de una categoría o una etiqueta. Con cambios sin guardar, pregunta antes.
struct VerEnRegistrosSeccion: View {
    let filtro: VerEnRegistros.Filtro
    let hayCambios: Bool
    /// El rótulo de su bloque, si la pantalla lo lleva («Acciones» en una etiqueta).
    var titulo: String = ""

    @Environment(\.salirARegistros) private var salirARegistros
    @Environment(SessionState.self) private var sessionState
    @State private var preguntaDescartar = false

    var body: some View {
        if let salirARegistros {
            SectionBox(title: titulo) {
                Button {
                    if hayCambios {
                        dismissKeyboard()
                        preguntaDescartar = true
                    } else {
                        ir(salirARegistros)
                    }
                } label: {
                    HStack(spacing: DS.Spacing.md) {
                        Text(L10n.Statistics.categoryDetailSeeInRecords)
                            .foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(DS.Typography.labelSmall)
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    .padding()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("ver_en_registros")
            }
            .alert(L10n.Inbox.discardChangesTitle, isPresented: $preguntaDescartar) {
                Button(L10n.Inbox.discardChanges, role: .destructive) { ir(salirARegistros) }
                Button(L10n.Inbox.keepEditing, role: .cancel) {}
            } message: {
                Text(L10n.Inbox.discardChangesMessage)
            }
        }
    }

    private func ir(_ accion: SalirARegistrosAction) {
        VerEnRegistros.preparar(filtro, en: sessionState)
        accion.salir()
    }
}
