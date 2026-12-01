//
//  CierreAlCambiarElAlmacenTests.swift
//  YalaTests
//
//  Sentry YALA-IOS-18 (build 2.3 (13), iPhone 14, 30-nov-2026): la app se cerraba en
//  `CashFlowOverrideLineMigration.migrateIfNeeded`, línea 88 (`context.fetch`), desde una tarea diferida del arranque. Los
//  rastros del evento: `account/delete`, arranque nuevo con el almacén cambiado y, 10 s después, el cierre. La tarea del
//  arranque viejo esperaba la sincronización con el contexto del almacén ya soltado, y al despertar leyó de él.
//
//  Lo que fija esta suite:
//  - la puerta (`BootStoreLiveness`) dice «montado» solo para el contexto principal del contenedor montado: con OTRO
//    contenedor montado (el cambio consumado) o con ninguno (la ventana del cambio), no;
//  - la puerta común de las tareas diferidas del arranque la consulta DESPUÉS de esperar, y todas las tareas pasan su
//    contexto: una tarea nueva que llame a la puerta sin contexto no compila, y una que la salte la caza el conteo.
//
//  El cierre en sí no se reproduce en el simulador: allí el almacén monta con espejo y el cambio en caliente se salta
//  (`PersonalContainerSwap.Outcome.skippedMountHasMirror`).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Cierre al abrir · las tareas del arranque no leen del almacén que se cambió en caliente", .serialized)
struct CierreAlCambiarElAlmacenTests {

    @Test("el contexto principal del contenedor montado está montado")
    func elContextoDelAlmacenMontado_estaMontado() throws {
        let context = try makeTestContext()
        #expect(BootStoreLiveness.isMounted(context, mountedContainer: context.container))
    }

    @Test("con otro contenedor montado (el cambio consumado), el contexto viejo ya no lo está")
    func trasElCambio_elContextoViejoNoEstaMontado() throws {
        let viejo = try makeTestContext()
        let nuevo = try makeTestContext(fileID: "ArregloCierreYPulidoBuild14/almacen-nuevo")
        #expect(!BootStoreLiveness.isMounted(viejo, mountedContainer: nuevo.container))
        // Control: el contexto del almacén nuevo sí lo está, así que la puerta no dice «no» a todo.
        #expect(BootStoreLiveness.isMounted(nuevo, mountedContainer: nuevo.container))
    }

    @Test("sin almacén montado (la ventana del cambio), ningún contexto lo está")
    func sinAlmacen_nadaEstaMontado() throws {
        let context = try makeTestContext()
        #expect(!BootStoreLiveness.isMounted(context, mountedContainer: nil))
    }

    @Test("el caso del crash: con el almacén cambiado, la migración del flujo de caja no corre sobre el viejo")
    func elCasoDelCrash_laMigracionNoCorre() throws {
        let viejo = try makeTestContext()
        let plan = CashFlowPlan(name: "2026")
        viejo.insert(plan)
        let line = CashFlowLine(name: "Sueldo")
        viejo.insert(line)
        line.plan = plan
        let legado = CashFlowOverride(monthKey: "2026-11", amount: 100)
        viejo.insert(legado)
        legado.line = line
        try viejo.save()

        let nuevo = try makeTestContext(fileID: "ArregloCierreYPulidoBuild14/almacen-nuevo")
        // Lo que hace la tarea 16.4.9 al despertar: la puerta primero; con el almacén cambiado, no toca el viejo.
        var corrio = false
        if BootStoreLiveness.isMounted(viejo, mountedContainer: nuevo.container) {
            CashFlowOverrideLineMigration.migrateIfNeeded(in: viejo, scope: .all)
            corrio = true
        }
        #expect(!corrio)
        #expect(legado.line != nil, "El ajuste viejo no se tocó: lo migra el arranque del almacén que quede montado.")
    }

    @Test("la puerta común mira el almacén DESPUÉS de esperar, y todas las tareas le pasan su contexto")
    func cableado_laPuertaComunMiraElAlmacen() throws {
        let fuente = try FuenteDelLote.codigo("Yala/App/AppBootstrapper.swift")
        let puerta = try FuenteDelLote.cuerpo(
            de: "private func awaitPersonalStoreReady(for context: ModelContext) async -> Bool {", en: fuente)
        let espera = try #require(puerta.range(of: "await awaitPersonalStoreQuiescence()"))
        let mira = try #require(puerta.range(of: "BootStoreLiveness.isMounted(context)"))
        #expect(espera.lowerBound < mira.lowerBound, "La comprobación va tras la espera: es ahí cuando pudo cambiar.")
        #expect(puerta.contains("return false"))

        let llamadas = fuente.components(separatedBy: "awaitPersonalStoreReady(").count - 1
        let conContexto = fuente.components(separatedBy: "awaitPersonalStoreReady(for: context)").count - 1
        // La definición cuenta como una «llamada» más (`awaitPersonalStoreReady(for context:`).
        #expect(llamadas == conContexto + 1, "Toda tarea pasa su contexto a la puerta.")
        #expect(conContexto >= 17)
        // Nadie salta la puerta llamando directamente a la espera: la definición y la llamada de la puerta, nada más.
        #expect(fuente.components(separatedBy: "awaitPersonalStoreQuiescence()").count - 1 == 2)
    }

    @Test("la puerta compara con el contenedor que monta la app")
    func cableado_comparaConElHost() throws {
        let fuente = try FuenteDelLote.codigo("Yala/App/AppBootstrapper.swift")
        let liveness = try FuenteDelLote.cuerpo(de: "enum BootStoreLiveness {", en: fuente)
        #expect(liveness.contains("PersonalContainerHost.shared.container"))
        #expect(liveness.contains("mountedContainer.mainContext === context"))
    }
}
