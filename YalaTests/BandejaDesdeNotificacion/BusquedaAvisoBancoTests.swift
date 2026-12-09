//
//  BusquedaAvisoBancoTests.swift
//  YalaTests
//
//  Tocar la notificación de un movimiento del banco con el borrador todavía sin llegar (ticket
//  `2026-12-06-bandeja-no-se-actualiza-desde-notificacion`): la app lo busca unos segundos —cola y nube— hasta que llega,
//  lo reconoce aunque lo haya creado otro teléfono de la cuenta, y en frío espera a que el arranque esté listo.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

private let mailDraftID = "eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee"

// MARK: - Lo puro

@Suite("Bandeja desde la notificación · lógica")
struct BusquedaAvisoBancoLogicaTests {

    @Test func lasEsperas_sumanLosInstantes_yLaVentanaEsCorta() {
        let esperas = BusquedaAvisoBancoLogica.esperas()
        #expect(esperas.first == 0, "La primera mirada es en el acto.")
        #expect(esperas.reduce(0, +) == BusquedaAvisoBancoLogica.instantes.last)
        #expect(esperas.allSatisfy { $0 >= 0 })
        let total = BusquedaAvisoBancoLogica.instantes.last ?? 0
        #expect(total >= 20 && total <= 45, "Unos segundos, no minutos: «buscando» tiene que ser corto.")
        // Crecientes: a menudo al principio, más espaciado después.
        #expect(zip(esperas.dropFirst(), esperas.dropFirst(2)).allSatisfy { $0 <= $1 })
    }
}

// MARK: - La lectura del store

@MainActor
@Suite("Bandeja desde la notificación · el borrador en el store", .serialized)
struct BorradorDeAvisoBancoTests {

    private func borrador(_ context: ModelContext, syncID: UUID? = nil, status: DraftStatus = .pending) throws -> InboxDraft {
        let draft = InboxDraft(note: "TAMBO", amount: -25.9, date: .now, account: nil, subcategory: nil,
                               sourceType: .emailAlert, needsUserInput: [])
        draft.syncID = syncID
        draft.statusRaw = status.rawValue
        context.insert(draft)
        try context.save()
        return draft
    }

    @Test func elEstado_porIdentidad_mandaSobreElLocalizador() throws {
        let context = try makeTestContext()
        let a = InboxDraft(note: "a", amount: -1, date: .now, account: nil, subcategory: nil, needsUserInput: [])
        context.insert(a)
        try context.save()
        let id = a.persistentModelID
        // Por identidad (lo creó otro teléfono): pendiente o resuelto según su estado.
        #expect(BusquedaAvisoBancoLogica.estado(porIdentidad: (id, true), localizadorApuntado: false,
                                                pendientePorLocalizador: nil) == .pendiente(id))
        #expect(BusquedaAvisoBancoLogica.estado(porIdentidad: (id, false), localizadorApuntado: true,
                                                pendientePorLocalizador: id) == .resuelto)
        // Por el localizador (lo creó este teléfono, sin identidad).
        #expect(BusquedaAvisoBancoLogica.estado(porIdentidad: nil, localizadorApuntado: true,
                                                pendientePorLocalizador: id) == .pendiente(id))
        // Creado aquí y ya no está (se unió a otro): resuelto, no «sigue sin llegar».
        #expect(BusquedaAvisoBancoLogica.estado(porIdentidad: nil, localizadorApuntado: true,
                                                pendientePorLocalizador: nil) == .resuelto)
        #expect(BusquedaAvisoBancoLogica.estado(porIdentidad: nil, localizadorApuntado: false,
                                                pendientePorLocalizador: nil) == .noLlego)
    }

    @Test func sinNada_noLlego() throws {
        let context = try makeTestContext()
        let defaults = makeIsolatedDefaults()
        _ = try borrador(context) // otro borrador cualquiera, sin la identidad del aviso
        #expect(BorradorDeAvisoBanco.estado(mailDraftID: mailDraftID, in: context, defaults: defaults) == .noLlego)
    }

    /// El caso que la Bandeja no veía: lo creó OTRO teléfono de la cuenta y bajó por la nube, así que aquí el localizador no
    /// lo apuntó. Llega con la identidad del correo.
    @Test func creadoEnOtroTelefono_seReconocePorSuIdentidad() throws {
        let context = try makeTestContext()
        let defaults = makeIsolatedDefaults()
        let identidad = try #require(CorreoCompartido.identidad(mailDraftID: mailDraftID))
        let draft = try borrador(context, syncID: identidad)
        #expect(AvisoBancoPush.Localizador.createdAt(mailDraftID: mailDraftID, defaults: defaults) == nil)
        #expect(BorradorDeAvisoBanco.estado(mailDraftID: mailDraftID, in: context, defaults: defaults)
                == .pendiente(draft.persistentModelID))
    }

    @Test func creadoEnOtroTelefono_yYaResuelto_esResuelto() throws {
        let context = try makeTestContext()
        let defaults = makeIsolatedDefaults()
        let identidad = try #require(CorreoCompartido.identidad(mailDraftID: mailDraftID))
        _ = try borrador(context, syncID: identidad, status: .approved)
        #expect(BorradorDeAvisoBanco.estado(mailDraftID: mailDraftID, in: context, defaults: defaults) == .resuelto)
    }

    @Test func creadoAqui_sinIdentidad_seReconocePorElLocalizador() throws {
        let context = try makeTestContext()
        let defaults = makeIsolatedDefaults()
        let draft = try borrador(context)
        AvisoBancoPush.Localizador.apuntar(mailDraftID: mailDraftID, createdAt: draft.createdAt, defaults: defaults)
        #expect(BorradorDeAvisoBanco.estado(mailDraftID: mailDraftID, in: context, defaults: defaults)
                == .pendiente(draft.persistentModelID))
    }
}

