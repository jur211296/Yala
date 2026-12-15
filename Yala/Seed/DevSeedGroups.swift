//
//  DevSeedGroups.swift
//  Yala
//
//  Seed dev de un grupo de gastos compartidos (perfiles `.grupos` / `.gruposInvitado` /
//  `.gruposSaldado`). Datos LOCALES
//  (sin CKShare ni zona real): los modelos Split* se enlazan por IDs string
//  (groupZoneID / memberID / expenseID), así que el tab Grupos los muestra desde
//  SwiftData directo. El sync (SplitSyncManager) está gateado en modo uitest, por
//  lo que estos records no se suben a CloudKit.
//

#if DEBUG
import Foundation
import SwiftData

enum DevSeedGroups {
    /// - Parameter identifiedCoMembers: perfil `.gruposConHeredero`. Pone `userID` y `memberKey` a los co-miembros
    ///   (nunca a mí), como los deja el pull del canal backend. Con eso `GroupService.ownerExitOffer` encuentra un
    ///   heredero y Ajustes del grupo ofrece «Transferir y salir». Sin él (`.grupos`), ningún co-miembro es elegible y
    ///   el dueño con deuda cae en el callejón sin heredero, que es el otro caso que hay que poder ver.
    static func create(in context: ModelContext, identifiedCoMembers: Bool = false) {
        // 1. Grupo (yo soy owner)
        let group = SplitGroup(
            name: "Viaje a Cusco",
            iconName: "airplane",
            currencyCode: "PEN",
            isOwner: true
        )
        // C3: del canal BACKEND, como todo grupo que puede nacer hoy. Sin esto el seed acuña grupos LEGACY
        // (el default del modelo es `false`, `SplitGroup:52`) y `LegacyGroupsRetirement` los oculta en el
        // arranque siguiente ⇒ los XCUITest de Grupos se quedan sin datos. Ver `devSeed_createsBackendGroups`.
        group.isBackendGroup = true
        context.insert(group)
        let zoneID = group.cloudKitZoneID

        // XCUI de deep link en cold launch: publica el id del PRIMER grupo sembrado para
        // que `-uitest-deeplink-url yala://groups/seeded-first` lo resuelva a un id real en
        // una corrida posterior (el store uitest persiste en disco → 2 launches). El router
        // resuelve `.groupDetail(groupID:)` como `UUID` contra `SplitGroup.id`
        // (GroupsContainerView.openPendingGroupIfAvailable), por eso se expone `id`, NO el zoneID.
        if UITestHooks.isActive {
            UserDefaults.standard.set(group.id.uuidString, forKey: UITestHooks.seededGroupIDKey)
        }

        // 2. Miembros: tú + 2 amigos (todos activos)
        let me = SplitMember(
            groupZoneID: zoneID, displayName: "Tú",
            cloudKitUserRecordID: "uitest-current-user",
            role: "admin", status: .active, isGroupOwner: true, isCurrentUser: true
        )
        let ana = SplitMember(
            groupZoneID: zoneID, displayName: "Ana",
            cloudKitUserRecordID: "uitest-member-ana", status: .active
        )
        let beto = SplitMember(
            groupZoneID: zoneID, displayName: "Beto",
            cloudKitUserRecordID: "uitest-member-beto", status: .active
        )
        let members = [me, ana, beto]
        if identifiedCoMembers { identify([ana, beto]) }
        for m in members { context.insert(m) }
        let memberIDs = members.map { $0.id.uuidString }

        // 3. Gastos + shares (split equal entre los 3). Distribuidos en 4 meses (día 15 de
        //    cada mes) y mezclando PEN + USD + subcategorías reales para ejercitar
        //    balances/stats multi-moneda, el donut por subcategoría y la TENDENCIA mensual
        //    del carrusel del modo "Todas" (≥2 puntos por moneda → el chart de tendencia
        //    se renderiza en ambas páginas).
        let cal = Calendar.current
        func monthsAgo(_ n: Int) -> Date {
            let base = cal.date(byAdding: .month, value: -n, to: Date.now) ?? Date.now
            let comps = cal.dateComponents([.year, .month], from: base)
            return cal.date(from: DateComponents(year: comps.year, month: comps.month, day: 15)) ?? base
        }
        let expenses: [(desc: String, amount: Double, currency: String, payer: SplitMember, subcat: String?, monthsAgo: Int)] = [
            // Hace 3 meses
            ("Hospedaje", 600, "PEN", me, "Alojamiento", 3),
            ("Tour guiado", 150, "USD", ana, "Entretenimiento", 3),
            // Hace 2 meses
            ("Cena grupal", 240, "PEN", ana, "Restaurantes", 2),
            ("Taxi aeropuerto", 50, "USD", beto, "Transporte", 2),
            // Hace 1 mes
            ("Almuerzo criollo", 180, "PEN", beto, "Restaurantes", 1),
            ("Entradas museo", 90, "USD", me, "Entretenimiento", 1),
            // Este mes
            ("Transporte", 90, "PEN", beto, "Transporte", 0),
            ("Mercado", 120, "PEN", ana, "Compras", 0),
            ("Souvenirs", 80, "USD", me, "Compras", 0),
        ]
        for e in expenses {
            let expense = SplitExpense(
                groupZoneID: zoneID, amount: e.amount, currencyCode: e.currency,
                expenseDescription: e.desc, paidByMemberID: e.payer.id.uuidString,
                splitType: "equal",
                subcategoryName: e.subcat
            )
            expense.date = monthsAgo(e.monthsAgo)
            context.insert(expense)
            let perHead = ((e.amount / Double(memberIDs.count)) * 100).rounded() / 100
            for mid in memberIDs {
                let share = SplitShare(
                    expenseID: expense.id, memberID: mid, amount: perHead,
                    isPaid: mid == e.payer.id.uuidString, groupZoneID: zoneID
                )
                context.insert(share)
            }
        }

        // UX 2.2 · L13-2: un pago que Ana apuntó y que me toca confirmar. Pendiente a propósito: los que crea la app iOS
        // nacen confirmados, así que solo llega uno así desde otro dispositivo.
        if UITestHooks.seedPendingSettlement {
            let pending = SplitSettlement(
                groupZoneID: zoneID, fromMemberID: ana.id.uuidString, toMemberID: me.id.uuidString,
                amount: 50, currencyCode: "PEN", date: Date.now
            )
            pending.recordedByMemberID = ana.id.uuidString
            context.insert(pending)
            // Grupos 2.3 · pago por confirmar (opción B): Ana ya saldó los soles con otro pago, confirmado. Saldar lo
            // apuntado (S/ 80, las partes de Ana menos las mías) deja su deuda en soles a cero.
            if UITestHooks.seedPendingSettlementAlreadySettled {
                let settled = SplitSettlement(
                    groupZoneID: zoneID, fromMemberID: ana.id.uuidString, toMemberID: me.id.uuidString,
                    amount: 80, currencyCode: "PEN", date: Date.now
                )
                settled.recordedByMemberID = ana.id.uuidString
                settled.isConfirmed = true
                context.insert(settled)
            }
        }

        // Grupos B · card 10: un grupo aparte, «Ventas con Ana», con solo una venta tuya de S/ 50 y el pago de Ana por
        // confirmar. Aparte porque en «Viaje a Cusco» tus partes de la cena y el almuerzo ya cubren la venta (lo más
        // antiguo primero) y el pago de Ana cubriría el hospedaje, no la venta.
        var sale: (expense: SplitExpense, group: SplitGroup)?
        if UITestHooks.seedGroupSale {
            let saleGroup = SplitGroup(name: UITestHooks.seededSaleGroupName, iconName: "bag", currencyCode: "PEN", isOwner: true)
            saleGroup.isBackendGroup = true
            context.insert(saleGroup)
            let saleZone = saleGroup.cloudKitZoneID
            let me3 = SplitMember(
                groupZoneID: saleZone, displayName: "Tú", cloudKitUserRecordID: "uitest-current-user",
                role: "admin", status: .active, isGroupOwner: true, isCurrentUser: true)
            let ana3 = SplitMember(
                groupZoneID: saleZone, displayName: "Ana", cloudKitUserRecordID: "uitest-member-ana", status: .active)
            context.insert(me3)
            context.insert(ana3)
            let expense = SplitExpense(
                groupZoneID: saleZone, amount: 50, currencyCode: "PEN", expenseDescription: UITestHooks.seededGroupSaleName,
                paidByMemberID: me3.id.uuidString, splitType: "exact", subcategoryName: L10n.Subcategory.freelance)
            expense.date = cal.date(byAdding: .day, value: -3, to: Date.now) ?? Date.now
            context.insert(expense)
            context.insert(SplitShare(expenseID: expense.id, memberID: ana3.id.uuidString, amount: 50, groupZoneID: saleZone))
            let payment = SplitSettlement(
                groupZoneID: saleZone, fromMemberID: ana3.id.uuidString, toMemberID: me3.id.uuidString,
                amount: 50, currencyCode: "PEN", date: Date.now)
            payment.recordedByMemberID = ana3.id.uuidString
            context.insert(payment)
            sale = (expense, saleGroup)
        }

        if UITestHooks.seedGroupCrossDebts {
            seedCrossDebtsGroups(in: context)
        }
        if UITestHooks.seedPersonLoans {
            seedPersonLoansGroup(in: context)
        }
        if UITestHooks.seedGroupCuentasClaras {
            seedCuentasClarasGroup(in: context)
        }

        // ── 2º grupo "Viaje a Lima" (yo owner/activo). Habilita el chip EDITABLE del
        //    composer "Nuevo gasto" (>1 grupo elegible) y el cambio de grupo en el picker.
        //    Ordena DESPUÉS de "Viaje a Cusco" (Cusco < Lima) → no altera el primer
        //    `group_card` que tapean los smoke tests de gasto/borrado.
        let group2 = SplitGroup(
            name: "Viaje a Lima",
            iconName: "airplane",
            currencyCode: "PEN",
            isOwner: true
        )
        group2.isBackendGroup = true  // C3: ver el porqué en el primer grupo.
        context.insert(group2)
        let zone2 = group2.cloudKitZoneID
        let me2 = SplitMember(
            groupZoneID: zone2, displayName: "Tú",
            cloudKitUserRecordID: "uitest-current-user",
            role: "admin", status: .active, isGroupOwner: true, isCurrentUser: true
        )
        let caro = SplitMember(
            groupZoneID: zone2, displayName: "Caro",
            cloudKitUserRecordID: "uitest-member-caro", status: .active
        )
        if identifiedCoMembers { identify([caro]) }
        for m in [me2, caro] { context.insert(m) }
        let member2IDs = [me2, caro].map { $0.id.uuidString }
        let expenses2: [(desc: String, amount: Double, payer: SplitMember, subcat: String?, monthsAgo: Int)] = [
            ("Hotel Miraflores", 400, me2, "Alojamiento", 1),
            ("Ceviche", 120, caro, "Restaurantes", 0),
        ]
        for e in expenses2 {
            let expense = SplitExpense(
                groupZoneID: zone2, amount: e.amount, currencyCode: "PEN",
                expenseDescription: e.desc, paidByMemberID: e.payer.id.uuidString,
                splitType: "equal",
                subcategoryName: e.subcat
            )
            expense.date = monthsAgo(e.monthsAgo)
            context.insert(expense)
            let perHead = ((e.amount / Double(member2IDs.count)) * 100).rounded() / 100
            for mid in member2IDs {
                let share = SplitShare(
                    expenseID: expense.id, memberID: mid, amount: perHead,
                    isPaid: mid == e.payer.id.uuidString, groupZoneID: zone2
                )
                context.insert(share)
            }
        }

        do {
            try context.save()
        } catch {
            print("DevSeedGroups: save error: \(error)")
        }

        // El resto de la semilla no pasa por el puente; la venta sí, para que exista su pata por cobrar.
        if let sale {
            do {
                try GroupTransactionBridge.shared.bridgeExpense(sale.expense, in: sale.group)
            } catch {
                print("DevSeedGroups: bridge de la venta: \(error)")
            }
        }
    }

