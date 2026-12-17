//
//  XCUIApplication+CierrePrivado.swift
//  YalaUITests
//
//  Esperar el aviso final del cierre privado sin frenar al propio cierre (card YAL-488, continuación de YAL-53).
//
//  El simulador no tiene iCloud, así que el cierre espera 45 s al export antes de ofrecer «Quitar mis datos igualmente».
//  Esa espera corre en el hilo principal, el mismo que contesta cada consulta de XCTest, y el bucle de antes preguntaba
//  sin pausa (`exists` + `waitForExistence(timeout: 2)`). Medido el 2026-12-16 con la app frenada igual en los tres casos:
//  40 vueltas de la espera sin XCUITest, 26 con esta pausa y 15 con el bucle.
//
//  No era la causa del cierre «colgado»: esa era contar un historial largo (`PersonalExportPendingCounter.attributeLabel`).
//  `-uitest-reset` borra las filas del almacén de pruebas pero no su historial, que crece ~500 cambios por arranque.
//

import XCTest

extension XCUIApplication {
    /// Espera a que salga uno de `notices` tras confirmar «Cerrar sesión», aceptando por el camino la salida de iCloud.
    ///
    /// Deja a la app trabajar en silencio entre dos consultas: aquí la pausa es lo que se prueba, no un atajo. El texto de
    /// cada aviso solo se busca cuando hay un alert, así que mientras tanto cada vuelta cuesta una consulta y no cuatro.
    ///
    /// `timeout`: dos esperas del export (45 s cada una: la segunda corre pegada al arm) y un minuto de holgura.
    func waitForPrivateSignOutNotice(_ notices: XCUIElement..., timeout: TimeInterval = 2 * 45 + 60) -> Bool {
        // En la celda sin cuenta de Yala el botón habla de quitar los datos (decisión A de Jürgen, 2026-10-19).
        let leaveAnyway = alerts.buttons.matching(NSPredicate(
            format: "label IN %@", ["Cerrar sesión igualmente", "Quitar mis datos igualmente"])).firstMatch
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            Thread.sleep(forTimeInterval: 5)
            guard alerts.firstMatch.exists else { continue }
            if notices.contains(where: { $0.exists }) { return true }
            if leaveAnyway.exists { leaveAnyway.tap() }
        }
        return notices.contains { $0.exists }
    }
}
