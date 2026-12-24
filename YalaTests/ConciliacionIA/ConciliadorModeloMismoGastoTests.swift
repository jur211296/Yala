//
//  ConciliadorModeloMismoGastoTests.swift
//  YalaTests
//
//  «¿Son el mismo gasto?» de punta a punta en el modelo (YAL-712): leer, preguntar, contestar y guardar en SwiftData, con la
//  lectura y la IA de mentira. Datos inventados.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite(.serialized)
struct ConciliadorModeloMismoGastoTests {

    typealias T = ConciliacionIAMotorTests

    private static func fila(_ comercio: String, _ monto: Double, _ dia: Int) -> VisionTransaction {
        VisionTransaction(amount: monto, date: String(format: "2026-11-%02d", dia), merchant: comercio, note: nil,
                          currency: "PEN", merchantKind: nil)
    }

    /// Una cuenta con el restaurante y el corte de pelo; el banco los trae con otro nombre, más un kiosko que falta.
    private struct Escena {
        let modelo: ConciliadorModelo
        let cena: TransactionItem
        let corte: TransactionItem
        let context: ModelContext
    }

    private func escena(permiso: ConciliadorIAServicio.Permiso = .no, otroCorte: Bool = false) async throws -> Escena {
        let context = try makeTestContext()
        let cuenta = Account(name: "PRUEBA", currencyCode: "PEN", colorHex: "#5457E8", iconName: "banknote",
                             type: AccountType.checking.rawValue)
        context.insert(cuenta)
        let categoria = Category(name: "Comida", colorHex: "#5457E8", isIncome: false)
        context.insert(categoria)
        let sub = Subcategory(name: "Restaurantes", category: categoria)
        context.insert(sub)
        func registro(_ nota: String, _ monto: Double, _ dia: Int) -> TransactionItem {
            let tx = TransactionItem(date: T.dia(dia), amount: monto, currencyCode: "PEN", note: nota, account: cuenta,
                                     amountInPreferredCurrency: monto)
            context.insert(tx)
            tx.subcategory = sub
            return tx
        }
        let cena = registro("Trattoria Luna", -48.5, 10), corte = registro("Corte de pelo", -60, 20)
        if otroCorte { _ = registro("Tinte", -60, 19) }
        try context.save()
        ConciliadorIAServicio.permisoActual = { permiso }
        let modelo = ConciliadorModelo(
            cuenta: cuenta, mes: ConciliadorLogica.mes(de: T.dia(1), calendar: T.calendario), acceso: .libre,
            lectura: { _, numero in
                VisionResponse(imageType: "list",
                               transactions: numero == 1 ? [Self.fila("RAPPI*1187", -52, 11), Self.fila("IZIPAY*X21", -60, 23),
                                                            Self.fila("KIOSKO SOL", -7, 27)] : [],
                               confidence: VisionConfidence(overall: 0.9, imageType: 0.9))
            }, calendar: T.calendario)
        _ = modelo.abrirImagenes(ConciliadorSemillaUITest.fotos())
        await modelo.leer(context: context)
        return Escena(modelo: modelo, cena: cena, corte: corte, context: context)
    }

    private func conServicioIntacto(_ cuerpo: () async throws -> Void) async throws {
        let antes = (ConciliadorIAServicio.permisoActual, ConciliadorIAServicio.transporte, ConciliadorIAServicio.almacen)
        defer {
            (ConciliadorIAServicio.permisoActual, ConciliadorIAServicio.transporte, ConciliadorIAServicio.almacen) = antes
            DraftService.shared.setContext(nil)
        }
        ConciliadorIAServicio.almacen = makeIsolatedDefaults()
        ConciliadorIAServicio.transporte = { _ in throw ConciliadorIAServicio.Fallo.sinRespuesta }
        try await cuerpo()
    }

    private func registros(_ context: ModelContext) throws -> [TransactionItem] {
        try context.fetch(FetchDescriptor<TransactionItem>())
    }

    /// Los dos se preguntan, el kiosko falta y nada más sale marcado.
    @Test func preguntaAntesDeProponerComoNuevos() async throws {
        try await conServicioIntacto {
            let e = try await escena()
            #expect(e.modelo.fase == .resultado)
            #expect(e.modelo.resultado?.posibles.map(\.yala.nombre) == ["Trattoria Luna", "Corte de pelo"])
            #expect(e.modelo.resultado?.faltan.count == 1)
            #expect(e.modelo.marcadas.count == 1)
            #expect(e.modelo.preguntas(en: e.modelo.resultados.first?.linea.id) == .init(total: 2, contestadas: 0, iguales: 0, aparte: 0))
        }
    }

    /// «Sí»: no crea nada, toma el monto del banco y aprende su nombre.
    /// Mutantes: no recorrer `tomaMontoDelBanco` → sigue 48,50; no pasar el par a `coinciden` → no aprende.
    @Test func siEsElMismoEnlazaYAprende() async throws {
        try await conServicioIntacto {
            let e = try await escena()
            for par in e.modelo.resultado?.posibles ?? [] { e.modelo.responder(par.id, .esElMismo) }
            #expect(e.modelo.hayIgualesPorGuardar)
            e.modelo.marcadas = []
            e.modelo.confirmar(.registrar, context: e.context, currencyConverter: CurrencyConverter())
            #expect(try registros(e.context).count == 2)
            #expect(e.cena.amount == -52)
            #expect(e.corte.amount == -60)
            #expect(e.modelo.resumen?.montosCambiados == 1)
            let memorias = try e.context.fetch(FetchDescriptor<MerchantMemory>())
            #expect(Set(memorias.flatMap(\.aliases)) == ["RAPPI*1187", "IZIPAY*X21"])
            #expect(memorias.allSatisfy { $0.subcategory?.name == "Restaurantes" })
            // Al volver a conciliar, el corte de pelo ya no se pregunta: el 20 es viernes y el 23, lunes.
            e.modelo.volverAEmpezar()
            _ = e.modelo.abrirImagenes(ConciliadorSemillaUITest.fotos())
            await e.modelo.leer(context: e.context)
            #expect(e.modelo.resultado?.coinciden.map(\.yala.nombre) == ["Trattoria Luna", "Corte de pelo"])
            #expect(e.modelo.resultado?.posibles.isEmpty == true)
        }
    }

