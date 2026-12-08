//
//  IntegracionesEstado.swift
//  Yala
//
//  Lo que Ajustes › Integraciones sabe de cada integración, leído de donde ya vive (2.4, parte 1):
//  - Avisos de apps: `BankNoticeActivityStore` + `BankNoticeStatus`, por app, en el App Group (la acción de Atajos los
//    escribe desde otro proceso: se relee al aparecer y al volver a primer plano).
//  - Apple Pay: la pausa y la última llegada de `ApplePayPendingStore`, y los borradores `applePay`.
//  - Correos: `BankEmailSetupStore`, `BankEmailAddressInfo.lastReceivedAtMs` (servidor) y los borradores `emailAlert`.
//  - Asistentes: `ConectaTuIAClient.connections()` por `ConectaTuIAModel`, y lo visto (`IntegracionesIAVistas`).
//  Lo que depende de la sesión de la cuenta lo pone la vista, que es quien se repinta con `CloudSessionRevision`.
//

import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class IntegracionesEstado {

    /// Una app de Avisos con lo que pinta su fila del detalle.
    struct AppDetalle: Identifiable, Equatable {
        let bank: BankNoticeBank
        let status: BankNoticeStatus
        let leidosEsteMes: Int
        var id: String { bank.rawValue }
    }

    private(set) var apps: [AppDetalle] = []
    private(set) var applePayEnPausa = false
    private(set) var applePayUltimo: Date?
    private(set) var applePayBorradores = 0
    private(set) var correosPreparados = false
    private(set) var correoInfo: BankEmailAddressInfo?
    private(set) var correosLeidos = 0
    private(set) var correosAvance = false
    private(set) var applePayAvance = false
    private(set) var iaVistas: Set<ConectaTuIALogic.Provider> = []

    let ia: ConectaTuIAModel

    /// El que comparten la página y el detalle (los dos los empuja Ajustes por su cuenta). No guarda contexto: lo
    /// recibe en cada lectura, así que sobrevive a un cambio de almacén sin leer el soltado.
    static let compartido = IntegracionesEstado()

    /// El App Group donde viven Avisos y Apple Pay. En XCUITest, uno aislado (`IntegracionesSemillaUITest`).
    private let appGroup: UserDefaults?
    /// Las preferencias del teléfono (correo preparado, avance de las guías). En XCUITest, las mismas aisladas.
    private let local: UserDefaults
    private let correoFetch: @MainActor () async throws -> BankEmailAddressInfo

    /// Sin `appGroup` ni `local`, los de la app (o los aislados de XCUITest). Se resuelven aquí y no en el valor por
    /// defecto del parámetro, que se evalúa fuera del hilo principal.
    init(
        appGroup: UserDefaults? = nil,
        local: UserDefaults? = nil,
        ia: ConectaTuIAModel? = nil,
        correoFetch: (@MainActor () async throws -> BankEmailAddressInfo)? = nil
    ) {
        self.appGroup = appGroup ?? IntegracionesSemillaUITest.appGroup ?? BankNoticeActivityStore.appGroupDefaults
        self.local = local ?? IntegracionesSemillaUITest.local ?? .standard
        self.ia = ia ?? ConectaTuIAModel(client: Self.iaClient())
        self.correoFetch = correoFetch ?? Self.correoFetchPorDefecto
    }

    private static func iaClient() -> ConectaTuIAClient {
        #if DEBUG
        if ConectaTuIADemo.isActive { return ConectaTuIADemo.client() }
        #endif
        return ConectaTuIAClient()
    }

    private static func correoFetchPorDefecto() async throws -> BankEmailAddressInfo {
        if UITestHooks.bankEmailFake {
            return BankEmailModel.uiTestInfo(withGmailCode: false)
        }
        return try await BankEmailDraftService.makeClient().address()
    }

    // MARK: - Foto para los chips

    func foto(correosTieneCuenta: Bool, iaTieneCuenta: Bool, cuenta: String?) -> IntegracionesFoto {
        var foto = IntegracionesFoto()
        foto.avisos = apps.map { .init(bank: $0.bank, status: $0.status, leidosEsteMes: $0.leidosEsteMes) }
        foto.applePayConectado = applePayUltimo != nil || applePayBorradores > 0
        foto.applePayEnPausa = applePayEnPausa
        foto.correosTieneCuenta = correosTieneCuenta
        foto.correosPreparados = correosPreparados
        if let correoInfo {
            foto.ultimoCorreo = correoInfo.lastReceivedAtMs.map { .el(Date(timeIntervalSince1970: $0 / 1000)) } ?? .nunca
        }
        foto.correosLeidos = correosLeidos
        foto.iaTieneCuenta = iaTieneCuenta
        if case .loaded(let lista) = ia.phase {
            foto.iaConectadas = Set(lista.compactMap(IntegracionesIAVistas.proveedor(de:)))
        }
        foto.iaVistas = IntegracionesIAVistas.leer(cuenta: cuenta, defaults: local)
        return foto
    }

    // MARK: - Lecturas

    /// Lo que está en el teléfono: App Group, borradores y preferencias. Barato: va en cada aparición.
    func refrescarLocal(context: ModelContext, now: Date = .now) {
        apps = BankNoticeActivityStore.knownBanks(defaults: appGroup).map { bank in
            let activity = BankNoticeActivityStore.activity(for: bank, defaults: appGroup)
            let settings = BankNoticeActivityStore.settings(for: bank, defaults: appGroup)
            return AppDetalle(
                bank: bank,
                status: BankNoticeStatus.status(activity: activity, settings: settings, now: now),
                leidosEsteMes: activity.counts(for: now).read)
        }
        applePayEnPausa = ApplePayPendingStore.isPaused(defaults: appGroup)
        let ultimaLlegada = ApplePayPendingStore.lastArrival(defaults: appGroup)
        let ultimoBorrador = ultimoBorrador(fuente: DraftSourceType.applePay.rawValue, context: context)
        applePayUltimo = [ultimaLlegada, ultimoBorrador].compactMap { $0 }.max()
        applePayBorradores = contarBorradores(fuente: DraftSourceType.applePay.rawValue, desde: nil, context: context)
        correosPreparados = BankEmailSetupStore.isSetUp(defaults: local)
        correosLeidos = contarBorradores(
            fuente: DraftSourceType.emailAlert.rawValue,
            desde: Calendar.current.date(byAdding: .day, value: -30, to: now),
            context: context)
        correosAvance = [StepGuideProgressStore.bankEmailGmail, StepGuideProgressStore.bankEmailOutlook,
                         StepGuideProgressStore.bankEmailICloud]
            .contains { local.integer(forKey: StepGuideProgressStore.key($0)) > 0 }
        applePayAvance = local.integer(forKey: StepGuideProgressStore.key(StepGuideProgressStore.applePay)) > 0
    }

    /// Lo que contesta el servidor: la dirección de correo (solo si ya está preparada: pedirla la crea) y las IA.
    func refrescarRemoto(correosTieneCuenta: Bool, iaTieneCuenta: Bool, cuenta: String?) async {
        if correosTieneCuenta, correosPreparados {
            do {
                correoInfo = try await correoFetch()
            } catch {
                #if DEBUG
                print("IntegracionesEstado: Error: \(error)")
                #endif
            }
        }
        if iaTieneCuenta {
            await ia.load()
            if case .loaded(let lista) = ia.phase {
                IntegracionesIAVistas.apuntar(Set(lista.compactMap(IntegracionesIAVistas.proveedor(de:))),
                                              cuenta: cuenta, defaults: local)
            }
        }
    }

    // MARK: - Interruptores

    func pausarApp(_ bank: BankNoticeBank, _ enPausa: Bool, context: ModelContext) {
        var settings = BankNoticeActivityStore.settings(for: bank, defaults: appGroup)
        settings.isPaused = enPausa
        BankNoticeActivityStore.save(settings, for: bank, defaults: appGroup)
        DS.Haptic.selection()
        refrescarLocal(context: context)
    }

    func pausarApplePay(_ enPausa: Bool, context: ModelContext) {
        ApplePayPendingStore.setPaused(enPausa, defaults: appGroup)
        DS.Haptic.selection()
        refrescarLocal(context: context)
    }

    /// Apagar una IA la desconecta en el conector. Si sale bien, deja de pedir «Vuelve a conectar».
    func desconectar(_ proveedor: ConectaTuIALogic.Provider, cuenta: String?) async {
        let suyas = ia.connections.filter { IntegracionesIAVistas.proveedor(de: $0) == proveedor }
        for conexion in suyas {
            await ia.disconnect(conexion)
            if ia.disconnectFailed { return }
        }
        IntegracionesIAVistas.olvidar(proveedor, cuenta: cuenta, defaults: local)
    }

    /// La conexión más antigua de esa IA, para «Conectado desde el…».
    func conectadaDesde(_ proveedor: ConectaTuIALogic.Provider) -> Date? {
        ia.connections
            .filter { IntegracionesIAVistas.proveedor(de: $0) == proveedor }
            .map { Date(timeIntervalSince1970: $0.conectadaEl) }
            .min()
    }

    // MARK: - Borradores

    private func contarBorradores(fuente: String, desde: Date?, context: ModelContext) -> Int {
        do {
            if let desde {
                return try context.fetchCount(FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> {
                    $0.sourceTypeRaw == fuente && $0.createdAt >= desde
                }))
            }
            return try context.fetchCount(FetchDescriptor<InboxDraft>(predicate: #Predicate<InboxDraft> {
                $0.sourceTypeRaw == fuente
            }))
        } catch {
            #if DEBUG
            print("IntegracionesEstado: Error: \(error)")
            #endif
            return 0
        }
    }

    private func ultimoBorrador(fuente: String, context: ModelContext) -> Date? {
        var descriptor = FetchDescriptor<InboxDraft>(
            predicate: #Predicate<InboxDraft> { $0.sourceTypeRaw == fuente },
            sortBy: [SortDescriptor(\InboxDraft.createdAt, order: .reverse)])
        descriptor.fetchLimit = 1
        do {
            return try context.fetch(descriptor).first?.createdAt
        } catch {
            #if DEBUG
            print("IntegracionesEstado: Error: \(error)")
            #endif
            return nil
        }
    }
}
