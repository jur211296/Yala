//
//  BandejaSugeridoIAPendienteTests.swift
//  YalaTests
//
//  «Sugerido por Yala IA» guardado en el propio pendiente (YAL-937): qué se copia del teléfono al pendiente y qué enseña la
//  fila. Lo que viaja por la nube, en `BandejaSugeridoIASyncTests`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Bandeja · «Sugerido por Yala IA» en el pendiente", .serialized)
@MainActor
struct BandejaSugeridoIAPendienteTests {

    private struct Mundo {
        let context: ModelContext
        let cuenta: Account
        let otra: Account
    }

    private func mundo() throws -> Mundo {
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let cuenta = Account(name: "BCP", currencyCode: "PEN", colorHex: "#0E9F8A", iconName: "building.columns", type: "Cuenta bancaria")
        let otra = Account(name: "Interbank", currencyCode: "PEN", colorHex: "#0E9F8A", iconName: "building.columns", type: "Cuenta bancaria")
        context.insert(cuenta)
        context.insert(otra)
        try context.save()
        return Mundo(context: context, cuenta: cuenta, otra: otra)
    }

    /// Un pendiente con la cuenta que propuso la IA, como lo deja el correo del banco.
    private func pendiente(_ m: Mundo, segundo: Int) -> InboxDraft {
        let draft = InboxDraft(note: "Tambo", amount: -10, sourceType: .emailAlert)
        draft.createdAt = Date(timeIntervalSince1970: 1_800_000_000 + Double(segundo))
        m.context.insert(draft)
        draft.account = m.cuenta
        return draft
    }

    @Test func laMarca_seGuardaYSeLeeIgual() {
        for marca in [AvisoBancoSugeridos.Marca(cuenta: "A", categoria: "B"), .init(cuenta: "A"), .init(categoria: "B")] {
            #expect(AvisoBancoSugeridos.Marca(guardada: marca.guardada) == marca)
        }
        for roto in [nil, "", ":", "A", "A:B:C"] as [String?] {
            #expect(AvisoBancoSugeridos.Marca(guardada: roto) == nil)
        }
    }

    /// El encargo: con más de 50 pendientes, el más antiguo conserva su marca aunque ya no quepa en la preferencia.
    @Test func conMasDe50_elMasAntiguoLaConserva() throws {
        let m = try mundo()
        let defaults = makeIsolatedDefaults(prefix: "sugeridoPendiente")
        let marca = AvisoBancoSugeridos.Marca(cuenta: m.cuenta.shortcutID.uuidString)
        let todos = (0..<60).map { pendiente(m, segundo: $0) }
        for draft in todos { AvisoBancoSugeridos.apuntar(marca, createdAt: draft.createdAt, defaults: defaults) }
        try m.context.save()

        #expect(AvisoBancoSugeridos.copiarAlPendiente(context: m.context, defaults: defaults) == 60)
        #expect(todos.allSatisfy { $0.aiSuggestionRaw == marca.guardada })
        // En otro teléfono, sin nada apuntado, el más antiguo la enseña por su propio campo.
        let vacio = makeIsolatedDefaults(prefix: "sugeridoOtroTelefono")
        #expect(AvisoBancoSugeridos.enseña(en: todos[0], defaults: vacio))
        #expect(!m.context.hasChanges, "la copia queda guardada")
        #expect(AvisoBancoSugeridos.copiarAlPendiente(context: m.context, defaults: defaults) == 0, "la segunda no hace nada")
    }

    /// Una marca de una versión anterior que solo llegó por la preferencia también sube.
    @Test func laDeLaPreferencia_tambienSube() throws {
        let m = try mundo()
        let defaults = makeIsolatedDefaults(prefix: "sugeridoPreferencia")
        let draft = pendiente(m, segundo: 0)
        try m.context.save()
        let cuenta = m.cuenta.shortcutID.uuidString
        defaults.set("\(AvisoBancoSugeridos.clave(createdAt: draft.createdAt)):\(cuenta):", forKey: AvisoBancoSugeridos.claveSincronizada)
        #expect(AvisoBancoSugeridos.enseña(en: draft, defaults: defaults), "antes de copiarla ya se ve, por el respaldo")
        #expect(AvisoBancoSugeridos.copiarAlPendiente(context: m.context, defaults: defaults) == 1)
        #expect(draft.aiSuggestionRaw == "\(cuenta):")
    }

