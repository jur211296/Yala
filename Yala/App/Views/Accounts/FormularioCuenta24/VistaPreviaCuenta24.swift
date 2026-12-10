//
//  VistaPreviaCuenta24.swift
//  Yala
//
//  Arriba del formulario de cuenta, la tarjeta tal como se verá en el Panel (cuentas 2.4, punto 6, diseño del 3-oct):
//  la misma `AccountCardView`, que cambia con cada tecla del nombre y del saldo, con el tipo y con el color. Se pinta
//  sobre una cuenta de muestra que no se inserta en ningún almacén: nada de lo que se ve aquí se guarda hasta «Guardar».
//

import SwiftData
import SwiftUI

enum VistaPreviaCuenta24Logica {

    /// El saldo que enseña la vista previa.
    /// - Al crear: lo escrito (vacío = 0).
    /// - Al editar con «¿Cuánto tienes de verdad hoy?»: lo escrito, porque es el saldo con el que queda la cuenta; vacío,
    ///   el de hoy según Yala.
    /// - Al editar con el editor de antes (ajuste o saldo inicial): el de hoy, que es lo que se ve hasta guardar.
    static func saldo(esEdicion: Bool, editaSaldoDeHoy: Bool, saldoActual: Double, escrito: Double?) -> Double {
        guard esEdicion else { return escrito ?? 0 }
        guard editaSaldoDeHoy else { return saldoActual }
        return escrito ?? saldoActual
    }

    /// El nombre en la tarjeta: el escrito o, vacío, el rótulo del campo para que la tarjeta no quede sin título.
    static func nombre(_ escrito: String, porDefecto: String) -> String {
        let limpio = escrito.trimmingCharacters(in: .whitespacesAndNewlines)
        return limpio.isEmpty ? porDefecto : limpio
    }
}

struct VistaPreviaCuenta24: View {
    let nombre: String
    let tipo: AccountType
    let colorHex: String
    let divisa: String
    let saldo: Double
    let limite: Double?
    /// Al editar: la tarjeta de verdad, para que el diseño que eligió la persona (por `shortcutID`) también se vea.
    let cuentaEditada: Account?
    let soloGastos: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(L10n.Cuentas24.asiSeVera)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.secondary)
                .padding(.leading, DS.Spacing.xs)
            AccountCardView(
                account: muestra,
                currentBalance: saldo,
                filterMembership: .none,
                isExpensesOnlyMode: soloGastos,
                periodName: L10n.Cuentas24.esteMes
            )
            .fixedSize(horizontal: false, vertical: true)
            .allowsHitTesting(false)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("account_form_preview")
    }

    /// La cuenta de muestra, rehecha en cada pintado con lo que hay escrito. No se inserta: es un objeto suelto.
    private var muestra: Account {
        let cuenta = Account(
            name: nombre,
            currencyCode: divisa,
            colorHex: colorHex,
            iconName: iconName(for: tipo),
            type: tipo.rawValue
        )
        if let cuentaEditada, !cuentaEditada.isDeleted, cuentaEditada.modelContext != nil {
            cuenta.shortcutID = cuentaEditada.shortcutID
        }
        cuenta.creditLimit = tipo == .creditCard ? limite : nil
        return cuenta
    }
}
