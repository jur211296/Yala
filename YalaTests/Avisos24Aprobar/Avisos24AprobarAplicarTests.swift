//
//  Avisos24AprobarAplicarTests.swift
//  YalaTests
//
//  La mitad de la app de «Aprobar desde el aviso»: lo que la vista ampliada dejó en la cola se pone en el borrador, se
//  guarda con las reglas de la Bandeja y aplicarlo dos veces no duplica el gasto. Y la ficha que viaja en el aviso.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("Avisos 2.4 · aprobar desde el aviso, del lado de la app", .serialized)
@MainActor
struct Avisos24AprobarAplicarTests {

    private struct Fixture {
        let context: ModelContext
        let defaults: UserDefaults
        let visa: Account
        let ahorros: Account
        let streaming: Subcategory
        let musica: Subcategory
    }

    private func fixture() throws -> Fixture {
        let context = try makeTestContext()
        let visa = makeTestAccount(context: context, name: "PRUEBA-Visa", currencyCode: "PEN")
        let ahorros = makeTestAccount(context: context, name: "PRUEBA-Ahorros", currencyCode: "PEN")
        let ocio = makeTestCategory(context: context, name: "PRUEBA-Ocio")
        let streaming = makeTestSubcategory(context: context, name: "PRUEBA-Streaming", category: ocio)
        let musica = makeTestSubcategory(context: context, name: "PRUEBA-Música", category: ocio)
        try context.save()
        DraftService.shared.setContext(context)
        // Los avisos que `aprobar` manda se guardan en Bandeja › Avisos: a una carpeta temporal, no al App Group.
        AvisosGuardados24Almacen.carpetaDePrueba = FileManager.default.temporaryDirectory
            .appendingPathComponent("avisos24aprobar-\(UUID().uuidString)", isDirectory: true)
        return Fixture(context: context, defaults: makeIsolatedDefaults(prefix: "avisos24aprobar"), visa: visa,
                       ahorros: ahorros, streaming: streaming, musica: musica)
    }

    private func soltar() {
        DraftService.shared.setContext(nil)
        if let carpeta = AvisosGuardados24Almacen.carpetaDePrueba {
            if FileManager.default.fileExists(atPath: carpeta.path) {
                do { try FileManager.default.removeItem(at: carpeta) } catch {
                    print("Avisos24AprobarAplicarTests: Error borrando la carpeta de prueba: \(error)")
                }
            }
        }
        AvisosGuardados24Almacen.carpetaDePrueba = nil
    }

    /// 3-dic-2026: un día ya pasado (aprobar rechaza una fecha futura; ver `aprobar_siGuardarFalla_conservaLoElegido`).
    private nonisolated static let diaDelPago = Date(timeIntervalSinceReferenceDate: 818_000_000)

    private func borrador(_ f: Fixture, cuenta: Account?, sub: Subcategory?,
                          fecha: Date = diaDelPago) throws -> (InboxDraft, String) {
        let draft = InboxDraft(note: "PRUEBA-Netflix", amount: -44.90,
                               date: fecha, account: cuenta,
                               subcategory: sub, sourceType: .scheduledPayment, needsUserInput: [])
        f.context.insert(draft)
        try f.context.save()
        return (draft, ClaveBorrador.de(draft.createdAt))
    }

    private func registros(_ f: Fixture) throws -> [TransactionItem] {
        try f.context.fetch(FetchDescriptor<TransactionItem>())
    }

    private func pendiente(_ clave: String, _ f: Fixture) -> InboxDraft? {
        Avisos24AperturaBorrador.borrador(clave: clave, in: f.context)
    }

    private func encolar(_ clave: String, cuenta: Account?, sub: Subcategory?, _ f: Fixture) {
        Avisos24AprobarAlmacen.encolar(
            Avisos24AprobarDecision(clave: clave, cuentaID: cuenta?.shortcutID.uuidString,
                                    subcategoriaID: sub?.shortcutID.uuidString, accion: .aprobar),
            en: f.defaults)
    }

    // MARK: - Aprobar

