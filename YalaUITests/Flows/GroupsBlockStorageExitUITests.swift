//
//  GroupsBlockStorageExitUITests.swift
//  YalaUITests
//
//  Lote L24b · YAL-72 (`groups-block-has-no-route-to-storage-settings`): cuando Grupos bloquea una cuenta que ya tiene
//  Yala completo, la segunda salida lleva a «Dónde viven tus datos» con un toque. Mismo recorrido hasta el bloqueo que
//  `WelcomeAccountExistsUITests.test_groupsGate_privatePhone_completeAccount_isBlocked`.
//

import XCTest

final class GroupsBlockStorageExitUITests: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
    }

    private func launchToBlock(attest: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-groups.hadSessionEver", "YES", "-hasShownGroupsOnboarding", "YES",
                    "-uitest-fake-account-exists", "complete"]
        if attest { args.append("-uitest-fake-attest-support") }
        app.launchForUITest(seed: "minimal", deeplink: "groups", extraArguments: args)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap no completó.")
        let cta = app.buttons["groups_empty_state_signin"].firstMatch
        XCTAssertTrue(cta.waitForExistence(timeout: 20), "No salió «Tus grupos están en tu cuenta».")
        cta.tap()
        let google = app.buttons["groups_signin_button_google"]
        XCTAssertTrue(google.waitForExistence(timeout: 10), "No se abrió «Conecta tu cuenta».")
        google.tap()
        XCTAssertTrue(app.descendants(matching: .any)["groups_account_complete_block"].waitForExistence(timeout: 20),
                      "No salió el bloqueo de la cuenta completa.")
        return app
    }

    /// Con la tarjeta de la nube disponible en Ajustes: el botón está y lleva a «Dónde viven tus datos».
    func test_blockButton_opensStorageSettings() {
        let app = launchToBlock(attest: true)
        let button = app.buttons["groups_account_complete_open_storage"]
        XCTAssertTrue(button.waitForExistence(timeout: 5), "El bloqueo no ofrece el botón a «Dónde viven tus datos».")
        attachScreenshot("despues-bloqueo")
        button.tap()
        XCTAssertTrue(app.descendants(matching: .any)["storage_status_card"].waitForExistence(timeout: 15),
                      "El botón no llevó a «Dónde viven tus datos».")
        attachScreenshot("despues-ajustes")
    }

    private func attachScreenshot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Sin App Attest, Ajustes no ofrece la tarjeta: el bloqueo no manda a nadie allí.
    func test_withoutAttest_blockHasNoStorageButton() {
        let app = launchToBlock(attest: false)
        XCTAssertTrue(app.buttons["groups_account_complete_use_another"].exists)
        XCTAssertFalse(app.buttons["groups_account_complete_open_storage"].exists,
                       "Sin la tarjeta en Ajustes, el botón promete algo que no está.")
    }
}
