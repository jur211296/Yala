//
//  ArreglosFinde23TextosTests.swift
//  YalaTests
//
//  Lote «Arreglos 2.3 (3 de 3)»: Yala en inglés, pie de la bienvenida con iCloud, textos de tutoriales, barrido del iPhone
//  14, reenvío desde Gmail y esqueleto del Panel.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

private enum Fuente {
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    static func leer(_ ruta: String) throws -> String {
        try String(contentsOf: repo.appendingPathComponent(ruta), encoding: .utf8)
    }

    /// Una tabla `.strings` de un idioma, como diccionario.
    static func tabla(_ idioma: String, _ nombre: String = "Localizable") throws -> [String: String] {
        let url = repo.appendingPathComponent("Yala/Resources/\(idioma).lproj/\(nombre).strings")
        guard let dict = NSDictionary(contentsOf: url) as? [String: String] else {
            throw CocoaError(.fileReadCorruptFile, userInfo: [NSFilePathErrorKey: url.path])
        }
        return dict
    }

    static let idiomas = ["de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl", "pt",
                          "pt-BR", "pt-PT", "zh-Hans"]
}

// MARK: - Idioma de Yala

@MainActor
@Suite("Arreglos 2.3 · Siri y Atajos y Buscar siguen el idioma de Yala", .serialized)
struct ArreglosFinde23IdiomaTests {
    @Test func laFilaDeSiri_yLaPestanaBuscar_salenEnElIdiomaDeYala() async throws {
        try await withSharedStateIsolated(.appLanguage) {
            LanguageManager.overrideLanguage = "en"
            #expect(L10n.ArreglosFinde23.siriShortcutsRow == "Siri & Shortcuts")
            #expect(L10n.Tab.search == "Search")
            LanguageManager.overrideLanguage = "es-419"
            #expect(L10n.ArreglosFinde23.siriShortcutsRow == "Siri y Atajos")
            #expect(L10n.Tab.search == "Buscar")
        }
    }

    /// Con `String(localized:)` la fila seguía el idioma del teléfono; sin título, la pestaña también.
    @Test func elCableado_noVuelveAlIdiomaDelTelefono() throws {
        let perfil = try Fuente.leer("Yala/App/Views/Profile/ProfileView.swift")
        #expect(!perfil.contains("String(localized: \"settings.siriShortcuts\")"))
        // Integraciones 2.4: la fila de Siri salió de Ajustes; la de Integraciones también sigue el idioma de Yala.
        #expect(perfil.contains("title: L10n.Integraciones24.title"))
        let contenido = try Fuente.leer("Yala/App/ContentView.swift")
        #expect(contenido.contains("Tab(L10n.Tab.search, systemImage: \"magnifyingglass\", value: .search, role: .search)"))
        #expect(!contenido.contains("Tab(value: .search, role: .search)"))
    }
}

// MARK: - Pie de «Tu Yala»

@Suite("Arreglos 2.3 · el pie de «Tu Yala» sale del destino de los datos")
struct ArreglosFinde23BienvenidaTests {
    @Test func elDestino_loDiceElModoDeAlmacenamiento() {
        #expect(WelcomeConversationView.livesInYalaAccount(storageMode: .cloud))
        #expect(!WelcomeConversationView.livesInYalaAccount(storageMode: .icloud))
    }

    /// La sesión del llavero sobrevive a desinstalar: no puede decidir el pie (barrido de la build 7).
    @Test func laBienvenida_noLeeLaSesionDelLlaveroParaElPie() throws {
        let contenido = try Fuente.leer("Yala/App/ContentView.swift")
        #expect(!contenido.contains("livesInYalaAccount: CloudAuthService.shared.hasSession"))
        #expect(contenido.contains("WelcomeConversationView.livesInYalaAccount(storageMode: StorageModePersistence.read())"))
    }
}

// MARK: - Tutoriales y barrido

