//
//  ConciliadorEstadoView.swift
//  Yala
//
//  Los estados que no son el resultado: el mes ya cuadra, no hay registros, una página no se leyó, el estado es de
//  otra cuenta o no se leyó nada.
//

import SwiftData
import SwiftUI

struct ConciliadorEstadoView: View {
    let modelo: ConciliadorModelo
    let pantalla: ConciliadorLogica.Pantalla
    let alLeerOtraVez: ([Int]) -> Void
    let alConfirmar: (ConciliadorLogica.Destino) -> Void
    let alCerrar: () -> Void
    let alCambiarArchivo: () -> Void
    let alPedirPro: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                Image(systemName: icono)
                    .font(DS.Typography.largeTitle)
                    .foregroundStyle(colorDelIcono)
                    .accessibilityHidden(true)
                Text(titulo)
                    .font(DS.Typography.title2)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("conciliador_state_title")
                ForEach(Array(cuerpo.enumerated()), id: \.offset) { _, linea in
                    Text(linea)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // Desde «vacío» se guarda sin pasar por la lista: el aviso de signos va también aquí.
                if pantalla == .vacio { ConciliadorAvisoSignos(modelo: modelo) }
            }
            .padding(DS.Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .readableColumn()
        }
        .accessibilityIdentifier("conciliador_state_\(clave)")
        .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) { botones }
    }

    // MARK: - Qué se dice

    private var clave: String {
        switch pantalla {
        case .cuadra: "ok"
        case .vacio: "empty"
        case .paginasFallidas: "pages"
        case .otraCuenta: "other"
        case .nadaLeido: "nothing"
        case .resultado: "result"
        }
    }

    private var icono: String {
        switch pantalla {
        case .cuadra: "checkmark.seal.fill"
        case .vacio: "tray"
        case .paginasFallidas, .nadaLeido: "doc.text.magnifyingglass"
        case .otraCuenta, .resultado: "arrow.left.arrow.right"
        }
    }

    private var colorDelIcono: Color {
        if case .cuadra = pantalla { return Color.incomeAmount }
        return Color.secondary
    }

    private var leidos: Int { modelo.resultado?.comparados ?? 0 }

    private var titulo: String {
        switch pantalla {
        case .cuadra: ConciliadorTexto.cuadraTitulo(modelo.mes)
        case .vacio: ConciliadorTexto.vacioTitulo(modelo.mes)
        case .paginasFallidas: ConciliadorTexto.paginasTitulo
        case .otraCuenta: ConciliadorTexto.otraCuentaTitulo
        case .nadaLeido(let fallo):
            if seAgotoElTiempo {
                L10n.Importar24.pagesTimedOut(modelo.lector.paginasPorTiempo)
            } else if let fallo, fallo != .noAmount {
                mensaje(fallo)
            } else {
                L10n.Importar24.nothingTitle
            }
        case .resultado: ""
        }
    }

    private var cuerpo: [String] {
        switch pantalla {
        case .cuadra:
            return [ConciliadorTexto.cuadraTexto(leidos)]
        case .vacio:
            return [ConciliadorTexto.vacioTexto(modelo.resultado?.faltan.count ?? 0, periodo: modelo.mes)]
        case .paginasFallidas(let leidas, let fallidas, let registros):
            return L10n.Importar24.failedReasons(fallidas, timedOut: modelo.lector.paginasPorTiempo)
                + [L10n.Importar24.partial(records: registros, pages: leidas), ConciliadorTexto.paginasNota(modelo.mes)]
        case .otraCuenta(let monedaDocumento):
            return [ConciliadorTexto.otraCuentaTexto(documento: monedaDocumento, cuenta: modelo.cuenta.name,
                                                    monedaCuenta: modelo.monedaCuenta)]
        case .nadaLeido(let fallo):
            if fallo == nil || fallo == .noAmount { return [L10n.Importar24.nothingBody] }
            return []
        case .resultado:
            return []
        }
    }

    /// No se leyó nada y fue por la espera: volver a leer el mismo archivo tiene sentido.
    private var seAgotoElTiempo: Bool {
        pantalla == .nadaLeido(.generic) && !modelo.lector.paginasPorTiempo.isEmpty
    }

    private func mensaje(_ fallo: ImageEntryFailure) -> String {
        switch fallo {
        case .noConnection: L10n.Importar24.noConnection
        case .unreadable, .unreadableFile: L10n.Importar24.unreadableFile
        case .trialUsedUp: ConciliadorTexto.proTitulo
        default: L10n.Importar24.genericError
        }
    }

    // MARK: - Los botones

    @ViewBuilder
    private var botones: some View {
        VStack(spacing: DS.Spacing.sm) {
            switch pantalla {
            case .cuadra:
                // Confirmar aprende los nombres del banco de lo que coincide; luego se cierra, como en la maqueta.
                YalaPrimaryButton(ConciliadorTexto.listo, keepsDisabledToneInBar: true) {
                    alConfirmar(.registrar)
                    alCerrar()
                }
                    .accessibilityIdentifier("conciliador_state_done")
            case .vacio:
                let n = modelo.resultado?.faltan.count ?? 0
                if modelo.marcadasSinCategoria > 0 {
                    // Aquí no hay filas donde elegirla: se abre la lista, como en el resultado.
                    YalaPrimaryButton(ConciliadorTexto.elegirCategorias, keepsDisabledToneInBar: true) {
                        modelo.elegirCategorias()
                    }
                    .accessibilityIdentifier("conciliador_pick_categories")
                } else {
                    YalaPrimaryButton(ConciliadorTexto.registrar(n, todos: true), keepsDisabledToneInBar: true) {
                        alConfirmar(.registrar)
                    }
                    .accessibilityIdentifier("conciliador_register")
                }
                YalaSecondaryButton(ConciliadorTexto.aLaBandeja) { alConfirmar(.bandeja) }
                    .accessibilityIdentifier("conciliador_to_inbox")
            case .paginasFallidas(_, let fallidas, _):
                YalaPrimaryButton(L10n.Importar24.readAgain(fallidas), keepsDisabledToneInBar: true) {
                    alLeerOtraVez(fallidas)
                }
                .accessibilityIdentifier("conciliador_read_again")
                YalaSecondaryButton(ConciliadorTexto.seguirConLoLeido) { modelo.seguirSinLasFallidas() }
                    .accessibilityIdentifier("conciliador_continue_partial")
            case .otraCuenta:
                YalaPrimaryButton(ConciliadorTexto.esEstaCuenta, keepsDisabledToneInBar: true) {
                    modelo.aceptarEstaCuenta(context: modelContext)
                }
                .accessibilityIdentifier("conciliador_force_account")
                YalaSecondaryButton(ConciliadorTexto.cambiarArchivo) { alCambiarArchivo() }
                    .accessibilityIdentifier("conciliador_change_file")
            case .nadaLeido(.trialUsedUp):
                YalaPrimaryButton(L10n.Voice.trialSeePro, icon: "sparkles", keepsDisabledToneInBar: true) { alPedirPro() }
                    .accessibilityIdentifier("conciliador_see_pro")
            case .nadaLeido where seAgotoElTiempo:
                YalaPrimaryButton(L10n.Importar24.tryAgain, keepsDisabledToneInBar: true) {
                    alLeerOtraVez(modelo.lector.paginasFallidas)
                }
                .accessibilityIdentifier("conciliador_read_again")
                YalaSecondaryButton(L10n.Importar24.otherFile) { alCambiarArchivo() }
                    .accessibilityIdentifier("conciliador_change_file")
            case .nadaLeido:
                YalaPrimaryButton(L10n.Importar24.otherFile, keepsDisabledToneInBar: true) { alCambiarArchivo() }
                    .accessibilityIdentifier("conciliador_change_file")
            case .resultado:
                EmptyView()
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.bottom, DS.Spacing.sm)
    }
}