    /// `-uitest-seed-group-cross-debts` (mejoras necesarias 2.3 · lote 06). «Piso compartido», con «Menos pagos»
    /// apagado: Ana pagó una cena de S/ 120 a partes iguales (Lucía y Beto le deben S/ 40 cada uno) y tú, un taxi de S/ 80
    /// con Beto (te debe S/ 40), del que Beto ya te pagó S/ 10, confirmados. Quedas debiendo S/ 40 a Ana y Beto te debe
    /// S/ 30: en neto debes S/ 10, y la frase de Saldos no puede decir que nadie te debe nada. Tu nombre es «Lucía» para
    /// ver dónde la app escribe «Tú». «Grupo sin gastos» es un grupo recién creado: tú y Ana, nada apuntado.
    /// `-uitest-seed-person-loans`: Diego, persona sin grupo, con un gasto de S/ 85 que pagaste tú a medias (te debe 42.50).
    private static func seedPersonLoansGroup(in context: ModelContext) {
        let group = SplitGroup(
            name: UITestHooks.seededLoanPersonName, iconName: "person", currencyCode: "PEN", isOwner: true)
        group.isBackendGroup = true  // C3: ver el porqué en el primer grupo de `create`.
        group.isPerson = true
        context.insert(group)
        let zone = group.cloudKitZoneID
        let me = SplitMember(
            groupZoneID: zone, displayName: "Lucía", cloudKitUserRecordID: "uitest-current-user",
            role: "admin", status: .active, isGroupOwner: true, isCurrentUser: true)
        let diego = SplitMember(
            groupZoneID: zone, displayName: UITestHooks.seededLoanPersonName,
            cloudKitUserRecordID: "uitest-member-diego", status: .active)
        for m in [me, diego] { context.insert(m) }
        let almuerzo = SplitExpense(
            groupZoneID: zone, amount: 85, currencyCode: "PEN", expenseDescription: "Almuerzo",
            paidByMemberID: me.id.uuidString, splitType: "equal", subcategoryName: "Restaurantes")
        almuerzo.date = Date.now
        context.insert(almuerzo)
        for m in [me, diego] {
            context.insert(SplitShare(
                expenseID: almuerzo.id, memberID: m.id.uuidString, amount: 42.5, isPaid: m.id == me.id, groupZoneID: zone))
        }
    }

