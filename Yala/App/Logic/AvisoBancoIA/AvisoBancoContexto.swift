//
//  AvisoBancoContexto.swift
//  Yala
//
//  La lista que la lectura del correo usa para proponer categoría y cuenta (2.3, aviso-banco-push): los NOMBRES de las
//  subcategorías visibles y de las cuentas elegibles, con su clase y su divisa. Nunca saldos ni números de cuenta: el
//  tipo no tiene sitio para ellos, a propósito (mismo criterio que `CuentaSolaAlLeerPeticion`).
//
//  El aviso llega al gateway cuando la app no está, así que la lista se sube antes (`POST /mail/context`) y el gateway la
//  guarda 90 días. Solo con el reenvío configurado (que ya exige los datos en la nube, donde esos nombres viven), y solo
//  si cambió o han pasado 7 días.
//

import Foundation
import SwiftData

nonisolated enum AvisoBancoContexto {

    struct Lista: Equatable, Sendable {
        let gastos: [String]
        let ingresos: [String]
        let cuentas: [CuentaSolaAlLeerPeticion.Cuenta]

        /// El cuerpo de `POST /mail/context` (claves del gateway, `parseMailContext`).
        var cuerpo: [String: Any] {
            [
                "expenseSubcategories": gastos,
                "incomeSubcategories": ingresos,
                "accounts": cuentas.map { ["name": $0.name, "kind": claseTexto($0.kind), "currency": $0.currencyCode] },
            ]
        }

        /// Huella para no volver a subir lo mismo. Ordenada: el orden de los fetch no es estable.
        var huella: String {
            let partes = gastos.sorted() + ["|"] + ingresos.sorted() + ["|"]
                + cuentas.map { "\($0.name)·\(claseTexto($0.kind))·\($0.currencyCode)" }.sorted()
            return partes.joined(separator: "\u{1F}")
        }
    }

    /// Lo que la lectura llama clase de cuenta (las mismas palabras que la petición de la foto).
    static func claseTexto(_ kind: PaymentMethodAccountLogic.AccountKind) -> String {
        switch kind {
        case .cash: return "cash"
        case .creditCard: return "credit card"
        case .bank: return "bank account"
        case .other: return "other"
        }
    }

    static let reenvioCadaSegundos: TimeInterval = 7 * 24 * 3600
    static let huellaKey = "avisoBanco.contextoHuella"
    static let fechaKey = "avisoBanco.contextoFecha"

    /// ¿Toca subir la lista? Si cambió, si nunca se subió o si pasaron 7 días (el gateway la guarda 90).
    static func tocaSubir(huella: String, ultimaHuella: String?, ultimaVez: Date?, ahora: Date) -> Bool {
        guard let ultimaHuella, let ultimaVez else { return true }
        return ultimaHuella != huella || ahora.timeIntervalSince(ultimaVez) >= reenvioCadaSegundos
    }
}

@MainActor
enum AvisoBancoContextoSubida {

    /// Lee la lista de este teléfono. Vacía si no se pudo leer (y entonces no se sube: una lista vacía borraría la buena).
    static func leer(context: ModelContext) -> AvisoBancoContexto.Lista {
        let nombres = DraftBuilder.fetchVisibleSubcategoryNames(context: context)
        let candidatas = DraftBuilder.cuentaSolaCandidates(in: DraftBuilder.fetchActiveAccounts(context: context))
        let cuentas = CuentaSolaAlLeerPeticion.cuentas(from: candidatas, envio: .nombres)
        return AvisoBancoContexto.Lista(gastos: nombres.expense, ingresos: nombres.income, cuentas: cuentas)
    }

    /// Sube la lista si toca. Nunca lanza: sin lista, la lectura sigue y simplemente no propone.
    static func subirSiToca(
        context: ModelContext, client: BankEmailClient, defaults: UserDefaults = .standard, ahora: Date = .now
    ) async {
        let lista = leer(context: context)
        guard !lista.gastos.isEmpty || !lista.cuentas.isEmpty else { return }
        let huella = lista.huella
        guard AvisoBancoContexto.tocaSubir(
            huella: huella,
            ultimaHuella: defaults.string(forKey: AvisoBancoContexto.huellaKey),
            ultimaVez: defaults.object(forKey: AvisoBancoContexto.fechaKey) as? Date,
            ahora: ahora) else { return }
        do {
            try await client.uploadContext(lista.cuerpo)
            defaults.set(huella, forKey: AvisoBancoContexto.huellaKey)
            defaults.set(ahora, forKey: AvisoBancoContexto.fechaKey)
        } catch {
            #if DEBUG
            print("AvisoBancoContextoSubida: Error: \(error)")
            #endif
        }
    }
}