// MARK: - La búsqueda

/// Un motor falso: las esperas no esperan (se apuntan), y el borrador «llega» en la pregunta que diga el test.
@MainActor
private final class MotorFalso {
    var listoTrasPasos = 0
    var llegaEnPregunta: Int?
    var preguntas = 0
    var encontrados = 0
    var esperas: [Double] = []
    var pasosListo = 0
    var estadoAlLlegar: EstadoBorradorAviso = .resuelto

    var motor: BusquedaAvisoBanco.Motor {
        BusquedaAvisoBanco.Motor(
            listo: { [unowned self] in self.pasosListo >= self.listoTrasPasos },
            estado: { [unowned self] _ in
                guard let n = self.llegaEnPregunta, self.preguntas >= n else { return .noLlego }
                return self.estadoAlLlegar
            },
            pedirLoNuevo: { [unowned self] in self.preguntas += 1 },
            alEncontrar: { [unowned self] in self.encontrados += 1 },
            dormir: { [unowned self] segundos in
                self.esperas.append(segundos)
                if segundos == BusquedaAvisoBancoLogica.pasoHastaListo { self.pasosListo += 1 }
            }
        )
    }
}

@MainActor
@Suite("Bandeja desde la notificación · la búsqueda", .serialized)
struct BusquedaAvisoBancoBusquedaTests {

    @Test func llegaALosPocosSegundos_seAbreYDejaDeBuscar() async {
        let falso = MotorFalso()
        falso.llegaEnPregunta = 3
        let busqueda = BusquedaAvisoBanco()
        busqueda.empezar(mailDraftID: mailDraftID, motor: falso.motor)
        #expect(busqueda.buscando == mailDraftID, "Mientras busca, la Bandeja dice «Buscando…».")
        await busqueda.esperarFin()
        #expect(falso.preguntas == 3, "Sigue preguntando hasta que llega, y no pregunta más.")
        #expect(falso.encontrados == 1)
        #expect(busqueda.buscando == nil)
    }

    @Test func siYaEstaba_noPreguntaNada() async {
        let falso = MotorFalso()
        falso.llegaEnPregunta = 0
        let busqueda = BusquedaAvisoBanco()
        busqueda.empezar(mailDraftID: mailDraftID, motor: falso.motor)
        await busqueda.esperarFin()
        #expect(falso.preguntas == 0)
        #expect(falso.encontrados == 1)
    }

    @Test func siNuncaLlega_seRindeAlFinalDeLaVentana_sinAbrirNada() async {
        let falso = MotorFalso()
        let busqueda = BusquedaAvisoBanco()
        busqueda.empezar(mailDraftID: mailDraftID, motor: falso.motor)
        await busqueda.esperarFin()
        #expect(falso.preguntas == BusquedaAvisoBancoLogica.instantes.count, "Una pregunta por mirada.")
        #expect(falso.encontrados == 0)
        #expect(busqueda.buscando == nil, "Al rendirse, «Buscando…» se quita.")
        #expect(falso.esperas.reduce(0, +) == BusquedaAvisoBancoLogica.instantes.last)
    }

    @Test func llegarYaResuelto_tambienCierraLaBusqueda() async {
        let falso = MotorFalso()
        falso.llegaEnPregunta = 1
        falso.estadoAlLlegar = .resuelto
        let busqueda = BusquedaAvisoBanco()
        busqueda.empezar(mailDraftID: mailDraftID, motor: falso.motor)
        await busqueda.esperarFin()
        #expect(falso.preguntas == 1)
        #expect(falso.encontrados == 1)
    }

    /// Arranque en frío: el toque llega antes de que el arranque monte el contexto. La búsqueda espera a que esté listo
    /// y entonces empieza a contar la ventana.
    @Test func enFrio_esperaAQueElArranqueEsteListo_yLuegoBusca() async {
        let falso = MotorFalso()
        falso.listoTrasPasos = 6
        falso.llegaEnPregunta = 2
        let busqueda = BusquedaAvisoBanco()
        busqueda.empezar(mailDraftID: mailDraftID, motor: falso.motor)
        await busqueda.esperarFin()
        #expect(falso.pasosListo == 6, "No pregunta antes de estar lista.")
        #expect(falso.preguntas == 2)
        #expect(falso.encontrados == 1)
    }