    private static func seedCrossDebtsGroups(in context: ModelContext) {
        let group = SplitGroup(
            name: UITestHooks.seededCrossDebtsGroupName, iconName: "house", currencyCode: "PEN", isOwner: true)
        group.isBackendGroup = true  // C3: ver el porqué en el primer grupo de `create`.
        group.simplifyDebts = UITestHooks.seedGroupCrossDebtsSimplified
        context.insert(group)
        let zone = group.cloudKitZoneID
        let me = SplitMember(
            groupZoneID: zone, displayName: "Lucía", cloudKitUserRecordID: "uitest-current-user",
            role: "admin", status: .active, isGroupOwner: true, isCurrentUser: true)
        let ana = SplitMember(groupZoneID: zone, displayName: "Ana", cloudKitUserRecordID: "uitest-member-ana", status: .active)
        let beto = SplitMember(groupZoneID: zone, displayName: "Beto", cloudKitUserRecordID: "uitest-member-beto", status: .active)
        for m in [me, ana, beto] { context.insert(m) }

        let today = Date.now
        let cena = SplitExpense(
            groupZoneID: zone, amount: 120, currencyCode: "PEN", expenseDescription: "Cena en casa",
            paidByMemberID: ana.id.uuidString, splitType: "equal", subcategoryName: "Restaurantes")
        cena.date = today
        context.insert(cena)
        for m in [me, ana, beto] {
            context.insert(SplitShare(
                expenseID: cena.id, memberID: m.id.uuidString, amount: 40, isPaid: m.id == ana.id, groupZoneID: zone))
        }
        let taxi = SplitExpense(
            groupZoneID: zone, amount: 80, currencyCode: "PEN", expenseDescription: "Taxi",
            paidByMemberID: me.id.uuidString, splitType: "exact", subcategoryName: "Transporte")
        taxi.date = today
        context.insert(taxi)
        for m in [me, beto] {
            context.insert(SplitShare(
                expenseID: taxi.id, memberID: m.id.uuidString, amount: 40, isPaid: m.id == me.id, groupZoneID: zone))
        }
        let payment = SplitSettlement(
            groupZoneID: zone, fromMemberID: beto.id.uuidString, toMemberID: me.id.uuidString,
            amount: 10, currencyCode: "PEN", date: today)
        payment.isConfirmed = true
        payment.recordedByMemberID = beto.id.uuidString
        context.insert(payment)

        let empty = SplitGroup(
            name: UITestHooks.seededEmptyGroupName, iconName: "person.2", currencyCode: "PEN", isOwner: true)
        empty.isBackendGroup = true
        context.insert(empty)
        let emptyZone = empty.cloudKitZoneID
        context.insert(SplitMember(
            groupZoneID: emptyZone, displayName: "Lucía", cloudKitUserRecordID: "uitest-current-user",
            role: "admin", status: .active, isGroupOwner: true, isCurrentUser: true))
        context.insert(SplitMember(
            groupZoneID: emptyZone, displayName: "Ana", cloudKitUserRecordID: "uitest-member-ana", status: .active))
    }

    /// `-uitest-seed-group-cuentas-claras` (mascota Yala IA, punto 22): «Cena saldada», un grupo en cero de verdad. Pagaste
    /// S/ 60 a partes iguales con Ana y Beto, y los dos te pagaron sus S/ 20, ya confirmados: nadie debe nada.
    private static func seedCuentasClarasGroup(in context: ModelContext) {
        let group = SplitGroup(
            name: UITestHooks.seededCuentasClarasGroupName, iconName: "fork.knife", currencyCode: "PEN", isOwner: true)
        group.isBackendGroup = true  // C3: ver el porqué en el primer grupo de `create`.
        context.insert(group)
        let zone = group.cloudKitZoneID
        let me = SplitMember(
            groupZoneID: zone, displayName: "Tú", cloudKitUserRecordID: "uitest-current-user",
            role: "admin", status: .active, isGroupOwner: true, isCurrentUser: true)
        let ana = SplitMember(groupZoneID: zone, displayName: "Ana", cloudKitUserRecordID: "uitest-member-ana", status: .active)
        let beto = SplitMember(groupZoneID: zone, displayName: "Beto", cloudKitUserRecordID: "uitest-member-beto", status: .active)
        for m in [me, ana, beto] { context.insert(m) }
        let cena = SplitExpense(
            groupZoneID: zone, amount: 60, currencyCode: "PEN", expenseDescription: "Cena",
            paidByMemberID: me.id.uuidString, splitType: "equal", subcategoryName: "Restaurantes")
        cena.date = .now
        context.insert(cena)
        for m in [me, ana, beto] {
            context.insert(SplitShare(
                expenseID: cena.id, memberID: m.id.uuidString, amount: 20, isPaid: m.id == me.id, groupZoneID: zone))
        }
        for from in [ana, beto] {
            insertSettlement(from: from.id.uuidString, to: me.id.uuidString, amount: 20, currencyCode: "PEN",
                             zoneID: zone, in: context)
        }
    }

