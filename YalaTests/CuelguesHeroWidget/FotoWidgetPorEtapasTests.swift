//
//  FotoWidgetPorEtapasTests.swift
//  YalaTests / CuelguesHeroWidget
//
//  Sentry YALA-IOS-M (2026-11-18): la foto de los widgets (`WidgetDataCache.buildSnapshot`) recorría el historial unas
//  quince veces de un tirón en el hilo principal —~3 s con 20.000 movimientos en el simulador— y la app dejaba de
//  responder. Ahora la foto diferida (la de `updateCache`) se hace por etapas y cede el hilo entre una y otra; las tareas
//  de fondo la siguen haciendo de una vez. El paso a segundo plano también va por etapas desde el lote 3 de eficiencia
//  (`YalaTests/EficienciaSegundoPlano/FotoWidgetsAlIrseTests`).
//
//  Se fija: (1) por etapas sale la misma foto que de una vez; (2) mientras se hace, el hilo principal atiende otras
//  tareas —de una vez, ninguna— y al acabar queda publicada; y (3) un guardado a mitad tira la foto a medias y pide
//  otra, que sí se publica.
//
//  Aislada de lo que dejan las suites anteriores (deuda de 2.3, 27-nov-2026). En `YalaTests` entero caía y sola pasaba,
//  por tres restos medidos: (a) otra suite deja ARMADO el borrado de cierre de sesión en `UserDefaults.standard` y
//  `updateCache` no arranca la foto (`measured.turns` → 1); (b) una foto pedida o a medias de otra suite sigue viva al
//  empezar; (c) un guardado o un aviso remoto tardío de otra suite cae durante la foto y la reinicia una vez más
//  (13 en vez de 12). Cada caso de los tres con `updateCache` pasa por `aislar()`, que desarma el borrado y lo restaura
//  al salir, y espera a que no quede foto en marcha; y el contador de reinicios se lee pegado al gesto que reinicia.
//
//  Sin relojes (pruebas inestables del CI de 2.3.1, 7-dic-2026). El arreglo de arriba no bastó: el CI siguió rescatando
//  el caso 2, que contaba vueltas de `Task.sleep(1 ms)` mientras se hacía la foto, y con el runner cargado cada una tarda
//  más y caben menos (`measured.turns >= 3` cayó el 1-dic). Ahora cada vuelta es un `Task.yield()`: solo vuelve cuando
//  el hilo principal quedó libre entre dos etapas, tarde lo que tarde, y con la foto hecha de una vez no hay ninguna.
//  Las esperas (arranque, foto ajena, publicación) son condiciones con tope de reloj, no un número de vueltas.
//
//  Y la cuenta sigue tras un reinicio (cuarentena vencida, 18-dic-2026). El CI la rescató una vez más el 12-dic con el
//  arreglo de arriba ya dentro: «vueltas → 1», y la foto se publicó 1,5 s después con 33 tramos. Un guardado o aviso
//  remoto tardío de otra suite (el resto (c)) reinició la foto: la que iba a medias sale, `debugIsStagedBuildRunning`
//  queda en `false` mientras la nueva espera su `rebuildDelay`, y la cuenta paraba ahí. Ahora cuenta mientras la foto
//  siga PEDIDA (`hasPendingUpdate`, que no se apaga en el reinicio) y suma solo las vueltas con una foto en marcha; el
//  caso 2 bis lo fija reiniciándola a propósito.
//

import CoreData
import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("YALA-IOS-M · la foto de los widgets se hace por etapas", .serialized)
@MainActor
struct FotoWidgetPorEtapasTests {