    /// Lo elegido en los chips es lo que se guarda: otra cuenta y otra categoría que las sugeridas.
    @Test func aprobar_guardaConLoElegidoEnLaVista() async throws {
        let f = try fixture()
        defer { soltar() }
        let (_, clave) = try borrador(f, cuenta: f.visa, sub: f.streaming)
        encolar(clave, cuenta: f.ahorros, sub: f.musica, f)

        await Avisos24PagoAutomatico.aprobar(clave: clave, context: f.context, defaults: f.defaults)

        let guardados = try registros(f)
        #expect(guardados.count == 1)
        #expect(guardados.first?.account?.shortcutID == f.ahorros.shortcutID)
        #expect(guardados.first?.subcategory?.shortcutID == f.musica.shortcutID)
        #expect(pendiente(clave, f) == nil)
        #expect(Avisos24AprobarAlmacen.cola(en: f.defaults).isEmpty)
        #expect(Avisos24AprobarAlmacen.resueltos(en: f.defaults).contains(clave))
    }

    /// Aplicar la misma decisión dos veces (dos toques, la cola y el botón a la vez) no duplica el gasto.
    @Test func aprobar_dosVeces_unSoloGasto() async throws {
        let f = try fixture()
        defer { soltar() }
        let (_, clave) = try borrador(f, cuenta: f.visa, sub: f.streaming)
        encolar(clave, cuenta: f.visa, sub: f.streaming, f)

        await Avisos24PagoAutomatico.aprobar(clave: clave, context: f.context, defaults: f.defaults)
        encolar(clave, cuenta: f.visa, sub: f.streaming, f)
        await Avisos24PagoAutomatico.aprobar(clave: clave, context: f.context, defaults: f.defaults)

        #expect(try registros(f).count == 1)
        #expect(Avisos24AprobarAlmacen.cola(en: f.defaults).isEmpty, "La segunda decisión se descarta.")
    }

    /// Sin decisión en la cola (el botón del aviso sin abrir la vista), aprueba con lo sugerido.
    @Test func aprobar_sinCola_usaLoSugerido() async throws {
        let f = try fixture()
        defer { soltar() }
        let (_, clave) = try borrador(f, cuenta: f.visa, sub: f.streaming)

        await Avisos24PagoAutomatico.aprobar(clave: clave, context: f.context, defaults: f.defaults)

        #expect(try registros(f).first?.account?.shortcutID == f.visa.shortcutID)
    }

    /// Si guardar falla (aquí, una fecha futura, que aprobar rechaza), el borrador sigue en la Bandeja con lo elegido.
    @Test func aprobar_siGuardarFalla_conservaLoElegido() async throws {
        let f = try fixture()
        defer { soltar() }
        let (draft, clave) = try borrador(f, cuenta: f.visa, sub: f.streaming,
                                          fecha: Date(timeIntervalSinceReferenceDate: 3_000_000_000))  // 2096
        encolar(clave, cuenta: f.ahorros, sub: f.musica, f)

        await Avisos24PagoAutomatico.aprobar(clave: clave, context: f.context, defaults: f.defaults)

        #expect(try registros(f).isEmpty)
        #expect(pendiente(clave, f) != nil)
        #expect(draft.account?.shortcutID == f.ahorros.shortcutID)
        #expect(draft.subcategory?.shortcutID == f.musica.shortcutID)
        #expect(!Avisos24AprobarAlmacen.resueltos(en: f.defaults).contains(clave))
    }

    /// Un borrador sin categoría no se guarda desde el aviso: sigue en la Bandeja.
    @Test func aprobar_borradorIncompleto_noGuarda() async throws {
        let f = try fixture()
        defer { soltar() }
        let (_, clave) = try borrador(f, cuenta: f.visa, sub: nil)

        await Avisos24PagoAutomatico.aprobar(clave: clave, context: f.context, defaults: f.defaults)

        #expect(try registros(f).isEmpty)
        #expect(pendiente(clave, f) != nil)
    }

    /// Como al deslizar en la Bandeja: con la cuenta archivada no se guarda y se pide revisarlo en Yala.
    @Test func aprobar_cuentaArchivada_noGuarda() async throws {
        let f = try fixture()
        defer { soltar() }
        f.visa.isArchived = true
        try f.context.save()
        let (_, clave) = try borrador(f, cuenta: f.visa, sub: f.streaming)

        await Avisos24PagoAutomatico.aprobar(clave: clave, context: f.context, defaults: f.defaults)

        #expect(try registros(f).isEmpty)
        #expect(pendiente(clave, f) != nil)
    }