    /// Perfil `.ficha`: los grupos de las capturas y el vídeo de la ficha, en el idioma y la divisa de la app. Es el
    /// dataset de `create` (el viaje con Ana y otra persona más un segundo grupo de dos), con los nombres por L10n y los
    /// importes de `DevSeedFicha.Cifras`: el viaje en la divisa principal (× `groupFactor`) y, si la ficha la tiene, la
    /// otra mitad en `groupSecondaryCurrency`. En inglés: «Lisbon trip», te deben $190.00 + €46.67; en portugués de
    /// Brasil: «Viagem ao Rio» en reales, te devem R$ 380,00; en español, «Viaje a Cusco» como siempre.
    /// Las subcategorías son las de la app en ese idioma, para que cada gasto lleve su icono.
    ///
    /// Con `-uitest-seed-marketing` (material público de lanzamiento, que no enseña viajes) los grupos son los de casa:
    /// ver `FichaCasa`. Mismo reparto y mismos pagadores, así que el balance es el mismo: te deben 190 × `groupFactor`.
    static func createFicha(in context: ModelContext, mainCurrency main: String, casa: Bool = UITestHooks.marketingSeed) {
        let cifras = DevSeedFicha.cifras(forMainCurrency: main)
        let cal = Calendar.current
        func monthsAgo(_ n: Int) -> Date {
            let base = cal.date(byAdding: .month, value: -n, to: Date.now) ?? Date.now
            let comps = cal.dateComponents([.year, .month], from: base)
            return cal.date(from: DateComponents(year: comps.year, month: comps.month, day: 15)) ?? base
        }
        typealias Gasto = (desc: String, amount: Double, currency: String, payer: Int, subcat: String?, monthsAgo: Int)

        func seedGroup(name: String, icon: String = "airplane", others: [String], gastos: [Gasto]) -> SplitGroup {
            let group = SplitGroup(name: name, iconName: icon, currencyCode: main, isOwner: true)
            group.isBackendGroup = true  // C3: ver el porqué en `create(in:)`.
            context.insert(group)
            let zoneID = group.cloudKitZoneID
            var members = [SplitMember(
                groupZoneID: zoneID, displayName: L10n.DevSeed.Ficha.memberYou,
                cloudKitUserRecordID: "uitest-current-user",
                role: "admin", status: .active, isGroupOwner: true, isCurrentUser: true
            )]
            for other in others {
                members.append(SplitMember(
                    groupZoneID: zoneID, displayName: other,
                    cloudKitUserRecordID: "uitest-member-ficha-\(other.lowercased())", status: .active
                ))
            }
            for m in members { context.insert(m) }
            let memberIDs = members.map { $0.id.uuidString }
            for g in gastos {
                let payerID = memberIDs[g.payer]
                let expense = SplitExpense(
                    groupZoneID: zoneID, amount: g.amount, currencyCode: g.currency,
                    expenseDescription: g.desc, paidByMemberID: payerID,
                    splitType: "equal",
                    subcategoryName: g.subcat
                )
                expense.date = monthsAgo(g.monthsAgo)
                context.insert(expense)
                let perHead = ((g.amount / Double(memberIDs.count)) * 100).rounded() / 100
                for mid in memberIDs {
                    context.insert(SplitShare(
                        expenseID: expense.id, memberID: mid, amount: perHead,
                        isPaid: mid == payerID, groupZoneID: zoneID
                    ))
                }
            }
            return group
        }

        typealias T = L10n.DevSeed.Ficha
        typealias Sub = L10n.Subcategory
        let k = cifras.groupFactor
        if casa {
            let nombres = FichaCasa.textos(for: AppLocale.current)
            let depa = seedGroup(name: nombres.groupHome, icon: "house.fill", others: [T.memberA, T.memberB], gastos: [
                (nombres.rent, 600 * k, main, 0, Sub.rent, 3),
                (nombres.internet, 240 * k, main, 1, Sub.utilities, 2),
                (nombres.power, 180 * k, main, 2, Sub.utilities, 1),
                (nombres.cleaning, 90 * k, main, 2, Sub.supportStaff, 0),
                (nombres.groceries, 120 * k, main, 1, Sub.supermarkets, 0),
            ])
            _ = seedGroup(name: nombres.groupOffice, icon: "fork.knife", others: [T.memberC], gastos: [
                (nombres.officeLunch, 96 * k, main, 0, Sub.restaurants, 1),
                (nombres.officeCoffee, 30 * k, main, 1, Sub.restaurants, 0),
            ])
            if UITestHooks.isActive {
                UserDefaults.standard.set(depa.id.uuidString, forKey: UITestHooks.seededGroupIDKey)
            }
            do {
                try context.save()
            } catch {
                print("DevSeedGroups: ficha (casa) save error: \(error)")
            }
            return
        }
        // Índice del pagador: 0 = tú, 1 = Ana, 2 = Beto/Ben. Mismo reparto que `create`: te deben 190 × k.
        var trip: [Gasto] = [
            (T.expenseLodging, 600 * k, main, 0, Sub.travel, 3),
            (T.expenseGroupDinner, 240 * k, main, 1, Sub.restaurants, 2),
            (T.expenseLocalMeal, 180 * k, main, 2, Sub.restaurants, 1),
            (T.expenseTransport, 90 * k, main, 2, Sub.publicTransport, 0),
            (T.expenseGroceries, 120 * k, main, 1, Sub.supermarkets, 0),
        ]
        if let secondary = cifras.groupSecondaryCurrency {
            trip += [
                (T.expenseTour, 150, secondary, 1, Sub.shows, 3),
                (T.expenseAirportTaxi, 50, secondary, 2, Sub.rideshare, 2),
                (T.expenseMuseum, 90, secondary, 0, Sub.shows, 1),
                (T.expenseSouvenirs, 80, secondary, 0, Sub.gifts, 0),
            ]
        }
        let tripGroup = seedGroup(name: T.groupTrip, others: [T.memberA, T.memberB], gastos: trip)
        _ = seedGroup(name: T.groupWeekend, others: [T.memberC], gastos: [
            (T.expenseWeekendStay, 400 * k, main, 0, Sub.travel, 1),
            (T.expenseWeekendMeal, 120 * k, main, 1, Sub.restaurants, 0),
        ])
        if UITestHooks.isActive {
            UserDefaults.standard.set(tripGroup.id.uuidString, forKey: UITestHooks.seededGroupIDKey)
        }
        do {
            try context.save()
        } catch {
            print("DevSeedGroups: ficha save error: \(error)")
        }
    }

    /// Nombres de los grupos de casa de `-uitest-seed-marketing`, en los tres idiomas de la ficha (es, en, pt-BR). Solo
    /// semilla DEBUG para grabar material público: van aquí y no al catálogo, como los de `createFichaMX`. Otro idioma
    /// sale en inglés.
    struct FichaCasa: Equatable {
        let groupHome: String, groupOffice: String
        let rent: String, internet: String, power: String, cleaning: String, groceries: String
        let officeLunch: String, officeCoffee: String
        /// El presupuesto de mascota sin nombre propio (el de `realista` lleva el de una mascota real).
        let budgetPet: String

        static func textos(for locale: Locale) -> FichaCasa {
            switch locale.language.languageCode?.identifier {
            case "es":
                return FichaCasa(groupHome: "Depa compartido", groupOffice: "Almuerzos de la oficina",
                                 rent: "Alquiler", internet: "Internet", power: "Luz y agua", cleaning: "Limpieza",
                                 groceries: "Mercado", officeLunch: "Menú del viernes", officeCoffee: "Café",
                                 budgetPet: "Mascota")
            case "pt":
                return FichaCasa(groupHome: "Apê compartilhado", groupOffice: "Almoços do escritório",
                                 rent: "Aluguel", internet: "Internet", power: "Luz e água", cleaning: "Faxina",
                                 groceries: "Mercado", officeLunch: "Almoço de sexta", officeCoffee: "Café",
                                 budgetPet: "Pet")
            default:
                return FichaCasa(groupHome: "Shared apartment", groupOffice: "Office lunches",
                                 rent: "Rent", internet: "Internet", power: "Utilities", cleaning: "Cleaning",
                                 groceries: "Groceries", officeLunch: "Friday lunch", officeCoffee: "Coffee",
                                 budgetPet: "Pet")
            }
        }
    }