@Suite("Arreglos 2.3 · textos de tutoriales y del barrido")
struct ArreglosFinde23TutorialesTests {
    /// Cada paso nombra el botón que existe hoy, en el mismo idioma que la pantalla que lo pinta.
    @Test(arguments: Fuente.idiomas)
    func losPasos_nombranLosBotonesDeHoy(_ idioma: String) throws {
        let loc = try Fuente.tabla(idioma)
        let crear = try #require(try Fuente.tabla(idioma, "AsistenteCuenta")["asistenteCuenta.create"])
        let favorito = try #require(try Fuente.tabla(idioma, "NuevoRegistroB1")["nr.more.favorite"])
        let suscripcion = try #require(loc["pasos23.payment.isSubscription"])
        #expect(loc["tutorials.createAccount.step2.desc"]?.contains(crear) == true, "\(idioma): «\(crear)»")
        #expect(loc["tutorials.createFavorites.step0.desc"]?.contains(favorito) == true, "\(idioma): «\(favorito)»")
        #expect(loc["tutorials.createScheduledPayments.step3.desc"]?.contains(suscripcion) == true,
                "\(idioma): «\(suscripcion)»")
        #expect(loc["tutorials.createFavorites.step0.desc"]?.contains("···") == true, "\(idioma): falta «···»")
    }

    @Test func enEspanol_losTextosViejosYaNoEstan() throws {
        for idioma in ["es", "es-419", "es-AR", "es-ES"] {
            let loc = try Fuente.tabla(idioma)
            #expect(loc["tutorials.createScheduledPayments.step3.desc"]?.contains("Más opciones") == false)
            #expect(loc["tutorials.createFavorites.step0.desc"]?.contains("debajo del monto") == false)
            #expect(loc["tutorials.panelFiltering.step0.desc"]?.contains("subcategoría") == true)
            #expect(loc["tutorials.inboxApproval.title"] == "Bandeja", "\(idioma): decisión 43, «Bandeja»")
            #expect(loc["accessibility.inbox"] == "Bandeja", "\(idioma): la guía de lugares también lo enseña")
        }
    }

    /// La grabación de Distribución busca la página por su id de contenedor y lo de dentro por su etiqueta.
    @Test func laGrabacionDeDistribucion_buscaLaPaginaPorSuContenedor() throws {
        let fuente = try Fuente.leer("YalaUITests/Flows/TutorialVideoRecordingUITests.swift")
        #expect(fuente.contains("app.otherElements[\"distribution_page_category\"]"))
        #expect(fuente.contains("app.otherElements[\"distribution_page_subcategory\"]"))
        #expect(!fuente.contains("staticTexts.matching(identifier: \"distribution_page_category\")"))
        #expect(!fuente.contains("\"identifier == %@ AND label BEGINSWITH %@\""))
    }
}

// MARK: - Migración de transferencias

@MainActor
@Suite("Arreglos 2.3 · la migración de transferencias no repite su aviso", .serialized)
struct ArreglosFinde23TransferMigrationTests {
    private static let key = "TransferMigrationV1Completed"

    /// Sin categoría «Ingresos» y sin nada que mover, se marca hecha en vez de reintentar en cada aparición del Panel.
    @Test func sinNadaQueMover_seMarcaHecha() throws {
        let previo = UserDefaults.standard.object(forKey: Self.key)
        defer { UserDefaults.standard.set(previo, forKey: Self.key) }
        UserDefaults.standard.removeObject(forKey: Self.key)
        let context = try makeTestContext()

        TransferMigrationService.migratePositiveTransfersIfNeeded(in: context)

        #expect(UserDefaults.standard.bool(forKey: Self.key))
        let subcategorias = try context.fetch(FetchDescriptor<Subcategory>())
        #expect(subcategorias.isEmpty, "Sin nada que mover no crea la subcategoría de destino.")
    }
}

// MARK: - Esqueleto del Panel

@Suite("Arreglos 2.3 · el esqueleto del Panel recuerda si había datos")
struct ArreglosFinde23EsqueletoTests {
    @Test func laRegla_cuentasORegistros() {
        #expect(!PanelSkeletonMemory.hadData(accountCount: 0, transactionCount: 0))
        #expect(PanelSkeletonMemory.hadData(accountCount: 1, transactionCount: 0))
        #expect(PanelSkeletonMemory.hadData(accountCount: 0, transactionCount: 3))
    }

    @Test func seGuarda_ySeCorrigeSola() {
        let defaults = makeIsolatedDefaults()
        #expect(!PanelSkeletonMemory.read(defaults))
        PanelSkeletonMemory.record(accountCount: 2, transactionCount: 10, defaults: defaults)
        #expect(PanelSkeletonMemory.read(defaults))
        PanelSkeletonMemory.record(accountCount: 0, transactionCount: 0, defaults: defaults)
        #expect(!PanelSkeletonMemory.read(defaults))
    }

