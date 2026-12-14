//
//  BloqueoGruposLlevaAAjustesTests.swift
//  YalaTests
//
//  Lote L24b · YAL-72 (`groups-block-has-no-route-to-storage-settings`).
//
//  Cuando Grupos bloquea una cuenta que ya tiene Yala completo, la segunda salida —«usar esa cuenta para tus
//  finanzas»— era una frase: no había ningún intent de router que llegara a «Dónde viven tus datos». Desde este lote
//  hay uno (`RouterIntent.presentStorageSettings`), lo drena `ContentView` con su hoja de Ajustes abierta en esa fila, y
//  el bloqueo lo pide con un botón del mismo estilo que «Usar otra cuenta». El botón solo sale si Ajustes ofrece de
//  verdad la tarjeta de la nube (`StorageRowGateLogic.offersCloudMigrationEntry`): sin App Attest o con el kill puesto,
//  sería la misma promesa rota con otro envoltorio.
//

import Foundation
import Testing

@testable import Yala

@Suite("L24b · YAL-72 · el bloqueo de Grupos lleva a Ajustes con un toque")
struct BloqueoGruposLlevaAAjustesTests {

    private static let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    private static func fuente(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    /// Cuerpo de una llave que abre en `cabecera`, contando llaves.
    private static func cuerpo(de cabecera: String, en texto: String) throws -> String {
        let inicio = try #require(texto.range(of: cabecera))
        var profundidad = 0
        var dentro = false
        var fin = inicio.upperBound
        for indice in texto[inicio.lowerBound...].indices {
            let c = texto[indice]
            if c == "{" { profundidad += 1; dentro = true }
            if c == "}" { profundidad -= 1 }
            if dentro && profundidad == 0 { fin = texto.index(after: indice); break }
        }
        return String(texto[inicio.lowerBound..<fin])
    }

    /// El intent existe, lo drena `ContentView` y es una respuesta a un toque: no espera detrás de otra hoja.
    @Test @MainActor func elIntentoVaAContentView() {
        let intento = RouterIntent.presentStorageSettings
        #expect(intento.handler == .contentView)
        #expect(intento.id == "storageSettings")
        #expect(!RouterConsumerGateLogic.waitsForForeignPresentation(intento))
        #expect(!intento.supersedesWelcomeChain)
    }

    /// `ContentView` lo drena abriendo su hoja de Ajustes EN la fila de almacenamiento, no en la de iCloud.
    @Test func contentViewAbreAjustesEnLaFilaDeAlmacenamiento() throws {
        let vista = try Self.fuente("Yala/App/ContentView.swift")
        let etiqueta = try #require(vista.range(of: "case .presentStorageSettings:"))
        let siguiente = vista.range(of: "case .", range: etiqueta.upperBound..<vista.endIndex)?.lowerBound
            ?? vista.endIndex
        let rama = String(vista[etiqueta.upperBound..<siguiente])
        #expect(rama.contains("syncSettingsDestination = .storageMode"))
        #expect(rama.contains("showSyncSettingsSheet = true"))
        #expect(vista.contains("ProfileView(initialDestination: syncSettingsDestination)"))
    }

    /// El bloqueo pinta el botón con el MISMO componente que «Usar otra cuenta» y solo si se lo pasan.
    @Test func elBotonUsaElEstiloDeLaOtraSalida() throws {
        let vista = try Self.fuente("Yala/App/Views/Groups/GroupsAccountIsCompleteBlockView.swift")
        #expect(vista.contains("YalaPrimaryButton(L10n.Groups.AccountIsComplete.useAnotherAccount)"))
        #expect(vista.contains("YalaPrimaryButton(L10n.Storage.title)"))
        #expect(vista.contains("if let onOpenStorageSettings"))
        #expect(vista.contains("groups_account_complete_open_storage"))
    }

    /// El modificador pasa el botón solo cuando Ajustes ofrece la tarjeta, y al cerrar el bloqueo pide el intent.
    @Test func elModificadorLoCondicionaYLoPide() throws {
        let mod = try Self.fuente("Yala/App/Views/Shared/GroupsBackendInviteModifier.swift")
        #expect(mod.contains("GroupsAccountIsCompleteBlockView.offersStorageSettingsExit"))
        #expect(mod.contains("RouterEntryGate.shared.submit(.presentStorageSettings)"))
        let vista = try Self.fuente("Yala/App/Views/Groups/GroupsAccountIsCompleteBlockView.swift")
        let puerta = try Self.cuerpo(de: "static var offersStorageSettingsExit: Bool {", en: vista)
        #expect(puerta.contains("StorageRowGateLogic.offersCloudMigrationEntry("))
        #expect(puerta.contains("AppAttestClient.canObtainSessionToken"))
        #expect(puerta.contains("CloudRemoteFlags.cloudModeEnabled"))
    }

    /// La puerta, con sus tres entradas: sin App Attest o con el kill no hay botón (la tarjeta no saldría).
    @Test func laPuertaSigueALaTarjeta() {
        #expect(StorageRowGateLogic.offersCloudMigrationEntry(remoteEnabled: true, isEngaged: false, isAttestSupported: true))
        #expect(!StorageRowGateLogic.offersCloudMigrationEntry(remoteEnabled: true, isEngaged: false, isAttestSupported: false))
        #expect(!StorageRowGateLogic.offersCloudMigrationEntry(remoteEnabled: false, isEngaged: false, isAttestSupported: true))
    }
}
