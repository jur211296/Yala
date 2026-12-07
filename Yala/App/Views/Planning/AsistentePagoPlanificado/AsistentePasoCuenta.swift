//
//  AsistentePasoCuenta.swift
//  Yala
//
//  «¿De qué cuenta sale?», el paso que el asistente de «Nuevo pago planificado» ganó el 7-dic-2026 (opción A de
//  Jürgen): justo antes del monto, para que el monto se escriba en la moneda de la cuenta. Antes la cuenta iba al final,
//  en «¿Algo más?», y el monto se pedía siempre en la moneda de la última cuenta usada: quien pagaba desde una cuenta en
//  dólares escribía el monto en soles sin darse cuenta.
//
//  Las cuentas, como las ordena el formulario (`AccountCardLogic.cards`: cada tarjeta y sus líneas). Una tarjeta con
//  varias divisas se elige una vez y su moneda se cambia aquí mismo, entre sus líneas: el pago se guarda en la divisa de
//  la línea elegida, la misma regla del formulario. Con un grupo ya elegido, cambiar a una cuenta de otra moneda
//  devuelve el reparto a esa moneda (los montos de antes eran de la otra), como cambiar la moneda en «¿Cómo lo dividen?».
//

import SwiftData
import SwiftUI

struct AsistentePasoCuenta: View {
    private typealias A = L10n.AsistentePagoPlanificado

    @Bindable var estado: AsistentePagoPlanificadoEstado
    let cuentas: [Account]
    let grupos: [SplitGroup]
    /// La que propone el formulario (la última usada): llega elegida, y «Siguiente» va encendido.
    let cuentaPorDefecto: Account?

    @Environment(\.modelContext) private var modelContext

    /// Las tarjetas (cuenta suelta o principal con sus líneas), en el orden del formulario.
    private var tarjetas: [AccountCard<Account>] {
        AsistentePasoCuenta.tarjetas(cuentas)
    }

    static func tarjetas(_ cuentas: [Account]) -> [AccountCard<Account>] {
        let roles = AccountLineLogic.resolve(cuentas.map { AccountLineNode($0) })
        return AccountCardLogic.cards(cuentas, roles: roles, id: \.shortcutID, currencyCode: \.currencyCode)
    }

    private var elegida: Account? {
        guard let id = estado.extras.accountID else { return nil }
        return cuentas.first { $0.persistentModelID == id }
    }

    private var tarjetaElegida: AccountCard<Account>? {
        guard let id = estado.extras.accountID else { return nil }
        return tarjetas.first { $0.members.contains { $0.persistentModelID == id } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            VStack(spacing: DS.Spacing.sm) {
                ForEach(tarjetas, id: \.head.persistentModelID) { tarjeta in
                    AsistenteOpcion(
                        titulo: tarjeta.head.name,
                        detalle: tarjeta.members.map(\.currencyCode).joined(separator: " · "),
                        icono: tarjeta.head.iconName,
                        elegida: tarjeta.members.contains { $0.persistentModelID == estado.extras.accountID },
                        id: "asistente_pago_cuenta_\(tarjeta.head.name)"
                    ) {
                        elegir(tarjeta)
                    }
                }
            }
            if let tarjeta = tarjetaElegida, tarjeta.hasLines {
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    Text(A.repartoMoneda)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                    FlowLayout(spacing: DS.Spacing.sm) {
                        ForEach(tarjeta.members, id: \.persistentModelID) { linea in
                            TutorialChip(title: linea.currencyCode,
                                         isOn: linea.persistentModelID == estado.extras.accountID,
                                         id: "asistente_pago_cuenta_moneda_\(linea.currencyCode)") {
                                elegir(linea)
                            }
                        }
                    }
                }
            }
        }
        .onAppear(perform: proponer)
    }

    /// Sin cuenta elegida todavía (la hoja pudo preparar el estado después de que la vista cargara), la propuesta.
    private func proponer() {
        guard estado.extras.accountID == nil, let cuentaPorDefecto else { return }
        elegir(cuentaPorDefecto)
    }

    /// Una tarjeta: si ya estaba elegida una de sus líneas, se queda esa; si no, la de cabeza.
    private func elegir(_ tarjeta: AccountCard<Account>) {
        if let actual = elegida, tarjeta.members.contains(where: { $0.persistentModelID == actual.persistentModelID }) {
            return
        }
        elegir(tarjeta.head)
    }

    private func elegir(_ cuenta: Account) {
        estado.extras.accountID = cuenta.persistentModelID
        seguirConElReparto(cuenta.currencyCode)
    }

    /// Con un grupo ya elegido, el reparto sigue a la moneda de la cuenta: el monto se escribe en ella.
    private func seguirConElReparto(_ moneda: String) {
        guard let zona = estado.reparto.grupoZona, estado.reparto.moneda != moneda,
              let grupo = grupos.first(where: { $0.cloudKitZoneID == zona }) else { return }
        let base = AsistentePagoPlanificadoReparto(grupoZona: zona, moneda: moneda)
        let vm = AsistenteRepartoPuente.viewModel(
            base, grupo: grupo, miembros: AsistenteRepartoPuente.miembros(de: grupo, in: modelContext),
            monto: estado.monto, in: modelContext)
        estado.reparto = AsistenteRepartoPuente.extraer(vm, zona: zona)
    }
}