    /// «No»: queda marcado como nuevo, en la cuenta, y el registro de Yala no cambia.
    @Test func aparteQuedaComoNuevo() async throws {
        try await conServicioIntacto {
            let e = try await escena()
            let par = try #require(e.modelo.resultado?.posibles.first)
            e.modelo.responder(par.id, .aparte)
            #expect(e.modelo.marcadas.contains(par.banco.id))
            #expect(e.modelo.resultado?.soloEnYala.map(\.nombre) == ["Trattoria Luna"])
            e.modelo.confirmar(.bandeja, context: e.context, currencyConverter: CurrencyConverter())
            let borradores = try e.context.fetch(FetchDescriptor<InboxDraft>())
            #expect(borradores.compactMap(\.amount).sorted() == [-52, -7])
            #expect(borradores.allSatisfy { $0.account != nil })
            #expect(e.cena.amount == -48.5)
        }
    }

    /// «No» al primero y «Sí» al segundo del mismo monto: ningún registro nuevo.
    /// Mutante: `respuestas[…] == nil` en vez de `!= .aparte` → el cobro vuelve a «falta», marcado, y se duplica.
    @Test func unNoYLuegoUnSiNoCreaNada() async throws {
        try await conServicioIntacto {
            let e = try await escena(otroCorte: true)
            let linea = e.modelo.resultados.first?.linea.id
            let primero = try #require(e.modelo.resultado?.posibles.last)
            e.modelo.responder(primero.pregunta, .aparte)
            let segundo = try #require(e.modelo.resultado?.posibles.last)
            #expect(segundo.banco.id == primero.banco.id && segundo.yala.id != primero.yala.id)
            #expect(!e.modelo.marcadas.contains(primero.banco.id))
            e.modelo.responder(segundo.pregunta, .esElMismo)
            #expect(!e.modelo.marcadas.contains(primero.banco.id))
            #expect(e.modelo.preguntas(en: linea) == .init(total: 3, contestadas: 2, iguales: 1, aparte: 0))
            e.modelo.confirmar(.bandeja, context: e.context, currencyConverter: CurrencyConverter())
            #expect(try e.context.fetch(FetchDescriptor<InboxDraft>()).compactMap(\.amount) == [-7])
        }
    }

    /// Sin contestar no se guarda ni se pierde nada. Mutante: marcar los pendientes → 3 borradores.
    @Test func sinContestarNoSeGuarda() async throws {
        try await conServicioIntacto {
            let e = try await escena()
            e.modelo.confirmar(.bandeja, context: e.context, currencyConverter: CurrencyConverter())
            #expect(try e.context.fetch(FetchDescriptor<InboxDraft>()).count == 1)
            #expect(e.cena.amount == -48.5)
        }
    }

    @Test func deshacerVuelveAPreguntarPorLaUltima() async throws {
        try await conServicioIntacto {
            let e = try await escena()
            let ids = e.modelo.resultado?.posibles.map(\.id) ?? []
            let linea = e.modelo.resultados.first?.linea.id
            let antes = e.modelo.resultados
            e.modelo.responder(ids[0], .esElMismo)
            e.modelo.responder(ids[1], .aparte)
            e.modelo.deshacerRespuesta(en: linea)
            #expect(e.modelo.resultado?.posibles.map(\.id) == [ids[1]])
            #expect(!e.modelo.marcadas.contains(ids[1].banco))
            e.modelo.deshacerRespuesta(en: linea)
            #expect(e.modelo.resultados == antes)
            e.modelo.deshacerRespuesta(en: linea)
            #expect(e.modelo.resultados == antes)
        }
    }

    // MARK: - El permiso en iCloud

    /// Se para en la espera hasta contestar, y con «Ahora no» sigue con lo que vio la app sin llamar a la IA.
    @Test func ahoraNoSigueSinIA() async throws {
        try await conServicioIntacto {
            var llamadas = 0
            ConciliadorIAServicio.transporte = { _ in llamadas += 1; return .init(pairs: []) }
            let e = try await escena(permiso: .falta)
            #expect(e.modelo.fase == .leyendo && e.modelo.pidePermisoIA)
            await e.modelo.contestarPermisoIA(false)
            #expect(e.modelo.fase == .resultado && !e.modelo.pidePermisoIA)
            #expect(e.modelo.resultado?.posibles.count == 2)
            #expect(llamadas == 0)
        }
    }

    /// Con la IA, su palabra manda: descarta el de Rappi y el monto idéntico se sigue preguntando.
    @Test func conLaIASoloQuedaLoQueConfirma() async throws {
        try await conServicioIntacto {
            var enviado = ""
            ConciliadorIAServicio.transporte = { enviado = $0.usuario; return .init(pairs: []) }
            let e = try await escena(permiso: .concedido)
            #expect(enviado.contains("RAPPI*1187") && enviado.contains("Restaurantes"))
            #expect(!enviado.contains("KIOSKO"))
            #expect(e.modelo.resultado?.posibles.map(\.yala.nombre) == ["Corte de pelo"])
            #expect(e.modelo.marcadas.count == 2)
        }
    }
}
