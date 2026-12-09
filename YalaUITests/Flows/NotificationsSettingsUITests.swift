//
//  NotificationsSettingsUITests.swift
//  YalaUITests
//
//  Cobertura XCUITest del área `notifications-settings-crud` (escenarios 24.x):
//  navegación Perfil → Notificaciones y creación de un recordatorio personalizado.
//  El prompt de permiso del sistema se suprime en uitest (NotificationsSettingsView
//  `.task` con `guard !UITestHooks.isActive`), por lo que el CRUD de reglas es
//  determinista. El permiso real del SO y el envío de prueba quedan fuera (manual).
//  Convenciones: ver CLAUDE.md (sin sleeps, page-objects, scheme Yala Dev).
//

import XCTest

final class NotificationsSettingsUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Navegación Perfil → Notificaciones: la vista monta sin disparar el prompt
    /// de permiso del sistema (suprimido en uitest) y expone el botón de añadir.
    func test_opensNotificationsListFromProfile() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        app.openProfile()
        app.openSettingsSection("profile_notifications")

        XCTAssertTrue(
            app.buttons["notifications_add"].waitForExistence(timeout: 5),
            "No se montó NotificationsSettingsView tras tocar profile_notifications."
        )
    }

    /// CRUD — crear un recordatorio personalizado (nombre + texto) y verificar
    /// que aparece en la lista. Custom requiere nombre y texto (canSave).
    func test_createCustomNotificationAppearsInList() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        app.openProfile()
        app.openSettingsSection("profile_notifications")

        let addButton = app.buttons["notifications_add"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5), "No apareció notifications_add.")
        addButton.tap()

        // El editor de un recordatorio nuevo es de tipo .custom: nombre + texto.
        let nameField = app.textFields["notification_name_field"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5), "No apareció el editor (notification_name_field).")
        let notifName = "QA Recordatorio"
        nameField.tap()
        nameField.typeText(notifName)

        let textField = app.textFields["notification_text_field"]
        XCTAssertTrue(textField.waitForExistence(timeout: 5), "No apareció notification_text_field.")
        textField.tap()
        textField.typeText("Mensaje de prueba QA")

        let saveButton = app.buttons["toolbar_save_button"]
        XCTAssertTrue(saveButton.waitForExistence(timeout: 5), "No apareció toolbar_save_button.")
        saveButton.tap()

        // El recordatorio creado aparece como tarjeta (Toggle con el nombre como label).
        let created = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", notifName))
            .firstMatch
        // Desde 2.4 los recordatorios propios van al final, en «En la Bandeja, sin sonar», y la lista es perezosa.
        XCTAssertTrue(
            created.waitForExistence(timeout: 5) || bringIntoView(app, created),
            "El recordatorio creado no apareció en la lista."
        )
    }

    /// Ticket `notification-dedup-deletes-all-custom-reminders-but-one`: la pantalla deja crear varios recordatorios
    /// propios, y la limpieza de duplicados del arranque los borraba todos menos uno. Se crean tres, se relanza sobre el
    /// mismo store (sin reset ni seed) y se cuentan otra vez.
    func test_threeCustomReminders_surviveARelaunch() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        app.openSettingsSection("profile_notifications")

        let names = ["QA Uno", "QA Dos", "QA Tres"]
        for name in names {
            createCustomReminder(app, name: name)
        }
        for name in names {
            XCTAssertTrue(reminder(app, name).waitForExistence(timeout: 5) || bringIntoView(app, reminder(app, name)),
                          "La pantalla no dejó crear «\(name)».")
        }

        app.terminate()
        app.launchForUITest(reset: false, seed: nil)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente en el segundo arranque.")
        app.openProfile()
        app.openSettingsSection("profile_notifications")
        XCTAssertTrue(app.buttons["notifications_add"].waitForExistence(timeout: 5), "No se montó la pantalla de avisos.")

        XCTAssertTrue(reminder(app, names[0]).waitForExistence(timeout: 5)
                      || bringIntoView(app, reminder(app, names[0]))
                      || reminder(app, names[1]).exists || reminder(app, names[2]).exists,
                      "Control: tras relanzar no queda ningún recordatorio propio; el store no sobrevivió al relanzamiento.")
        let missing = names.filter { !(reminder(app, $0).exists || bringIntoView(app, reminder(app, $0))) }
        XCTAssertTrue(missing.isEmpty, "Al abrir la app se borraron recordatorios propios: \(missing)")
    }

    /// La lista de Notificaciones es perezosa: baja (y, si hace falta, sube) hasta que la fila existe.
    private func bringIntoView(_ app: XCUIApplication, _ element: XCUIElement) -> Bool {
        let list = app.collectionViews.firstMatch
        guard list.exists else { return element.exists }
        for _ in 0..<8 where !element.exists { list.swipeUp() }
        for _ in 0..<8 where !element.exists { list.swipeDown() }
        return element.exists
    }

    private func reminder(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
    }

    private func createCustomReminder(_ app: XCUIApplication, name: String) {
        let addButton = app.buttons["notifications_add"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5), "No apareció notifications_add.")
        addButton.tap()
        let nameField = app.textFields["notification_name_field"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5), "No apareció el editor (notification_name_field).")
        nameField.tap()
        nameField.typeText(name)
        let textField = app.textFields["notification_text_field"]
        XCTAssertTrue(textField.waitForExistence(timeout: 5), "No apareció notification_text_field.")
        textField.tap()
        textField.typeText("Texto de \(name)")
        let saveButton = app.buttons["toolbar_save_button"]
        XCTAssertTrue(saveButton.waitForExistence(timeout: 5), "No apareció toolbar_save_button.")
        saveButton.tap()
        XCTAssertTrue(nameField.waitForNonExistence(timeout: 5), "El editor no se cerró al guardar «\(name)».")
    }
}