    /// Perfil `.fichaMX`: los grupos de las capturas de la ficha en es-MX. Tres grupos en MXN, de 3 a 5
    /// miembros, con saldos abiertos para que la lista y el detalle tengan «te deben» y «debes».
    /// Todo canal backend (`isBackendGroup`), por el mismo motivo que `create`.
    static func createFichaMX(in context: ModelContext) {
        let cal = Calendar.current
        func daysAgo(_ n: Int) -> Date {
            cal.date(byAdding: .day, value: -n, to: Date.now) ?? Date.now
        }
        typealias Gasto = (desc: String, amount: Double, payer: Int, subcat: String?, daysAgo: Int)

        func seedGroup(name: String, icon: String, color: String, others: [String], gastos: [Gasto]) -> SplitGroup {
            let group = SplitGroup(name: name, iconName: icon, colorHex: color, currencyCode: "MXN", isOwner: true)
            group.isBackendGroup = true
            context.insert(group)
            let zoneID = group.cloudKitZoneID
            var members = [SplitMember(
                groupZoneID: zoneID, displayName: "Tú",
                cloudKitUserRecordID: "uitest-current-user",
                role: "admin", status: .active, isGroupOwner: true, isCurrentUser: true
            )]
            for other in others {
                members.append(SplitMember(
                    groupZoneID: zoneID, displayName: other,
                    cloudKitUserRecordID: "uitest-member-\(other.lowercased())", status: .active
                ))
            }
            for m in members { context.insert(m) }
            let memberIDs = members.map { $0.id.uuidString }
            for g in gastos {
                let payerID = memberIDs[g.payer]
                let expense = SplitExpense(
                    groupZoneID: zoneID, amount: g.amount, currencyCode: "MXN",
                    expenseDescription: g.desc, paidByMemberID: payerID,
                    splitType: "equal",
                    subcategoryName: g.subcat
                )
                expense.date = daysAgo(g.daysAgo)
                context.insert(expense)
                let perHead = ((g.amount / Double(memberIDs.count)) * 100).rounded() / 100
                for mid in memberIDs {
                    context.insert(SplitShare(
                        expenseID: expense.id, memberID: mid, amount: perHead,
                        isPaid: mid == payerID, groupZoneID: zoneID
                    ))
                }
            }
            return group
        }

        // Índice del pagador: 0 = tú, 1… = `others` en orden.
        let oaxaca = seedGroup(
            name: "Viaje a Oaxaca", icon: "airplane", color: "#F97316",
            others: ["Mariana", "Diego", "Sofía"],
            gastos: [
                ("Casa en Jalatlaco", 7200, 0, "Alojamiento", 12),
                ("Cena en el centro", 2480, 1, "Restaurantes", 11),
                ("Tour a Hierve el Agua", 1600, 2, "Entretenimiento", 10),
                ("Gasolina", 1150, 0, "Transporte", 10),
                ("Mezcalería", 960, 3, "Restaurantes", 9),
                ("Mercado 20 de Noviembre", 640, 1, "Compras", 9),
            ]
        )
        _ = seedGroup(
            name: "Depa Roma Norte", icon: "house.fill", color: "#0EA5E9",
            others: ["Valeria", "Andrés"],
            gastos: [
                ("Renta de octubre", 21000, 1, nil, 11),
                ("Internet", 599, 0, nil, 8),
                ("Luz", 840, 2, nil, 6),
                ("Súper de la semana", 2350, 0, "Compras", 3),
                ("Garrafones de agua", 180, 2, "Compras", 1),
            ]
        )
        _ = seedGroup(
            name: "Carne asada del sábado", icon: "flame.fill", color: "#EF4444",
            others: ["Luis", "Fer", "Pau", "Emilio"],
            gastos: [
                ("Arrachera y chorizo", 1350, 1, "Compras", 2),
                ("Cervezas", 720, 0, "Compras", 2),
                ("Carbón y tortillas", 280, 2, "Compras", 2),
            ]
        )
        if UITestHooks.isActive {
            UserDefaults.standard.set(oaxaca.id.uuidString, forKey: UITestHooks.seededGroupIDKey)
        }
        do {
            try context.save()
        } catch {
            print("DevSeedGroups: fichaMX save error: \(error)")
        }
    }

