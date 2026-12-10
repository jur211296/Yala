//
//  Avisos24DeudaRelojTests.swift
//  YalaTests / Avisos24Deuda
//
//  Notificaciones 2.4, parte 3: el recordatorio de deuda cuenta desde que se REGISTRÓ el movimiento, no desde la fecha
//  que tecleó la persona, y dice la fecha del último («Última actividad: 2 de noviembre.»).
//
//  Los criterios de aceptación del encargo, pinneados sin `ModelContext` y con un «ahora» fijo:
//   · registrar hoy un pago fechado hace 45 días reinicia el reloj;
//   · editar hoy un gasto viejo también;
//   · sin la fecha del sistema (fila de antes, o el servidor todavía sin la columna) se mide como antes;
//   · el texto lleva la fecha del último movimiento, con el año solo si no es el actual.
//

import Foundation
import Testing

@testable import Yala

private let ME = "AAAAAAAA-0000-0000-0000-000000000001"
private let ANA = "BBBBBBBB-0000-0000-0000-000000000002"
private let CARLOS = "CCCCCCCC-0000-0000-0000-000000000003"

private let NOW = Date(timeIntervalSince1970: 1_796_817_600)   // 2026-12-09 12:00 UTC, fijo

private func daysAgo(_ days: Double) -> Date {
    NOW.addingTimeInterval(-days * 24 * 60 * 60)
}

@Suite("Avisos 2.4 · deuda · el reloj cuenta desde el registro")
struct Avisos24DeudaRelojTests {

    // MARK: - Fixtures

    /// Gasto de 100 que pagó Ana, repartido 50/50 conmigo: le debo 50. Coherente a propósito (ver la suite de lógica).
    private func oldExpenseWithAna(createdAt: Date, editedAt: Date?) -> (SplitExpense, [SplitShare]) {
        let e = SplitExpense(groupZoneID: "z", amount: 100, currencyCode: "PEN",
                             expenseDescription: "Cena", paidByMemberID: ANA)
        e.createdAt = createdAt
        e.date = createdAt
        e.editedAt = editedAt
        let shares = [SplitShare(expenseID: e.id, memberID: ME, amount: 50),
                      SplitShare(expenseID: e.id, memberID: ANA, amount: 50)]
        return (e, shares)
    }

    /// Lo que decide el servicio con estos hechos: cuántos recordatorios tocan hoy.
    private func due(expenses: [SplitExpense], shares: [SplitShare], settlements: [SplitSettlement]) -> [Debt] {
        let activities = GroupSettlementReminderService.activities(
            me: ME, expenses: expenses, shares: shares, settlements: settlements)
        let byPair = SettlementReminderLogic.lastActivityByPair(activities, now: NOW)
        let debts = GroupBalanceService.calculateDebts(
            expenses: expenses, shares: shares, settlements: settlements.filter(\.isConfirmed), simplifyDebts: false)
        return SettlementReminderLogic.dueReminders(
            debts: debts, currentMemberID: ME, lastActivityByPair: byPair, lastNotifiedByDebt: [:], now: NOW)
    }

    // MARK: - La fecha de cada hecho

    @Test("la actividad es la mayor entre la fecha tecleada y la del sistema; sin la del sistema, la tecleada")
    func activityDateIsTheLaterOfTheTwo() {
        #expect(SettlementReminderLogic.activityDate(user: daysAgo(45), system: daysAgo(0)) == daysAgo(0))
        // Una fecha tecleada en el futuro por error gana aquí; la acota el clamp de `lastActivityByPair`.
        #expect(SettlementReminderLogic.activityDate(user: daysAgo(-3), system: daysAgo(0)) == daysAgo(-3))
        #expect(SettlementReminderLogic.activityDate(user: daysAgo(45), system: nil) == daysAgo(45))
    }

    // MARK: - AC · el pago retro-fechado

    @Test("AC · registrar hoy un pago fechado hace 45 días reinicia el reloj")
    func backdatedPaymentRecordedTodayResetsTheClock() {
        let (expense, shares) = oldExpenseWithAna(createdAt: daysAgo(90), editedAt: nil)
        // Un pago parcial: la deuda sigue viva, así que el recordatorio PODRÍA salir.
        let paid = SplitSettlement(groupZoneID: "z", fromMemberID: ME, toMemberID: ANA, amount: 20, currencyCode: "PEN")
        paid.date = daysAgo(45)
        paid.recordedAt = daysAgo(0)

        let activities = GroupSettlementReminderService.activities(
            me: ME, expenses: [expense], shares: shares, settlements: [paid])
        let byPair = SettlementReminderLogic.lastActivityByPair(activities, now: NOW)
        #expect(byPair[SettlementReminderLogic.pairKey(ME, ANA)] == daysAgo(0))
        #expect(due(expenses: [expense], shares: shares, settlements: [paid]).isEmpty)

        // Control: el mismo pago sin la fecha del sistema (antes de 2.4) deja la deuda «quieta 45 días» y avisa.
        paid.recordedAt = nil
        #expect(due(expenses: [expense], shares: shares, settlements: [paid]).count == 1)
    }

