//
//  BandejaAbreDesdeAvisoTests.swift
//  YalaTests
//
//  Card YAL-364: tocar la notificación del banco o la del pago automático abre la Bandeja con ESA fila a la vista y
//  resaltada, no la hoja del registro suelto. Aquí, la lógica de qué fila es, cuándo caduca la petición y el cableado
//  de `InboxView` (el desplazamiento lo mide el XCUITest de `BandejaDesdeNotificacion`).
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("Bandeja desde el aviso · qué fila y hasta cuándo", .serialized)
@MainActor
struct BandejaAbreDesdeAvisoTests {

    private let ahora = Date(timeIntervalSince1970: 1_765_800_000)

    private func borradores(_ notas: [String]) throws -> (ModelContext, [InboxDraft]) {
        let context = try makeTestContext()
        let drafts = notas.map { InboxDraft(note: $0, amount: 10, date: ahora, sourceType: .emailAlert) }
        drafts.forEach(context.insert)
        try context.save()
        return (context, drafts)
    }

    @Test("La fila de un borrador suelto es la suya; la de uno emparejado, la tarjeta que lo lleva")
    func filaQueContiene() throws {
        let (_, d) = try borradores(["A", "B", "C"])
        let filas: [(id: String, borradores: [PersistentIdentifier])] = [
            ("suelto-A", [d[0].persistentModelID]),
            ("pareja-BC", [d[1].persistentModelID, d[2].persistentModelID]),
        ]
        #expect(BandejaFilaALaVistaLogica.filaQueContiene(d[0].persistentModelID, en: filas) == "suelto-A")
        #expect(BandejaFilaALaVistaLogica.filaQueContiene(d[2].persistentModelID, en: filas) == "pareja-BC")
        #expect(BandejaFilaALaVistaLogica.filaQueContiene(d[1].persistentModelID, en: Array(filas.prefix(1))) == nil)
    }

    @Test("La petición vale 10 s, ni uno más")
    func caducidad() {
        #expect(BandejaFilaALaVistaLogica.sigueVigente(pedidaEn: ahora, ahora: ahora.addingTimeInterval(10)))
        #expect(!BandejaFilaALaVistaLogica.sigueVigente(pedidaEn: ahora, ahora: ahora.addingTimeInterval(10.5)))
    }

    @Test("Resolver: espera a que la fila llegue, la resalta una vez y suelta la petición")
    func resolverEsperaYResalta() throws {
        let (_, d) = try borradores(["A", "B"])
        let modelo = BandejaFilaALaVista()
        modelo.pedir(d[1].persistentModelID, ahora: ahora)
        #expect(modelo.revision == 1)

        let sinElla = [InboxListItem.draft(d[0])].map { (id: $0.id, borradores: $0.borradoresQueEnsena) }
        #expect(modelo.resolver(en: sinElla, ahora: ahora.addingTimeInterval(2)) == nil)
        #expect(modelo.borradorPedido != nil, "Aún no llegó: la petición espera.")

        let conElla = [InboxListItem.draft(d[0]), .draft(d[1])].map { (id: $0.id, borradores: $0.borradoresQueEnsena) }
        let fila = modelo.resolver(en: conElla, ahora: ahora.addingTimeInterval(3))
        #expect(fila == InboxListItem.draft(d[1]).id)
        #expect(modelo.resaltada == fila)
        #expect(modelo.borradorPedido == nil)
        #expect(modelo.resolver(en: conElla, ahora: ahora.addingTimeInterval(4)) == nil, "Se resuelve una sola vez.")
    }

    @Test("Resolver: pasada la caducidad no resalta nada")
    func resolverCaducada() throws {
        let (_, d) = try borradores(["A"])
        let modelo = BandejaFilaALaVista()
        modelo.pedir(d[0].persistentModelID, ahora: ahora)
        let filas = [InboxListItem.draft(d[0])].map { (id: $0.id, borradores: $0.borradoresQueEnsena) }
        #expect(modelo.resolver(en: filas, ahora: ahora.addingTimeInterval(11)) == nil)
        #expect(modelo.resaltada == nil)
        #expect(modelo.borradorPedido == nil)
    }

    @Test("Pedir dos veces el mismo borrador vuelve a desplazar")
    func pedirOtraVez() throws {
        let (_, d) = try borradores(["A"])
        let modelo = BandejaFilaALaVista()
        modelo.pedir(d[0].persistentModelID, ahora: ahora)
        modelo.pedir(d[0].persistentModelID, ahora: ahora)
        #expect(modelo.revision == 2)
    }
}

@Suite("Bandeja desde el aviso · cableado de InboxView (source-scan)")
struct BandejaAbreDesdeAvisoCableadoTests {

    private func inboxView() throws -> String {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent("Yala/App/Views/Inbox/InboxView.swift"), encoding: .utf8)
    }

    /// El cuerpo de `private func <nombre>(` hasta su llave de cierre.
    private func cuerpo(_ nombre: String, en fuente: String) throws -> String {
        let inicio = try #require(fuente.range(of: "private func \(nombre)("))
        var profundidad = 0
        var empezado = false
        var fin = inicio.upperBound
        for i in fuente[inicio.upperBound...].indices {
            let c = fuente[i]
            if c == "{" { profundidad += 1; empezado = true }
            if c == "}" { profundidad -= 1 }
            if empezado && profundidad == 0 { fin = i; break }
        }
        return String(fuente[inicio.lowerBound...fin])
    }

    @Test("El aviso del banco pide la fila, no abre el registro, y sigue leyendo la búsqueda común")
    func avisoBanco() throws {
        let c = try cuerpo("openRequestedBankEmailDraft", en: inboxView())
        #expect(c.contains("filaALaVista.pedir(id)"))
        #expect(!c.contains("openDraftAfterDelay"))
        #expect(c.contains("BorradorDeAvisoBanco.estado(mailDraftID: mailDraftID, in: modelContext)"))
    }

    @Test("El aviso del pago automático pide la fila, no abre el registro")
    func avisoPagoAutomatico() throws {
        let c = try cuerpo("openRequestedAutoPaymentDraft", en: inboxView())
        #expect(c.contains("filaALaVista.pedir(draft.persistentModelID)"))
        #expect(!c.contains("openDraftAfterDelay"))
    }

    @Test("Tocar un aviso del chip Avisos sigue abriendo el borrador")
    func chipAvisos() throws {
        let c = try cuerpo("openAviso24", en: inboxView())
        #expect(c.contains("openDraftAfterDelay(draft)"))
        #expect(!c.contains("filaALaVista"))
    }

    @Test("La lista se desplaza y cada fila puede resaltarse")
    func lista() throws {
        let fuente = try inboxView()
        #expect(fuente.contains("@State private var filaALaVista = BandejaFilaALaVista()"))
        #expect(fuente.contains("ScrollViewReader { proxy in"))
        #expect(fuente.contains(".modifier(BandejaDesplazaALaFila(modelo: filaALaVista, items: listSections.flatMap(\\.items),"))
        #expect(fuente.contains(".modifier(BandejaFilaResaltada(activa: filaALaVista.resaltada == item.id,"))
    }
}
