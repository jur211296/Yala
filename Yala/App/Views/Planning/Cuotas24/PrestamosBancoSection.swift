//
//  PrestamosBancoSection.swift
//  Yala
//
//  Los préstamos del banco, arriba de la lista de Planificados (Cuotas 2.4, decisión `prestamos_lugar: A`): cada uno con
//  su avance («Cuota 8 de 24 · Debes S/ 6,120.50») y abre el detalle del pago. Con «Agregar préstamo» al pie.
//  Y la sección del préstamo dentro del detalle del pago: avance, interés que falta y su calendario.
//

import SwiftData
import SwiftUI

struct PrestamosBancoSection: View {
    @Environment(\.yalaTheme) private var theme
    let payments: [ScheduledPayment]
    let onAdd: () -> Void

    @Environment(AppPreferences.self) private var appPreferences

    private var prestamos: [(ScheduledPayment, PrestamoBancoLogic.Datos)] {
        payments.compactMap { payment in
            guard !payment.isDeleted, payment.modelContext != nil,
                  let d = PrestamoBancoLogic.datos(
                    principal: payment.loanPrincipal, annualRate: payment.loanAnnualRate,
                    count: payment.loanInstallmentCount, firstDue: payment.loanFirstDueDate, amount: payment.amount)
            else { return nil }
            return (payment, d)
        }
    }

    var body: some View {
        let lista = prestamos
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            // El id va en el título y no en el contenedor: en el contenedor pisaría los de las filas y el botón.
            Text(Cuotas24Text.prestamoSection)
                .font(DS.Typography.headline)
                .foregroundStyle(.thSecondaryText)
                .padding(.leading, DS.Spacing.sm)
                .accessibilityIdentifier("prestamos_section")
            VStack(spacing: DS.Spacing.none) {
                ForEach(lista, id: \.0.persistentModelID) { payment, datos in
                    NavigationLink(value: payment.persistentModelID) {
                        fila(payment, datos)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("prestamo_row")
                    Divider().padding(.leading, DS.Spacing.lg)
                }
                Button(action: onAdd) {
                    Label(Cuotas24Text.prestamoAdd, systemImage: "plus.circle.fill")
                        .font(DS.Typography.label)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(DS.Spacing.lg)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.thAccentText)
                .accessibilityIdentifier("prestamo_add_button")
            }
            .solidCard()
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.top, DS.Spacing.md)
    }

    private func fila(_ payment: ScheduledPayment, _ datos: PrestamoBancoLogic.Datos) -> some View {
        let avance = PrestamoBancoLogic.avance(datos, nextDueDate: payment.nextDueDate, calendar: .current)
        let moneda = payment.currencyCode
        return VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            AdaptiveRowStack {
                Text(payment.name)
                    .font(DS.Typography.label)
                    .lineLimit(2)
            } trailing: {
                Text(appPreferences.currency(payment.amount, currencyCode: moneda, forceFullPrecision: true))
                    .font(DS.Typography.label)
            }
            if let avance {
                Text(avance.terminado ? Cuotas24Text.prestamoRowFinished
                     : Cuotas24Text.prestamoRowProgress(avance.actual ?? avance.pagadas, avance.cuotas) + " · "
                        + Cuotas24Text.prestamoRowOwe(
                            appPreferences.currency(avance.debes, currencyCode: moneda, forceFullPrecision: true)))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                ProgressView(value: avance.fraccion)
                    .tint(theme.accent)
                    .accessibilityHidden(true)
            }
        }
        .padding(DS.Spacing.lg)
    }
}

/// El préstamo dentro del detalle de su pago: avance, lo que debes, el interés que falta y el calendario.
struct PrestamoBancoDetailSection: View {
    @Environment(\.yalaTheme) private var theme
    let payment: ScheduledPayment

    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        if let datos = PrestamoBancoLogic.datos(
            principal: payment.loanPrincipal, annualRate: payment.loanAnnualRate,
            count: payment.loanInstallmentCount, firstDue: payment.loanFirstDueDate, amount: payment.amount),
           let avance = PrestamoBancoLogic.avance(datos, nextDueDate: payment.nextDueDate,
                                                  calendar: .current) {
            let moneda = payment.currencyCode
            VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                SectionBox(title: Cuotas24Text.prestamoSection) {
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        Text(Cuotas24Text.prestamoDetailProgress(avance.pagadas, avance.cuotas))
                            .font(DS.Typography.label)
                        ProgressView(value: avance.fraccion).tint(theme.accent)
                        fila(Cuotas24Text.prestamoDetailOwe, avance.debes, moneda)
                        fila(Cuotas24Text.prestamoInterestTotal, avance.interesTotal, moneda)
                        fila(Cuotas24Text.prestamoDetailInterestLeft, avance.interesQueFalta, moneda)
                        if datos.tea > 0 {
                            Text(Cuotas24Text.detailRate(Cuotas24Text.percent(datos.tea)))
                                .font(DS.Typography.caption).foregroundStyle(.secondary)
                        }
                        if PrestamoBancoLogic.esCuotaDelBanco(datos) {
                            Text(Cuotas24Text.prestamoDetailOtherCharges(appPreferences.currency(
                                PrestamoBancoLogic.otrosCargos(datos), currencyCode: moneda, forceFullPrecision: true)))
                                .font(DS.Typography.caption).foregroundStyle(.secondary)
                            if let tcea = PrestamoBancoLogic.tcea(datos) {
                                Text(Cuotas24Text.prestamoTCEA(Cuotas24Text.percent(tcea)))
                                    .font(DS.Typography.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(DS.Spacing.lg)
                }
                .accessibilityIdentifier("prestamo_detail_progress")

                SectionBox(title: Cuotas24Text.prestamoDetailSchedule) {
                    let filas = PrestamoBancoLogic.calendario(datos, calendar: .current)
                    ForEach(filas, id: \.fila.numero) { f in
                        AdaptiveRowStack {
                            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                                Text(Cuotas24Text.rowProgress(f.fila.numero, datos.cuotas))
                                    .font(DS.Typography.label)
                                    .foregroundStyle(f.fila.numero <= avance.pagadas ? .secondary : .primary)
                                Text(Cuotas24Text.day(f.fecha) + " · "
                                     + Cuotas24Text.prestamoDetailInterest + " "
                                     + appPreferences.currency(f.fila.interes, currencyCode: moneda,
                                                               forceFullPrecision: true))
                                    .font(DS.Typography.captionSmall)
                                    .foregroundStyle(.secondary)
                            }
                        } trailing: {
                            Text(appPreferences.currency(f.pago, currencyCode: moneda, forceFullPrecision: true))
                                .font(DS.Typography.label).monospacedDigit()
                        }
                        .padding(DS.Spacing.md)
                        .accessibilityElement(children: .combine)
                        if f.fila.numero != filas.count { Divider() }
                    }
                }
                .accessibilityIdentifier("prestamo_detail_schedule")
            }
            .padding(.horizontal, DS.Spacing.lg)
        }
    }

    private func fila(_ titulo: String, _ valor: Double, _ moneda: String) -> some View {
        AdaptiveRowStack {
            Text(titulo).font(DS.Typography.caption).foregroundStyle(.secondary)
        } trailing: {
            Text(appPreferences.currency(valor, currencyCode: moneda, forceFullPrecision: true))
                .font(DS.Typography.label).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