    @Test func enFrio_siElArranqueNoTermina_seRindeSinPreguntar() async {
        let falso = MotorFalso()
        falso.listoTrasPasos = .max
        let busqueda = BusquedaAvisoBanco()
        busqueda.empezar(mailDraftID: mailDraftID, motor: falso.motor)
        await busqueda.esperarFin()
        #expect(falso.preguntas == 0)
        #expect(busqueda.buscando == nil)
        let tope = Int(BusquedaAvisoBancoLogica.esperaMaximaHastaListo / BusquedaAvisoBancoLogica.pasoHastaListo)
        #expect(falso.pasosListo == tope)
    }

    @Test func unToqueNuevo_reemplazaLaBusquedaAnterior() async {
        let primero = MotorFalso()
        primero.listoTrasPasos = .max
        let segundo = MotorFalso()
        segundo.llegaEnPregunta = 1
        let busqueda = BusquedaAvisoBanco()
        busqueda.empezar(mailDraftID: mailDraftID, motor: primero.motor)
        let otro = "ffffffff-ffff-4fff-8fff-ffffffffffff"
        busqueda.empezar(mailDraftID: otro, motor: segundo.motor)
        #expect(busqueda.buscando == otro)
        await busqueda.esperarFin()
        #expect(segundo.encontrados == 1)
        #expect(primero.encontrados == 0)
        #expect(busqueda.buscando == nil)
    }
}

// MARK: - La espera acotada

@MainActor
@Suite("Bandeja desde la notificación · espera acotada", .serialized)
struct EsperaAcotadaTests {

    @MainActor private final class Caja {
        var termino = false
        var cancelado = false
    }

    @Test func vuelveAlTope_sinCancelarElTrabajo() async throws {
        let caja = Caja()
        let inicio = ContinuousClock.now
        await EsperaAcotada.comoMucho(segundos: 0.05) {
            do {
                try await Task.sleep(for: .milliseconds(300))
            } catch {
                caja.cancelado = true
            }
            caja.termino = true
        }
        #expect(ContinuousClock.now - inicio < .milliseconds(250), "Volvió al tope, no al final del trabajo.")
        #expect(!caja.termino)
        // El trabajo sigue y termina por su cuenta.
        try await Task.sleep(for: .milliseconds(400))
        #expect(caja.termino)
        #expect(!caja.cancelado, "Un ciclo de la nube no se corta a medias.")
    }

    @Test func siElTrabajoAcabaAntes_vuelveEnseguida() async {
        let inicio = ContinuousClock.now
        await EsperaAcotada.comoMucho(segundos: 5) {}
        #expect(ContinuousClock.now - inicio < .seconds(1))
    }
}

// MARK: - Cableado

@Suite("Bandeja desde la notificación · cableado")
struct BusquedaAvisoBancoCableadoTests {

    private func fuente(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    @Test func elToqueDelAvisoDelBanco_empiezaLaBusqueda() throws {
        let s = try fuente("Yala/Services/NotificationService.swift")
        let i = try #require(s.range(of: "AvisoBancoApertura.shared.pedir(mailDraftID: mailDraftID)"))
        let tramo = s[i.upperBound...].prefix(600)
        #expect(tramo.contains("AppBootstrapper.shared.buscarAvisoDelBanco(mailDraftID: mailDraftID)"))
    }

    /// Reiniciar la cadencia cancela el ciclo en vuelo, y la búsqueda lo pide varias veces: el ciclo del aviso se encola.
    @Test func elCicloDelAviso_seEncola_noReiniciaLaCadencia_yMiraLaPuerta() throws {
        let s = try fuente("Yala/Services/CloudSync/CloudSyncRuntime.swift")
        let i = try #require(s.range(of: "func cicloDesdeAviso() async -> Bool {"))
        let cuerpo = String(s[i.upperBound...].prefix(400))
        let fin = try #require(cuerpo.range(of: "\n    }"))
        let solo = String(cuerpo[..<fin.lowerBound])
        #expect(solo.contains("Self.canRunDomain()"))
        #expect(solo.contains("state == .running"))
        #expect(solo.contains("performCycleCoalesced()"))
        #expect(!solo.contains("startCadenceLoop"))
    }

    @Test func elPushQueCreaElBorrador_loSubeALaNube() throws {
        let s = try fuente("Yala/App/AppBootstrapper.swift")
        let i = try #require(s.range(of: "func syncBankEmailFromPush(timeout: Duration) async -> Int {"))
        let cuerpo = s[i.upperBound...].prefix(1800)
        #expect(cuerpo.contains("runtime.cicloDesdeAviso()"))
        #expect(cuerpo.contains("EsperaAcotada.comoMucho"))
    }

    @Test func laBandeja_abrePorLaLecturaComun() throws {
        let s = try fuente("Yala/App/Views/Inbox/InboxView.swift")
        let i = try #require(s.range(of: "private func openRequestedBankEmailDraft() {"))
        let cuerpo = s[i.upperBound...].prefix(900)
        #expect(cuerpo.contains("BorradorDeAvisoBanco.estado(mailDraftID: mailDraftID, in: modelContext)"))
        #expect(!cuerpo.contains("Localizador.createdAt"), "Solo por el localizador no se ve lo de otro teléfono.")
    }
}