    /// Elegir en los chips una cuenta que mientras tanto se archivó no la pone: el borrador conserva la suya.
    @Test func aplicarEleccion_noPoneUnaCuentaArchivada() throws {
        let f = try fixture()
        defer { soltar() }
        f.ahorros.isArchived = true
        let (draft, clave) = try borrador(f, cuenta: f.visa, sub: f.streaming)
        let decision = Avisos24AprobarDecision(clave: clave, cuentaID: f.ahorros.shortcutID.uuidString,
                                               subcategoriaID: f.musica.shortcutID.uuidString, accion: .abrir)

        #expect(Avisos24AprobarCola.aplicarEleccion(decision, a: draft, context: f.context))

        #expect(draft.account?.shortcutID == f.visa.shortcutID)
        #expect(draft.subcategory?.shortcutID == f.musica.shortcutID)
    }

    /// Un borrador que ya no está pendiente (aprobado en la Bandeja): la decisión se tira y queda resuelto.
    @Test func aprobar_borradorYaResuelto_descartaYRecuerda() async throws {
        let f = try fixture()
        defer { soltar() }
        encolar("PRUEBA-no-existe", cuenta: f.visa, sub: f.streaming, f)

        await Avisos24PagoAutomatico.aprobar(clave: "PRUEBA-no-existe", context: f.context, defaults: f.defaults)

        #expect(try registros(f).isEmpty)
        #expect(Avisos24AprobarAlmacen.cola(en: f.defaults).isEmpty)
        #expect(Avisos24AprobarAlmacen.resueltos(en: f.defaults).contains("PRUEBA-no-existe"))
    }

    // MARK: - La ficha

    /// Solo cuentas de la moneda del pago, lo sugerido dentro y elegido, y como mucho tres.
    @Test func ficha_cuentasDeLaMonedaConLaSugeridaDentro() throws {
        let f = try fixture()
        defer { soltar() }
        _ = makeTestAccount(context: f.context, name: "PRUEBA-Dólares", currencyCode: "USD")
        _ = makeTestAccount(context: f.context, name: "PRUEBA-Caja", currencyCode: "PEN")
        _ = makeTestAccount(context: f.context, name: "PRUEBA-Billetera", currencyCode: "PEN")
        let (draft, _) = try borrador(f, cuenta: f.visa, sub: f.streaming)

        let ficha = Avisos24AprobarFichas.ficha(draft: draft, comercio: "PRUEBA-Netflix", monto: "S/ 44.90",
                                                moneda: "PEN", estado: .listo, motivo: "", context: f.context)

        #expect(ficha.cuentas.count == Avisos24AprobarLogica.limite)
        #expect(!ficha.cuentas.contains { $0.nombre == "PRUEBA-Dólares" })
        #expect(ficha.cuentas.contains { $0.id == f.visa.shortcutID.uuidString })
        #expect(ficha.cuentaSugerida == f.visa.shortcutID.uuidString)
        #expect(ficha.subcategorias.contains { $0.id == f.streaming.shortcutID.uuidString })
        #expect(ficha.cuentas.allSatisfy { !$0.etiquetaVoz.isEmpty })
    }

    @Test func ficha_incompleta_noTraeChips() throws {
        let f = try fixture()
        defer { soltar() }
        let (draft, _) = try borrador(f, cuenta: nil, sub: nil)

        let ficha = Avisos24AprobarFichas.ficha(draft: draft, comercio: "PRUEBA-Netflix", monto: "S/ 44.90",
                                                moneda: "PEN", estado: .incompleto, motivo: "x", context: f.context)

        #expect(ficha.cuentas.isEmpty && ficha.subcategorias.isEmpty)
        #expect(Avisos24AprobarLogica.vistaInicial(ficha: ficha, resueltos: []) == .incompleto)
    }

    @Test func motivo_segunLoQueFalta() {
        #expect(Avisos24AprobarFichas.motivo(tieneCuenta: true, tieneSubcategoria: true, pideFormulario: false,
                                             esImporteVariable: false).isEmpty)
        #expect(Avisos24AprobarFichas.motivo(tieneCuenta: false, tieneSubcategoria: true, pideFormulario: false,
                                             esImporteVariable: false) == AvisosAprobar24Text.faltaCuenta)
        #expect(Avisos24AprobarFichas.motivo(tieneCuenta: false, tieneSubcategoria: false, pideFormulario: false,
                                             esImporteVariable: false) == AvisosAprobar24Text.faltanAmbas)
        #expect(Avisos24AprobarFichas.motivo(tieneCuenta: true, tieneSubcategoria: true, pideFormulario: true,
                                             esImporteVariable: false) == AvisosAprobar24Text.seCompletaEnYala)
        #expect(Avisos24AprobarFichas.motivo(tieneCuenta: true, tieneSubcategoria: true, pideFormulario: false,
                                             esImporteVariable: true) == AvisosAprobar24Text.montoVariable)
    }
}
