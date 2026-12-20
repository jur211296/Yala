//
//  MascotaPresupuestoAvisoTarjeta.swift
//  Yala
//
//  Punto 16 de la mascota Yala IA (pieza 7, card YAL-453): arriba de la lista de presupuestos, una tarjeta a todo el
//  ancho con Yala IA serena cuando un presupuesto cruzó el 90 % o el 100 %. «Ajustar» abre su editor; «Dejar así» la
//  cierra. Sale una vez por presupuesto, período y nivel (`MascotaPresupuestoAvisoLogic`), y nunca en rojo: superficie
//  de tarjeta y la Gota con cara serena.
//

import SwiftData
import SwiftUI

/// El hueco de la tarjeta: decide si sale y la guarda mientras la página está a la vista.
struct MascotaPresupuestoAvisoHueco: View {
    let summaries: [BudgetSummary]
    let intervalo: (Budget) -> DateInterval
    /// La página se ve de verdad: oculta (la barra monta todas las páginas) no se decide nada, o se daría por vista una
    /// tarjeta que nadie vio.
    let paginaVisible: Bool
    let onAjustar: (UUID) -> Void

    @Environment(AppPreferences.self) private var appPreferences
    @State private var aviso: MascotaPresupuestoAvisoLogic.Aviso?

    var body: some View {
        Group {
            if let aviso, appPreferences.muestraMascota(en: .presupuestosHitos) {
                MascotaPresupuestoAvisoTarjeta(
                    aviso: aviso,
                    montosOcultos: appPreferences.panelAmountsHidden,
                    onAjustar: {
                        self.aviso = nil
                        onAjustar(aviso.entrada.id)
                    },
                    onDejar: { self.aviso = nil })
                .transition(.opacity)
            }
        }
        .animation(.default, value: aviso?.clave)
        .onChange(of: summaries, initial: true) { _, _ in decidir() }
        .onChange(of: paginaVisible) { _, visible in
            if visible { decidir() } else { aviso = nil }
        }
        .onDisappear { aviso = nil }
    }

    /// Solo si aún no hay una a la vista: la que salió se queda hasta que se conteste o se deje la página.
    private func decidir() {
        guard aviso == nil, paginaVisible, appPreferences.muestraMascota(en: .presupuestosHitos) else { return }
        let entradas = summaries.compactMap { s -> MascotaPresupuestoAvisoLogic.Entrada? in
            let b = s.budget
            guard !b.isDeleted, b.modelContext != nil, let periodo = BudgetPeriodType(rawValue: b.periodType) else { return nil }
            return MascotaPresupuestoAvisoLogic.Entrada(
                id: b.id, nombre: b.name, periodo: periodo, activo: b.isActive && s.status != .inactive,
                porcentaje: s.percentage, gastado: s.spent, limite: s.limit, currencyCode: b.currencyCode,
                intervalo: intervalo(b))
        }
        guard let siguiente = MascotaPresupuestoAvisoLogic.siguiente(
            entradas, vistos: MascotaPresupuestoAvisoLogic.vistos(), now: .now) else { return }
        MascotaPresupuestoAvisoLogic.marcarVisto(siguiente.clave)
        aviso = siguiente
    }
}

struct MascotaPresupuestoAvisoTarjeta: View {
    let aviso: MascotaPresupuestoAvisoLogic.Aviso
    let montosOcultos: Bool
    let onAjustar: () -> Void
    let onDejar: () -> Void

    private var frase: String {
        MascotaPresupuestoAvisoLogic.frase(aviso, montosOcultos: montosOcultos) {
            PresupuestosIAAvisosText.monto($0, $1)
        }
    }

    /// Pieza 4 de la revisión de la mascota (opción 7A, card YAL-623): la Gota crece de 36 a 56 pt y gana su globo, con
    /// «Ajustar» y «Dejar así» dentro. Los ids de antes se quedan (texto, botones y la tarjeta).
    var body: some View {
        GotaQueHabla(sitio: .presupuestosHitos, dice: GotaDice(
            id: "presupuesto-aviso",
            // Serena en los dos niveles: «pasado» con su cara; «cerca» en reposo (el componente no tiene estado «cerca»).
            estado: aviso.nivel == .pasado ? .presupuestoPasado : .reposo,
            partes: [.texto(frase)],
            acciones: [
                .init(id: "ajustar", texto: MascotaPresupuestosText.Aviso.ajustar, estilo: .principal,
                      identificador: "mascota_presupuesto_aviso_ajustar", hacer: onAjustar),
                .init(id: "dejar", texto: MascotaPresupuestosText.Aviso.dejar, estilo: .secundaria,
                      identificador: "mascota_presupuesto_aviso_dejar", hacer: onDejar),
            ],
            identificador: "mascota_presupuesto_aviso_texto"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mascota_presupuesto_aviso_\(aviso.nivel.rawValue)")
    }
}