    private func encoded(_ snapshot: WidgetDataSnapshot) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(snapshot)
    }

    /// Espera a que la foto pedida empiece a hacerse por etapas (la petición espera `rebuildDelay` antes de empezar).
    private func waitUntilStagedBuildStarts() async throws {
        _ = await EsperaConTope.hasta { WidgetDataCache.debugIsStagedBuildRunning }
    }

    /// Cuántas veces el hilo principal atendió OTRA tarea mientras la foto seguía a medias. No mide tiempo: cada vuelta es
    /// un `Task.yield()`, que se pone a la cola del hilo principal y solo vuelve cuando quedó libre, y eso solo pasa entre
    /// dos etapas. Una foto hecha de una vez no deja ninguna.
    ///
    /// Cuenta hasta que la foto pedida se publica, no hasta que la de ahora sale: un reinicio a mitad deja la foto sin
    /// hacerse mientras la siguiente espera su `rebuildDelay`, y esas esperas no suman (se duerme, no se cede).
    private func vueltasDelHiloMientrasSeHace(tope: Duration = .seconds(60)) async -> Int {
        let reloj = ContinuousClock()
        let limite = reloj.now + tope
        var vueltas = 0
        while WidgetDataCache.hasPendingUpdate && reloj.now < limite {
            if WidgetDataCache.debugIsStagedBuildRunning {
                await Task.yield()
                vueltas += 1
            } else {
                do { try await Task.sleep(for: .milliseconds(1)) } catch { break }
            }
        }
        return vueltas
    }

    /// Deja `WidgetDataCache` como si ninguna otra suite hubiera corrido: sin borrado armado, sin foto pedida y sin
    /// foto a medias. Devuelve lo que hay que restaurar al salir (el borrado armado es de quien lo armó).
    private func aislar() async throws -> () -> Void {
        let wipeWasArmed = StorageModePersistence.isSignOutWipeArmed()
        if wipeWasArmed { StorageModePersistence.clearSignOutWipeArm() }
        WidgetDataCache.cancelPendingUpdate()
        // Una foto cancelada sale en su siguiente pausa entre etapas.
        _ = await EsperaConTope.hasta { !WidgetDataCache.debugIsStagedBuildRunning }
        #expect(!WidgetDataCache.isWipeArmed)
        #expect(!WidgetDataCache.debugIsStagedBuildRunning, "quedó una foto de otra suite en marcha")
        return {
            WidgetDataCache.cancelPendingUpdate()
            if wipeWasArmed { StorageModePersistence.armSignOutWipe() }
        }
    }

    private func waitUntilPublished() async throws {
        _ = await EsperaConTope.hasta(tope: .seconds(60)) { !WidgetDataCache.hasPendingUpdate }
    }

    // MARK: - 1. La misma foto

    @Test func porEtapas_saleLaMismaFotoQueDeUnaVez() throws {
        let dir = CuelguesFixture.freshDir(); defer { discardTestStoreDirectory(dir) }
        let container = try CuelguesFixture.makeContainer(dir)
        let now = Date.now
        try CuelguesFixture.seed(container, count: 1_200, now: now)
        let context = ModelContext(container)

        let whole = WidgetDataCache.buildSnapshot(context: context, now: now)
        var stages: [@MainActor () -> Void] = []
        let finish = WidgetDataCache.buildSnapshot(context: context, now: now, stages: &stages)
        #expect(stages.count >= 10, "la foto tiene que repartirse en etapas (\(stages.count))")
        for stage in stages { stage() }
        let staged = finish()

        #expect(try encoded(staged.widget) == encoded(whole.widget))
        #expect(staged.siri == whole.siri)
        // El fixture no es una foto vacía: hay movimientos, saldo y totales del mes.
        #expect(!whole.widget.transactions.isEmpty)
        #expect(whole.widget.totalBalance != 0)
        #expect(whole.widget.periodSummaries.count == 8)
    }

    // MARK: - 2. Cede el hilo y publica

    @Test func laFotoPedida_cedeElHiloEntreEtapasYQuedaPublicada() async throws {
        let dir = CuelguesFixture.freshDir(); defer { discardTestStoreDirectory(dir) }
        let container = try CuelguesFixture.makeContainer(dir)
        try CuelguesFixture.seed(container, count: 3_000, now: .now, spacing: 1_800)
        let context = ModelContext(container)
        let restore = try await aislar()
        defer { restore() }

        WidgetDataCache.updateCache(context: context)
        try await waitUntilStagedBuildStarts()
        #expect(WidgetDataCache.debugIsStagedBuildRunning, "la foto pedida no se hizo por etapas")
        let vueltas = await vueltasDelHiloMientrasSeHace()
        // De una vez, la foto acaba en un solo bloque y aquí no se atiende nada (0 vueltas). Por etapas, cada pausa entre
        // dos etapas deja al menos una, y son ≥ 10 etapas: el umbral no depende de cuánto tarde cada una.
        #expect(vueltas >= 3, "el hilo principal solo atendió \(vueltas) tareas mientras se hacía la foto")
        try await waitUntilPublished()
        #expect(!WidgetDataCache.hasPendingUpdate)
        #expect(WidgetDataCache.debugLastStagedBuildStages >= 10)
    }

    // MARK: - 2 bis. La cuenta sobrevive a un reinicio

    /// El rescate del 12-dic: un aviso remoto tardío de otra suite reinició la foto y la cuenta se quedó en 1. Aquí el
    /// reinicio se provoca a propósito y se empieza a contar cuando ya pasó, que es cuando la cuenta vieja daba 0: la foto
    /// que cuenta es la segunda.
    @Test func laCuentaDeVueltas_sobreviveAUnReinicioAMitad() async throws {
        let dir = CuelguesFixture.freshDir(); defer { discardTestStoreDirectory(dir) }
        let container = try CuelguesFixture.makeContainer(dir)
        try CuelguesFixture.seed(container, count: 3_000, now: .now, spacing: 1_800)
        let context = ModelContext(container)
        let restore = try await aislar()
        defer { restore() }

        WidgetDataCache.updateCache(context: context)
        try await waitUntilStagedBuildStarts()
        #expect(WidgetDataCache.debugIsStagedBuildRunning, "la foto pedida no se hizo por etapas")
        let restarted = WidgetDataCache.debugStagedBuildsRestarted
        NotificationCenter.default.post(name: .NSPersistentStoreRemoteChange, object: nil)
        _ = await EsperaConTope.hasta { WidgetDataCache.debugStagedBuildsRestarted > restarted }
        #expect(WidgetDataCache.debugStagedBuildsRestarted >= restarted + 1, "el aviso remoto no reinició la foto")
        let vueltas = await vueltasDelHiloMientrasSeHace()

        #expect(vueltas >= 3, "tras el reinicio, el hilo principal solo atendió \(vueltas) tareas mientras se hacía la foto")
        try await waitUntilPublished()
        #expect(!WidgetDataCache.hasPendingUpdate)
    }

    // MARK: - 3. Un guardado a mitad

    @Test func unGuardadoAMitad_tiraLaFotoYPideOtra() async throws {
        let dir = CuelguesFixture.freshDir(); defer { discardTestStoreDirectory(dir) }
        let container = try CuelguesFixture.makeContainer(dir)
        try CuelguesFixture.seed(container, count: 3_000, now: .now, spacing: 1_800)
        let context = ModelContext(container)
        let restore = try await aislar()
        defer { restore() }

        WidgetDataCache.updateCache(context: context)
        try await waitUntilStagedBuildStarts()
        #expect(WidgetDataCache.debugIsStagedBuildRunning)
        // Otra pantalla guarda (borra) mientras la foto va a medias. El contador se lee pegado al guardado: un aviso
        // tardío de otra suite puede sumar otro reinicio, y eso no es lo que se mide aquí.
        let newest = try #require(try CuelguesFixture.allTransactions(context).first)
        let restarted = WidgetDataCache.debugStagedBuildsRestarted
        context.delete(newest)
        try context.save()

        try await waitUntilPublished()
        #expect(WidgetDataCache.debugStagedBuildsRestarted >= restarted + 1, "el guardado a mitad no reinició la foto")
        #expect(!WidgetDataCache.hasPendingUpdate, "la foto que se pidió de nuevo tiene que acabar publicada")
    }

    /// Lo que funde el espejo de iCloud no pasa por `ModelContext.didSave`: la foto lo ve por el aviso de cambio remoto.
    @Test func unCambioDelEspejoAMitad_tiraLaFotoYPideOtra() async throws {
        let dir = CuelguesFixture.freshDir(); defer { discardTestStoreDirectory(dir) }
        let container = try CuelguesFixture.makeContainer(dir)
        try CuelguesFixture.seed(container, count: 3_000, now: .now, spacing: 1_800)
        let context = ModelContext(container)
        let restore = try await aislar()
        defer { restore() }

        WidgetDataCache.updateCache(context: context)
        try await waitUntilStagedBuildStarts()
        #expect(WidgetDataCache.debugIsStagedBuildRunning)
        let restarted = WidgetDataCache.debugStagedBuildsRestarted
        NotificationCenter.default.post(name: .NSPersistentStoreRemoteChange, object: nil)

        try await waitUntilPublished()
        #expect(WidgetDataCache.debugStagedBuildsRestarted >= restarted + 1, "el aviso remoto a mitad no reinició la foto")
        #expect(!WidgetDataCache.hasPendingUpdate)
    }
}
