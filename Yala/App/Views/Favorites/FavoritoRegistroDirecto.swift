//
//  FavoritoRegistroDirecto.swift
//  Yala
//
//  «Registrar» al deslizar un favorito: lo guarda con fecha de hoy sin abrir el formulario, como «Registrar ahora» en la
//  web. Guarda el propio modelo del formulario, para que tasas, saldos y widgets salgan igual por los dos caminos.
//

import SwiftData
import SwiftUI

@MainActor
enum FavoritoRegistroDirecto {
    /// Solo lo que se puede guardar sin preguntar nada, la misma regla que la web (`listoParaRegistrar`): monto y cuenta
    /// y, además, categoría o, en una transferencia, un destino distinto.
    static func estaListo(_ favorite: FavoritePayment) -> Bool {
        guard let amount = favorite.amount, amount > 0, let account = favorite.account, !account.isArchived else {
            return false
        }
        guard favorite.type == .transfer else { return favorite.subcategory != nil }
        guard let destination = favorite.destinationAccount, !destination.isArchived else { return false }
        return destination.persistentModelID != account.persistentModelID
    }

    /// Los registros guardados (las dos patas de una transferencia), o `nil` si no se guardó nada.
    static func registrar(_ favorite: FavoritePayment, context: ModelContext) async -> [TransactionItem]? {
        guard estaListo(favorite) else { return nil }
        let form = NewTransactionViewModel()
        form.setContext(context)
        form.rellenar(con: favorite, context: context)
        // Un registro hecho sin escribir nada se reconoce en la lista por el nombre del favorito.
        if form.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { form.note = favorite.name }
        if form.needsExchangeRate {
            form.exchangeRate = 0
            await form.loadExchangeRate(context: context)
            // Sin tasa no se sabe cuánto llega, y aquí nadie lo ve antes de guardar.
            guard form.exchangeRate > 0, form.destinationAmount > 0 else { return nil }
        }
        return form.save(context: context)
    }
}

extension NewTransactionViewModel {
    /// Pone un favorito en el formulario: tipo, cuenta, categoría, monto, descripción y etiquetas (UX 2.2 · L2-13). En una
    /// transferencia entre monedas falta cargar la tasa (`loadExchangeRate`).
    func rellenar(con favorite: FavoritePayment, context: ModelContext) {
        if favorite.type == .transfer {
            rellenarTransferencia(con: favorite)
            return
        }

        transactionType = favorite.type

        if let amount = favorite.amount, amount > 0 {
            amountString = AmountInputHelper.formatWithGrouping(amount, locale: amountLocale)
        }

        if let account = favorite.account {
            // Con una tarjeta, la divisa del favorito decide la línea (entrega 3).
            let favoriteCurrency = favorite.currencyCode ?? account.currencyCode
            let target = routed(account, toCurrency: favoriteCurrency)
            selectedAccount = target
            sourceAccount = account
            currencyCode = target.currencyCode
            // Si la cuenta no tiene esa divisa, el importe la conserva sin convertir (card 4k2q).
            keepAmountCurrency(favoriteCurrency, for: target)
        }

        quitarGasto()
        selectedSubcategory = favorite.subcategory

        if let needRaw = favorite.needOverride {
            selectedNeed = SubcategoryNeed(rawValue: needRaw)
        } else {
            selectedNeed = favorite.subcategory?.need
        }

        // CSV-mirror SSOT via resolver + TagResolver.
        selectedTags = TagResolver.fetchOrEmpty(
            ids: favorite.resolvedTagIDs(scheduleBackfill: true) ?? [],
            in: context,
            errorContext: "NewTransactionViewModel/rellenar-favorito"
        )

        if let note = favorite.note, !note.isEmpty {
            self.note = note
        }
    }

    /// Un favorito de transferencia pone el tipo con su origen y su destino (L2-14), por el mismo camino que elegir
    /// «Transferencia». Uno guardado antes de 2.2 no tiene destino: va con el destino vacío, que la línea de lo que
    /// falta sobre «Guardar» ya señala. Nunca «Sin configurar».
    private func rellenarTransferencia(con favorite: FavoritePayment) {
        selectedSubcategory = nil
        sourceAccount = favorite.account
        // Una cuenta archivada después de guardar el favorito no se ofrece: el selector tampoco la enseña.
        destinationAccount = favorite.destinationAccount.flatMap { $0.isArchived ? nil : $0 }
        transactionType = .transfer
        prepareForTransfer(allAccounts: accounts)
        if favorite.destinationAccount == nil || favorite.destinationAccount?.isArchived == true {
            destinationAccount = nil
        }
        if let amount = favorite.amount, amount > 0 {
            amountString = AmountInputHelper.formatWithGrouping(amount, locale: amountLocale)
        }
        if let note = favorite.note, !note.isEmpty {
            self.note = note
        }
    }
}