    /// Solo un `Bool`: nada personal en lo recordado.
    @Test func loRecordado_esSoloUnBool() {
        let defaults = makeIsolatedDefaults()
        PanelSkeletonMemory.record(accountCount: 5, transactionCount: 50, defaults: defaults)
        #expect(defaults.object(forKey: PanelSkeletonMemory.key) is Bool)
    }

    @Test func elPanel_usaElEsqueletoNuevo() throws {
        let panel = try Fuente.leer("Yala/App/Views/Panel/PanelView.swift")
        #expect(panel.contains(".panelLoadingSkeleton(!viewModel.isReady || PanelSkeletonMemory.holdsForUITest || cubiertoPorLaEntrada,"))
        #expect(!panel.contains(".yalaSkeleton(!viewModel.isReady)"))
    }
}

// MARK: - Reenviar desde Gmail

@Suite("Arreglos 2.3 · Reenviar desde Gmail abre la cuenta correcta y deja seguir")
struct ArreglosFinde23GmailTests {
    @Test func elEnlace_llevaLaCuentaConAuthuser() throws {
        let url = try #require(BankEmailProvider.gmail.settingsURL(gmailAccount: " Ana.Perez@Gmail.com "))
        #expect(url.absoluteString == "https://mail.google.com/mail/?authuser=ana.perez@gmail.com#settings/fwdandpop")
    }

    @Test func unMasEnElCorreo_seCodifica() throws {
        let url = try #require(BankEmailProvider.gmail.settingsURL(gmailAccount: "ana+banco@gmail.com"))
        #expect(url.absoluteString.contains("authuser=ana%2Bbanco@gmail.com"))
    }

    @Test func sinCorreoValido_quedaElEnlaceDeSiempre() {
        #expect(BankEmailProvider.gmail.settingsURL(gmailAccount: nil) == BankEmailProvider.gmail.settingsURL)
        #expect(BankEmailProvider.gmail.settingsURL(gmailAccount: "ana") == BankEmailProvider.gmail.settingsURL)
        #expect(BankEmailProvider.gmail.settingsURL(gmailAccount: "ana@gmail") == BankEmailProvider.gmail.settingsURL)
        #expect(BankEmailProvider.outlook.settingsURL(gmailAccount: "ana@gmail.com") == BankEmailProvider.outlook.settingsURL)
    }

    @Test func elCorreoDePartida() {
        #expect(BankEmailGmailAccount.initial(stored: "otra@gmail.com", signInEmail: "ana@gmail.com") == "otra@gmail.com")
        #expect(BankEmailGmailAccount.initial(stored: nil, signInEmail: "ana@gmail.com") == "ana@gmail.com")
        #expect(BankEmailGmailAccount.initial(stored: nil, signInEmail: "ana@icloud.com") == "")
    }

    @Test func seGuarda_soloUnCorreoValido() {
        let defaults = makeIsolatedDefaults()
        BankEmailGmailAccount.save("ana@gmail.com", defaults: defaults)
        #expect(BankEmailGmailAccount.stored(defaults) == "ana@gmail.com")
        BankEmailGmailAccount.save("ana@gm", defaults: defaults)
        #expect(BankEmailGmailAccount.stored(defaults) == "ana@gmail.com", "A medio escribir no pisa lo guardado.")
        BankEmailGmailAccount.save("  ", defaults: defaults)
        #expect(BankEmailGmailAccount.stored(defaults) == nil)
    }

    private func info(last: Double?, code: Double? = nil, link: Double? = nil) -> BankEmailAddressInfo {
        BankEmailAddressInfo(
            address: "auto+x@yalainbox.com",
            lastReceivedAtMs: last,
            gmailConfirmation: code.map { .init(code: "123", receivedAtMs: $0) },
            gmailLink: link.map { .init(url: "https://mail-settings.google.com/mail/vf-x", receivedAtMs: $0) })
    }

    /// El servidor cuenta el propio correo de confirmación como recibido: solo vale lo que llega DESPUÉS.
    @Test func reenvioYaActivo_soloConAlgoPosteriorALaConfirmacion() {
        #expect(!GmailConfirmationStepLogic.forwardingAlreadyWorks(info(last: 1_000, link: 1_000)))
        #expect(!GmailConfirmationStepLogic.forwardingAlreadyWorks(info(last: 1_500, link: 1_000)), "Dentro del margen.")
        #expect(GmailConfirmationStepLogic.forwardingAlreadyWorks(info(last: 10_000, link: 1_000)))
        #expect(GmailConfirmationStepLogic.forwardingAlreadyWorks(info(last: 10_000, code: 500, link: 1_000)))
        #expect(!GmailConfirmationStepLogic.forwardingAlreadyWorks(info(last: 10_000)), "Sin confirmación no se sabe.")
        #expect(!GmailConfirmationStepLogic.forwardingAlreadyWorks(info(last: nil, link: 1_000)))
    }