    @Test func noCopia_loQueLaPersonaCambio_niLoYaRevisado_niPisaLaQueHay() throws {
        let m = try mundo()
        let defaults = makeIsolatedDefaults(prefix: "sugeridoNoCopia")
        let marca = AvisoBancoSugeridos.Marca(cuenta: m.cuenta.shortcutID.uuidString)
        let cambiado = pendiente(m, segundo: 0)
        cambiado.account = m.otra
        let revisado = pendiente(m, segundo: 1)
        revisado.status = .rejected
        let conOtra = pendiente(m, segundo: 2)
        conOtra.aiSuggestionRaw = "X:Y"
        for draft in [cambiado, revisado, conOtra] {
            AvisoBancoSugeridos.apuntar(marca, createdAt: draft.createdAt, defaults: defaults)
        }
        try m.context.save()
        #expect(AvisoBancoSugeridos.copiarAlPendiente(context: m.context, defaults: defaults) == 0)
        #expect(cambiado.aiSuggestionRaw == nil)
        #expect(revisado.aiSuggestionRaw == nil)
        #expect(conOtra.aiSuggestionRaw == "X:Y")
    }

    /// La IA propone la cuenta al llegar el correo y la categoría en la segunda lectura: vale la última.
    @Test func laSegundaPropuesta_reemplazaALaPrimera() throws {
        let m = try mundo()
        let defaults = makeIsolatedDefaults(prefix: "sugeridoSegunda")
        let grupo = Category(name: "Comida", colorHex: "#0E9F8A", isIncome: false)
        m.context.insert(grupo)
        let categoria = Subcategory(name: "Mercado", category: grupo)
        m.context.insert(categoria)
        let draft = pendiente(m, segundo: 0)
        AvisoBancoSugeridos.apuntar(.init(cuenta: m.cuenta.shortcutID.uuidString), createdAt: draft.createdAt, defaults: defaults)
        AvisoBancoSugeridos.copiarAlPendiente(context: m.context, recienApuntado: draft.createdAt, defaults: defaults)
        #expect(draft.aiSuggestionRaw == "\(m.cuenta.shortcutID.uuidString):")

        draft.subcategory = categoria
        AvisoBancoSugeridos.apuntar(.init(categoria: categoria.shortcutID.uuidString), createdAt: draft.createdAt, defaults: defaults)
        #expect(AvisoBancoSugeridos.copiarAlPendiente(context: m.context, recienApuntado: draft.createdAt, defaults: defaults) == 1)
        #expect(draft.aiSuggestionRaw == ":\(categoria.shortcutID.uuidString)")
        draft.account = m.otra
        #expect(AvisoBancoSugeridos.enseña(en: draft, defaults: defaults), "la categoría propuesta sigue puesta")
    }

    @Test func alCambiarLoPropuesto_laMarcaDesaparece() throws {
        let m = try mundo()
        let defaults = makeIsolatedDefaults(prefix: "sugeridoCambia")
        let draft = pendiente(m, segundo: 0)
        draft.aiSuggestionRaw = "\(m.cuenta.shortcutID.uuidString):"
        #expect(AvisoBancoSugeridos.enseña(en: draft, defaults: defaults))
        draft.account = m.otra
        #expect(!AvisoBancoSugeridos.enseña(en: draft, defaults: defaults))
        draft.account = m.cuenta
        draft.status = .approved
        #expect(!AvisoBancoSugeridos.enseña(en: draft, defaults: defaults), "un pendiente ya revisado no la enseña")
    }
}