    /// Variante SALDADA (perfil `.gruposSaldado`): el MISMO dataset de `create` (2 grupos, multi-moneda,
    /// yo owner) MÁS las liquidaciones CONFIRMADAS que dejan el neto del usuario actual en CERO en todos
    /// sus grupos y monedas. Es el único perfil con grupos VIVOS y SIN deuda, que es el estado que ofrece
    /// el batch D10 «Salir de todos mis grupos» de Ajustes de Grupos (`offersLeaveAllGroups` exige
    /// `hasGroups && !hasOutstandingDebt`): `create` deja al usuario acreedor por construcción (+190 PEN y
    /// +46,66 USD en Cusco, +140 PEN en Lima) y `createAsInvitee` lo deja deudor, así que ninguno de los
    /// dos ejercita esa rama.
    ///
    /// Los montos NO están hardcodeados: se derivan de los balances REALES de `GroupBalanceService`, así
    /// que editar la lista de gastos de `create` no rompe el invariante "neto del usuario = 0". El usuario
    /// se liquida PRIMERO (cero exacto garantizado); con lo que queda se cuadra al resto entre sí, donde sí
    /// puede quedar un residuo de céntimos del redondeo de las shares (`600/3` cuadra, `50/3` no).
    /// Igual que `create`: datos LOCALES sin CKShare/zona (el sync uitest está gateado).
    static func createSettled(in context: ModelContext) {
        create(in: context)
        do {
            for group in try context.fetch(FetchDescriptor<SplitGroup>()) {
                let zoneID = group.cloudKitZoneID
                let members = try context.fetch(FetchDescriptor<SplitMember>(
                    predicate: #Predicate { $0.groupZoneID == zoneID }))
                let expenses = try context.fetch(FetchDescriptor<SplitExpense>(
                    predicate: #Predicate { $0.groupZoneID == zoneID }))
                let shares = try context.fetch(FetchDescriptor<SplitShare>(
                    predicate: #Predicate { $0.groupZoneID == zoneID }))
                let settlements = try context.fetch(FetchDescriptor<SplitSettlement>(
                    predicate: #Predicate { $0.groupZoneID == zoneID }))
                // Sin member propio no hay neto que liquidar (ni resumen de deuda que producir).
                guard let me = members.first(where: { $0.isCurrentUser }) else { continue }

                let balances = GroupBalanceService.calculateBalances(
                    expenses: expenses, shares: shares, members: members, settlements: settlements)
                // Un grupo cross-currency aporta un neto POR moneda y la deuda se detecta si CUALQUIERA
                // pasa de epsilon (`AccountDeletionDebtLogic`) ⇒ hay que saldar todas.
                for (currency, perCurrency) in Dictionary(grouping: balances, by: \.currencyCode) {
                    settleToZero(
                        nets: Dictionary(perCurrency.map { ($0.memberID, $0.netBalance) },
                                        uniquingKeysWith: { first, _ in first }),
                        myMemberID: me.id.uuidString,
                        currencyCode: currency,
                        zoneID: zoneID,
                        in: context)
                }
            }
            try context.save()
        } catch {
            print("DevSeedGroups: createSettled error: \(error)")
        }
    }

    /// Mismo umbral que `GroupBalanceService` / `AccountDeletionDebtLogic`.
    private static let settleEpsilon: Double = 0.01

    /// Emite las liquidaciones confirmadas de UNA moneda de UN grupo. Primero la del usuario (su neto
    /// ENTERO contra el neto opuesto más grande → cero exacto, sin depender de que el resto cuadre);
    /// después un greedy mayor-deudor ↔ mayor-acreedor con lo que queda.
    private static func settleToZero(
        nets: [String: Double],
        myMemberID: String,
        currencyCode: String,
        zoneID: String,
        in context: ModelContext
    ) {
        var nets = nets
        let myNet = nets[myMemberID] ?? 0
        if abs(myNet) > settleEpsilon {
            let others = nets.filter { $0.key != myMemberID }
            // Neto > 0 = me deben ⇒ me paga el que más debe. Neto < 0 = debo ⇒ le pago al que más se le debe.
            let counterparty = myNet > 0
                ? others.min(by: { $0.value < $1.value })?.key
                : others.max(by: { $0.value < $1.value })?.key
            if let counterparty {
                insertSettlement(
                    from: myNet > 0 ? counterparty : myMemberID,
                    to: myNet > 0 ? myMemberID : counterparty,
                    amount: abs(myNet), currencyCode: currencyCode, zoneID: zoneID, in: context)
                nets[myMemberID] = 0
                // La liquidación traslada el neto del usuario ENTERO a la contraparte (en los dos sentidos:
                // el `from` suma al `paid` y el `to` al `owes`, así que el delta es `myNet` con su signo).
                nets[counterparty, default: 0] += myNet
            }
        }

        // Resto: empareja al mayor deudor con el mayor acreedor. Cada vuelta deja a uno de los dos en cero
        // ⇒ el tope de iteraciones es holgado y garantiza terminación pase lo que pase con el redondeo.
        for _ in 0..<nets.count {
            guard let creditor = nets.max(by: { $0.value < $1.value }), creditor.value > settleEpsilon,
                  let debtor = nets.min(by: { $0.value < $1.value }), debtor.value < -settleEpsilon
            else { break }
            let amount = (min(creditor.value, -debtor.value) * 100).rounded() / 100
            insertSettlement(from: debtor.key, to: creditor.key, amount: amount,
                             currencyCode: currencyCode, zoneID: zoneID, in: context)
            nets[creditor.key] = creditor.value - amount
            nets[debtor.key] = debtor.value + amount
        }
    }

    private static func insertSettlement(
        from: String,
        to: String,
        amount: Double,
        currencyCode: String,
        zoneID: String,
        in context: ModelContext
    ) {
        let settlement = SplitSettlement(
            groupZoneID: zoneID, fromMemberID: from, toMemberID: to,
            amount: amount, currencyCode: currencyCode)
        // `calculateBalances` solo aplica las CONFIRMADAS — sin esto el neto no se movería.
        settlement.isConfirmed = true
        context.insert(settlement)
    }

    /// Variante invitado (perfil `.gruposInvitado`): el MISMO grupo "Viaje a Cusco" pero
    /// desde la perspectiva de un miembro NO-owner recién unido — simula el 2º usuario
    /// cross-device SALTANDO el accept de CKShare (imposible en sim). "Tú" es
    /// `isCurrentUser` pero NO owner/admin; Ana es la owner/admin. Los montos dejan al
    /// usuario actual como DEUDOR neto (debe 260 a Ana + 10 a Beto) → habilita QA del
    /// Caso C (yo pago una liquidación → opt-in con bridge OFF), imposible con `create`
    /// (ahí soy acreedor). Incluye 1 gasto propio ("Souvenirs", Caso A del invitado).
    /// Combinable con `-uitest-group-invite`: CON el flag actúo como usuario solo-grupos
    /// (par virtual M5); SIN él, como usuario completo que es miembro no-owner.
    /// Igual que `create`: datos LOCALES sin CKShare/zona (el sync uitest está gateado).
    static func createAsInvitee(in context: ModelContext) {
        // 1. Grupo (NO soy owner — me uní por invitación)
        let group = SplitGroup(
            name: "Viaje a Cusco",
            iconName: "airplane",
            currencyCode: "PEN",
            isOwner: false
        )
        group.isBackendGroup = true  // C3: ver el porqué en `create(in:)`.
        // Card jqgy: con `-uitest-invitee-frozen`, el grupo se movió a la nube y «Tú» aún no volvió a entrar.
        if UITestHooks.inviteeGroupFrozen {
            group.isBackendGroup = false
            group.movedToBackendAt = Date.now
        }
        context.insert(group)
        let zoneID = group.cloudKitZoneID

        // 2. Miembros: Ana (owner/admin), tú (invitado activo, no-owner), Beto. Todos activos.
        let ana = SplitMember(
            groupZoneID: zoneID, displayName: "Ana",
            cloudKitUserRecordID: "uitest-member-ana",
            role: "admin", status: .active, isGroupOwner: true
        )
        // Con `-uitest-invitee-admin`, admin sin ser dueño (card yd2w).
        let me = SplitMember(
            groupZoneID: zoneID, displayName: "Tú",
            cloudKitUserRecordID: "uitest-current-user",
            role: UITestHooks.inviteeIsAdmin ? "admin" : "member",
            status: .active, isCurrentUser: true
        )
        let beto = SplitMember(
            groupZoneID: zoneID, displayName: "Beto",
            cloudKitUserRecordID: "uitest-member-beto", status: .active
        )
        let members = [ana, me, beto]
        for m in members { context.insert(m) }
        let memberIDs = members.map { $0.id.uuidString }

        // 3. Gastos + shares (split equal entre los 3). Configurados para que el usuario
        //    actual ("Tú") quede DEUDOR neto: Ana/Beto pagan casi todo (Caso B) y un único
        //    gasto propio ("Souvenirs", Caso A del invitado) deja a los otros debiéndome poco.
        //    Net tras simplificar: debo 260 a Ana + 10 a Beto (montos exactos, sin redondeo).
        let expenses: [(desc: String, amount: Double, payer: SplitMember)] = [
            ("Hospedaje", 600, ana),     // Caso B: Ana pagó → debo 200 a Ana
            ("Cena grupal", 240, ana),   // Caso B: Ana pagó → debo 80 a Ana
            ("Transporte", 90, beto),    // Caso B: Beto pagó → debo 30 a Beto
            ("Souvenirs", 60, me),       // Caso A (yo pagué) → me deben 20 c/u
        ]
        for e in expenses {
            let expense = SplitExpense(
                groupZoneID: zoneID, amount: e.amount, currencyCode: "PEN",
                expenseDescription: e.desc, paidByMemberID: e.payer.id.uuidString,
                splitType: "equal"
            )
            context.insert(expense)
            let perHead = ((e.amount / Double(memberIDs.count)) * 100).rounded() / 100
            for mid in memberIDs {
                let share = SplitShare(
                    expenseID: expense.id, memberID: mid, amount: perHead,
                    isPaid: mid == e.payer.id.uuidString, groupZoneID: zoneID
                )
                context.insert(share)
            }
        }

        // Card jqgy: en el grupo congelado ya había un saldo inicial de antes de la migración (Beto le debe 50 a Ana),
        // para ver que la sección lo enseña pero no deja tocarlo.
        if UITestHooks.inviteeGroupFrozen {
            let opening = SplitExpense(
                groupZoneID: zoneID, amount: 50, currencyCode: "PEN",
                expenseDescription: L10n.Groups.OpeningBalance.entryDescription,
                paidByMemberID: ana.id.uuidString, splitType: "exact",
                isOpeningBalance: true
            )
            context.insert(opening)
            context.insert(SplitShare(
                expenseID: opening.id, memberID: beto.id.uuidString, amount: 50,
                isPaid: false, groupZoneID: zoneID
            ))
        }

        // Hallazgo h-ccbb43d7c5: dos saldos de Beto con Ana en soles, de antes de la regla «uno por pareja». El viejo primero.
        if UITestHooks.openingBalanceLegacyPair {
            for (amount, secondsAgo) in [(50.0, 7_200.0), (30.0, 3_600.0)] {
                let opening = SplitExpense(
                    groupZoneID: zoneID, amount: amount, currencyCode: "PEN",
                    expenseDescription: L10n.Groups.OpeningBalance.entryDescription,
                    paidByMemberID: ana.id.uuidString, splitType: "exact",
                    isOpeningBalance: true
                )
                opening.createdAt = Date.now.addingTimeInterval(-secondsAgo)
                context.insert(opening)
                context.insert(SplitShare(
                    expenseID: opening.id, memberID: beto.id.uuidString, amount: amount,
                    isPaid: false, groupZoneID: zoneID
                ))
            }
        }

        do {
            try context.save()
        } catch {
            print("DevSeedGroups: createAsInvitee save error: \(error)")
        }
    }

    /// Grupo del canal backend donde el member propio llegó POR EL PULL: sin `isCurrentUser`.
    ///
    /// Es el estado que de verdad ocurre en producción y que ningún otro perfil reproduce, porque
    /// todos siembran el flag a mano (`create` :46 y :121, `createAsInvitee` :302). Sin él, la suite
    /// de UI no puede distinguir «la app me reconoce» de «la app da por hecho que soy yo», que es
    /// justo lo que hay que probar de la resolución de identidad.
    ///
    /// Cómo se reconoce al usuario aquí: por `cloudKitUserRecordID`, que
    /// `-uitest-icloud-identity` siembra con este mismo literal. El flag se deja APAGADO a
    /// propósito — encenderlo devolvería la ceguera.
    ///
    /// El usuario es ADMIN para poder ejercitar las acciones de administración, y hay un miembro
    /// PENDIENTE para que esas acciones tengan sobre quién actuar.
    static func createAsBackendJoiner(in context: ModelContext) {
        let group = SplitGroup(
            name: "Viaje a Cusco",
            iconName: "airplane",
            currencyCode: "PEN",
            isOwner: false
        )
        group.isBackendGroup = true
        context.insert(group)
        let zoneID = group.cloudKitZoneID
        // Sin esto el token `seeded-first` del deep link no resuelve y los tests de este perfil
        // mueren antes de llegar a la pantalla — el rojo dice «no se abrió el detalle» y no menciona
        // el fixture. Mismo motivo y misma forma que en `create(in:)`.
        if UITestHooks.isActive {
            UserDefaults.standard.set(group.id.uuidString, forKey: UITestHooks.seededGroupIDKey)
        }

        // Ana es la dueña. Yo soy admin, y mi fila viene del pull: identidad por recordName y
        // `isCurrentUser` APAGADO — el corazón de este perfil.
        let ana = SplitMember(
            groupZoneID: zoneID, displayName: "Ana",
            cloudKitUserRecordID: "uitest-member-ana",
            role: "admin", status: .active, isGroupOwner: true
        )
        let me = SplitMember(
            groupZoneID: zoneID, displayName: "Tú",
            cloudKitUserRecordID: "uitest-current-user",
            role: "admin", status: .active
        )
        let pendiente = SplitMember(
            groupZoneID: zoneID, displayName: "Carla",
            cloudKitUserRecordID: "uitest-member-carla",
            status: .pendingApproval
        )
        for m in [ana, me, pendiente] { context.insert(m) }

        do {
            try context.save()
        } catch {
            print("DevSeedGroups: createAsBackendJoiner save error: \(error)")
        }
    }

    /// Grupo del canal backend donde **YO** soy el miembro PENDIENTE de aprobación: el estado exacto
    /// que Jürgen reportó el 2026-08-28 desde TestFlight (se une por enlace, el grupo le sale en la
    /// lista, y al tocarlo entraba).
    ///
    /// Es el espejo de `createAsBackendJoiner` con los papeles cambiados: allí la pendiente es Carla y
    /// yo soy admin activo; aquí la dueña es Ana y **el pendiente soy yo**. Sin este perfil la puerta
    /// del grupo no tiene ninguna red determinista — no había forma de montar un XCUITest del caso.
    ///
    /// `isCurrentUser` APAGADO a propósito, igual que en su hermano: `GroupsSyncClient.applyMember`
    /// nunca lo enciende, así que encenderlo aquí probaría un camino que en producción no ocurre.
    ///
    /// **El grupo lleva un gasto sembrado**, y no es decorado: sin él, «el pendiente no ve contenido
    /// financiero» pasaría por el motivo equivocado —no hay nada que ver— en vez de porque la puerta
    /// está cerrada. Con él, el rojo distingue las dos cosas.
    static func createAsPendingMember(in context: ModelContext) {
        let group = SplitGroup(
            name: "Cena de amigos",
            iconName: "fork.knife",
            currencyCode: "PEN",
            isOwner: false
        )
        group.isBackendGroup = true
        context.insert(group)
        let zoneID = group.cloudKitZoneID
        // Mismo motivo que en `create(in:)` y `createAsBackendJoiner(in:)`: sin publicar el id, el
        // token `seeded-first` del deep link no resuelve y el test muere antes de la pantalla.
        if UITestHooks.isActive {
            UserDefaults.standard.set(group.id.uuidString, forKey: UITestHooks.seededGroupIDKey)
        }

        let ana = SplitMember(
            groupZoneID: zoneID, displayName: "Ana",
            cloudKitUserRecordID: "uitest-member-ana",
            role: "admin", status: .active, isGroupOwner: true
        )
        let beto = SplitMember(
            groupZoneID: zoneID, displayName: "Beto",
            cloudKitUserRecordID: "uitest-member-beto", status: .active
        )
        // Yo: pendiente de que Ana me apruebe. El corazón del perfil.
        let me = SplitMember(
            groupZoneID: zoneID, displayName: "Tú",
            cloudKitUserRecordID: "uitest-current-user",
            status: .pendingApproval
        )
        for m in [ana, beto, me] { context.insert(m) }

        let expense = SplitExpense(
            groupZoneID: zoneID, amount: 120, currencyCode: "PEN",
            expenseDescription: "Pizzas", paidByMemberID: ana.id.uuidString,
            splitType: "equal"
        )
        context.insert(expense)

        do {
            try context.save()
        } catch {
            print("DevSeedGroups: createAsPendingMember save error: \(error)")
        }
    }

    /// Identidad del canal backend para miembros sembrados: `userID` (el `user_id` del wire) y `memberKey`. Valores
    /// deterministas por nombre, para que el heredero que replica `GroupOwnerExitLogic.designatedHeir` sea el mismo en
    /// cada corrida.
    private static func identify(_ members: [SplitMember]) {
        for m in members {
            let slug = m.displayName.lowercased()
            m.userID = "uitest-user-\(slug)"
            m.memberKey = "uitest-key-\(slug)"
        }
    }

    /// Perfil `.gruposRechazado`: un grupo de Ana donde **mi** solicitud fue RECHAZADA.
    ///
    /// Es el espejo de `createAsPendingMember` con el estado siguiente: el cliente ya sabe pintar el aviso de rechazo
    /// (`GroupDetailView`, `PendingApprovalBanner(state: .rejected)`) y su botón, que quita el grupo de ESTE teléfono,
    /// pero el estado solo llegaba por un pull real. Lo que sigue siendo de aparato es que el rechazo LLEGUE por el
    /// canal, no cómo se ve.
    ///
    /// `isCurrentUser` APAGADO, igual que su hermano: el pull no lo enciende nunca, así que la app me reconoce por
    /// `cloudKitUserRecordID` y el test lanza con `-uitest-icloud-identity`. El grupo lleva un gasto para que el
    /// detalle no esté vacío por otro motivo.
    static func createAsRejectedMember(in context: ModelContext) {
        let group = SplitGroup(
            name: "Asado del sábado",
            iconName: "flame",
            currencyCode: "PEN",
            isOwner: false
        )
        group.isBackendGroup = true
        context.insert(group)
        let zoneID = group.cloudKitZoneID
        if UITestHooks.isActive {
            UserDefaults.standard.set(group.id.uuidString, forKey: UITestHooks.seededGroupIDKey)
        }

        let ana = SplitMember(
            groupZoneID: zoneID, displayName: "Ana",
            cloudKitUserRecordID: "uitest-member-ana",
            role: "admin", status: .active, isGroupOwner: true
        )
        // Yo: rechazado. El corazón del perfil.
        let me = SplitMember(
            groupZoneID: zoneID, displayName: "Tú",
            cloudKitUserRecordID: "uitest-current-user",
            status: .rejected
        )
        for m in [ana, me] { context.insert(m) }

        let expense = SplitExpense(
            groupZoneID: zoneID, amount: 90, currencyCode: "PEN",
            expenseDescription: "Carbón y carne", paidByMemberID: ana.id.uuidString,
            splitType: "equal"
        )
        context.insert(expense)

        do {
            try context.save()
        } catch {
            print("DevSeedGroups: createAsRejectedMember save error: \(error)")
        }
    }

    /// Borra TODOS los modelos de grupos (Split* + GroupBridgePreference) del store local.
    /// Lo usa el reset del modo uitest: `DataWipeService.wipeAllUserData` los preserva a
    /// propósito (decisión de producto — los grupos son compartidos vía CloudKit y el
    /// usuario los abandona, no los borra). Sin esto, re-sembrar el perfil `.grupos`
    /// apilaría un "Viaje a Cusco" duplicado encima del residual de la corrida anterior.
    /// Los Split* no tienen `@Relationship` entre sí (se enlazan por `groupZoneID`), así
    /// que el orden de borrado es indiferente.
    ///
    /// **Y el outbox de Grupos (`GroupSyncOutbox`), desde el 2026-09-15.** Vive en
    /// `YalaSyncMeta-UITest`, que es persistente, y `wipeAllUserData` no toca sync-meta. La fila que
    /// siembra `-uitest-groups-outbox-pending` bloquea todo cierre privado mientras exista: sin esta
    /// línea, una sola corrida con el arg dejaría bloqueados los cierres de las siguientes.
    static func reset(in context: ModelContext) {
        deleteAll(SplitShare.self, in: context)
        deleteAll(SplitExpense.self, in: context)
        deleteAll(SplitSettlement.self, in: context)
        deleteAll(SplitMember.self, in: context)
        deleteAll(SplitGroup.self, in: context)
        deleteAll(GroupBridgePreference.self, in: context)
        deleteAll(GroupSyncOutbox.self, in: context)
        do {
            try context.save()
        } catch {
            print("DevSeedGroups: reset save error: \(error)")
        }
    }

    /// `-uitest-groups-outbox-pending`: UNA fila VIVA (`rejectedReason == nil`) en el outbox de Grupos.
    ///
    /// Es lo que cuenta `CloudSessionSignOut.liveGroupsPendingCount`, y con eso el cierre privado (C) se
    /// bloquea con `.sessionExpired` antes de tocar nada. No hace falta que el grupo exista: el conteo es
    /// sobre el outbox, y sin sesión nadie intenta subirla.
    static func seedPendingOutboxRow(in context: ModelContext) {
        context.insert(GroupSyncOutbox(
            syncID: UUID(), groupID: "uitest-pending-group", entityType: "split_expense",
            op: .upsert, hlc: "0", fieldsJSON: "{}", author: "uitest"))
        do {
            try context.save()
        } catch {
            print("DevSeedGroups: seedPendingOutboxRow save error: \(error)")
        }
    }

    private static func deleteAll<T: PersistentModel>(_ type: T.Type, in context: ModelContext) {
        do {
            try context.delete(model: T.self)
        } catch {
            print("DevSeedGroups: Error deleting \(T.self): \(error)")
        }
    }
}
#endif