    // MARK: - AC · el gasto editado

    @Test("AC · editar hoy un gasto viejo también reinicia el reloj")
    func editingAnOldExpenseTodayResetsTheClock() {
        let (edited, shares) = oldExpenseWithAna(createdAt: daysAgo(60), editedAt: daysAgo(0))
        #expect(due(expenses: [edited], shares: shares, settlements: []).isEmpty)

        // Control: sin la edición, 60 días quieta: avisa.
        edited.editedAt = nil
        #expect(due(expenses: [edited], shares: shares, settlements: []).count == 1)
    }

    @Test("una liquidación nueva nace con la hora del sistema; la fecha que se teclea no la toca")
    func aNewSettlementIsStampedAtCreation() throws {
        // Mide el sello del init, que es la hora real: aquí el reloj es lo que se prueba, no un insumo.
        let before = Date.now
        let s = SplitSettlement(groupZoneID: "z", fromMemberID: ME, toMemberID: ANA, amount: 10, currencyCode: "PEN")
        s.date = daysAgo(400)
        let stamped = try #require(s.recordedAt)
        #expect(stamped >= before)
        #expect(SplitExpense(groupZoneID: "z", amount: 1, currencyCode: "PEN", expenseDescription: "x",
                             paidByMemberID: ME).editedAt == nil)
    }

    // MARK: - La fecha del texto

    @Test("la fecha del aviso es la más reciente de las deudas incluidas; sin la de alguna, no hay fecha")
    func lastActivityShownIsTheLatest() {
        let due = [Debt(fromMemberID: ME, toMemberID: ANA, amount: 50, currencyCode: "PEN"),
                   Debt(fromMemberID: ME, toMemberID: CARLOS, amount: 20, currencyCode: "PEN")]
        let byPair = [SettlementReminderLogic.pairKey(ME, ANA): daysAgo(40),
                      SettlementReminderLogic.pairKey(ME, CARLOS): daysAgo(25)]
        #expect(SettlementReminderLogic.lastActivityShown(due: due, lastActivityByPair: byPair) == daysAgo(25))
        #expect(SettlementReminderLogic.lastActivityShown(
            due: due, lastActivityByPair: [SettlementReminderLogic.pairKey(ME, ANA): daysAgo(40)]) == nil)
    }

    @Test("«2 de noviembre» sin año si es el año en curso; con año si no")
    func dateTextAddsTheYearOnlyWhenItDiffers() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let es = Locale(identifier: "es_PE")
        let nov2 = Date(timeIntervalSince1970: 1_793_620_800)          // 2026-11-02 12:00 UTC
        let dec28Prev = Date(timeIntervalSince1970: 1_766_923_200)     // 2025-12-28 12:00 UTC

        #expect(SettlementReminderLogic.activityDateText(nov2, now: NOW, locale: es, calendar: calendar)
                == "2 de noviembre")
        #expect(SettlementReminderLogic.activityDateText(dec28Prev, now: NOW, locale: es, calendar: calendar)
                == "28 de diciembre de 2025")
        #expect(SettlementReminderLogic.activityDateText(nov2, now: NOW, locale: Locale(identifier: "en_US"),
                                                         calendar: calendar) == "November 2")
    }
}

/// Los textos de la tabla propia `Avisos24Deuda.strings`, en los 16 idiomas de la app.
@Suite("Avisos 2.4 · deuda · textos")
struct Avisos24DeudaTextosTests {

    static let locales = ["de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl",
                          "pt", "pt-BR", "pt-PT", "zh-Hans"]

    @Test(arguments: locales)
    func cadaIdioma_tieneLaFraseConLaFecha(_ locale: String) throws {
        let path = try #require(Bundle.main.path(forResource: locale, ofType: "lproj"), "\(locale).lproj no está.")
        let bundle = try #require(Bundle(path: path))
        let resolution = LocaleResolution(bundle: bundle, parentBundle: nil, locale: Locale(identifier: locale))
        let format = Avisos24DeudaText.string("ultimaActividad", resolution: resolution)
        #expect(!format.hasPrefix("avisos24Deuda."), "\(locale) no trae la clave")
        #expect(format.components(separatedBy: "%@").count == 2, "\(locale): una sola fecha")
    }

    @Test func elEspañol_diceLoQuePideElEncargo() throws {
        let path = try #require(Bundle.main.path(forResource: "es-419", ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        let resolution = LocaleResolution(bundle: bundle, parentBundle: nil, locale: Locale(identifier: "es-419"))
        let format = Avisos24DeudaText.string("ultimaActividad", resolution: resolution)
        #expect(String(format: format, "2 de noviembre") == "Última actividad: 2 de noviembre.")
    }

    @Test func unaClaveQueNoExiste_vuelveCruda() {
        #expect(Avisos24DeudaText.string("no.existe") == "avisos24Deuda.no.existe")
    }
}