    @Test func laOferta_reenvioActivoGanaAlEnlace() {
        #expect(GmailConfirmationStepLogic.offer(for: info(last: 10_000, link: 1_000)) == .alreadyWorking)
        if case .link = GmailConfirmationStepLogic.offer(for: info(last: 1_000, link: 1_000)) {} else {
            Issue.record("Con solo el correo de confirmación, la oferta sigue siendo el enlace.")
        }
        #expect(GmailConfirmationStepLogic.offer(for: info(last: nil)) == .search)
    }

    /// La salida «Ya la confirmé en Gmail» va en el paso 3 de Gmail (el bloqueo del 27-nov).
    @Test func elPasoDeConfirmar_tieneSalidaVisible() throws {
        let fuente = try Fuente.leer("Yala/App/Views/Settings/BankEmailForwardingView.swift")
        #expect(fuente.contains("step.secondaryAction = StepGuideStep.Action("))
        #expect(fuente.contains("L10n.CorreosBancoGuia.Gmail.confirmAlreadyDone"))
        let guia = try Fuente.leer("Yala/App/DesignSystem/StepGuide.swift")
        #expect(guia.contains("secondary.perform { advance(from: index) }"))
    }

    @Test(arguments: Fuente.idiomas)
    func losTextosNuevos_estanEnCadaIdioma(_ idioma: String) throws {
        let tabla = try Fuente.tabla(idioma, "CorreosBancoGuia")
        for key in ["gmail.account.label", "gmail.account.placeholder", "gmail.account.hint", "gmail.confirm.alreadyDone",
                    "gmail.confirm.working"] {
            #expect(tabla["correosGuia.\(key)"]?.isEmpty == false, "\(idioma): falta \(key)")
        }
        let pasos = try #require(tabla["correosGuia.gmail.confirm.waiting"])
        #expect(pasos.contains("Invalid forwarding address"), "\(idioma): el mensaje real de Gmail")
        #expect(pasos.contains("Remove address"), "\(idioma): qué hacer si no llega")
        #expect(try #require(tabla["correosGuia.gmail.add.detail"]).contains("Add a forwarding address"))
    }
}

// MARK: - Un solo permiso de Yala IA con cuenta en la nube (opción A de Jürgen, 28-nov-2026)

@Suite("Arreglos 2.3 · «Antes de empezar» da también el permiso de la nube")
struct ArreglosFinde23PermisoIATests {
    @Test func laPantalla_incluyeLaNube_soloSiAunNoSeContesto() {
        #expect(YalaIAOnboardingConsentScope.includesCloudExplore(available: true, consent: nil))
        #expect(!YalaIAOnboardingConsentScope.includesCloudExplore(available: false, consent: nil), "En iCloud no.")
        #expect(!YalaIAOnboardingConsentScope.includesCloudExplore(available: true, consent: .accepted))
        #expect(!YalaIAOnboardingConsentScope.includesCloudExplore(available: true, consent: .declined),
                "Quien la rechazó en Ajustes no la acepta sin querer aquí.")
    }

    /// Mismo texto legal que el aviso, y el «Aceptar y empezar» guarda los dos permisos.
    @Test func elCableado_muestraElTextoEntero_yGuardaLosDos() throws {
        let fuente = try Fuente.leer("Yala/App/Views/Chat/Onboarding/YalaAIOnboardingView.swift")
        #expect(fuente.contains("body: L10n.AIConsent.cloudExploreMessage"))
        #expect(fuente.contains("if includesCloudExplore { YalaIACloudExploreConsentStore.write(.accepted) }"))
        #expect(fuente.contains("L10n.ArreglosFinde23.aiConsentDecideCloudBody("))
    }

    @Test(arguments: Fuente.idiomas)
    func laPantalla_diceDondeSeApagaLaNube(_ idioma: String) throws {
        let loc = try Fuente.tabla(idioma)
        let texto = try #require(loc["arreglosFinde23.aiConsent.decideCloudBody"])
        #expect(texto.contains("%1$@") && texto.contains("%2$@"), "\(idioma): la ruta y la fila")
    }
}
