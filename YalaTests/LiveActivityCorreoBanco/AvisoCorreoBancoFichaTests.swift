//
//  AvisoCorreoBancoFichaTests.swift
//  YalaTests
//
//  El aviso de un gasto del correo del banco con pulsación larga (2.4, card YAL-561). En fichero propio: pide
//  `makeTestContext()` y comparte almacén con la suite de Guardar si vive en el mismo fichero (testing.md).
//

import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import Yala

private func repoSource(_ path: String) throws -> String {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
}

// MARK: - El aviso con pulsación larga

@MainActor
@Suite("Aviso del correo del banco · pulsación larga", .serialized)
struct AvisoCorreoFichaTests {

    private func opcion(_ id: String, _ nombre: String) -> Avisos24AprobarOpcion {
        Avisos24AprobarOpcion(id: id, nombre: nombre, icono: "tag", rellenoHex: "#6366F1", etiquetaVoz: nombre)
    }

    private func opciones() throws -> FichaCorreoBancoOpciones {
        let context = try makeTestContext()
        var o = Avisos24AprobarFichas.opcionesDelCorreo(context: context)
        o.cuentas = [.init(moneda: "PEN", opcion: opcion("c1", "PRUEBA-Uno")), .init(moneda: "PEN", opcion: opcion("c2", "PRUEBA-Dos")),
                     .init(moneda: "PEN", opcion: opcion("c3", "PRUEBA-Tres")), .init(moneda: "PEN", opcion: opcion("c4", "PRUEBA-Cuenta")),
                     .init(moneda: "USD", opcion: opcion("c5", "PRUEBA-Dólares"))]
        o.subcategorias = [opcion("s1", "PRUEBA-Taxi"), opcion("s2", "PRUEBA-Comida")]
        return o
    }

    private let ahora = Date(timeIntervalSinceReferenceDate: 820_000_000)

    @Test func conCuentaYCategoria_hayFicha_yLaSugeridaVaEntreLosChips() throws {
        let o = try opciones()
        let ficha = try #require(FichaCorreoBanco.ficha(userInfo: avisoCorreoBancoDePrueba(), opciones: o, ahora: ahora))
        #expect(ficha.clave == "mail:\(correoBancoIDDePrueba)")
        #expect(ficha.estado == .listo)
        #expect(ficha.monto == "S/ 25.90")
        #expect(ficha.cuentaSugerida == "c4")
        #expect(ficha.subcategoriaSugerida == "s2")
        #expect(ficha.cuentas.count == Avisos24AprobarLogica.limite && ficha.cuentas.contains { $0.id == "c4" })
        #expect(!ficha.cuentas.contains { $0.id == "c5" }, "Una cuenta en otra moneda.")
        #expect(ficha.textos.comercioYFecha.contains("Tienda de prueba"))
        #expect(ficha.textos.aprobar.contains("S/ 25.90") || !o.textos.aprobar.contains("{monto}"))
        let texto = try #require(ficha.comoTexto())
        #expect(!texto.contains("{monto}") && !texto.contains("{comercio}") && !texto.contains("{dia}"))
        #expect(Avisos24AprobarFicha.de(userInfo: [Avisos24AprobarFicha.claveUserInfo: texto]) == ficha)
    }

    @Test func sinCategoria_hayFichaSinNingunaElegida() throws {
        let ficha = try #require(FichaCorreoBanco.ficha(userInfo: avisoCorreoBancoDePrueba(categoria: nil), opciones: try opciones(), ahora: ahora))
        #expect(ficha.subcategoriaSugerida == nil)
        #expect(ficha.subcategorias.count == 2)
    }

    /// Sin ficha, el aviso se ve como antes.
    @Test func sinLoNecesario_noHayFicha() throws {
        let o = try opciones()
        #expect(FichaCorreoBanco.ficha(userInfo: avisoCorreoBancoDePrueba(), opciones: nil, ahora: ahora) == nil)
        #expect(FichaCorreoBanco.ficha(userInfo: avisoCorreoBancoDePrueba(kind: "income"), opciones: o, ahora: ahora) == nil)
        #expect(FichaCorreoBanco.ficha(userInfo: avisoCorreoBancoDePrueba(cuenta: nil), opciones: o, ahora: ahora) == nil)
        #expect(FichaCorreoBanco.ficha(userInfo: avisoCorreoBancoDePrueba(cuenta: "PRUEBA-Otra"), opciones: o, ahora: ahora) == nil)
        #expect(FichaCorreoBanco.ficha(userInfo: avisoCorreoBancoDePrueba(moneda: "USD"), opciones: o, ahora: ahora) == nil)
        #expect(FichaCorreoBanco.ficha(userInfo: ["deepLink": "panel"], opciones: o, ahora: ahora) == nil)
    }

    @Test func dosCuentasConElMismoNombre_noSeAdivina() throws {
        var o = try opciones()
        o.cuentas.append(.init(moneda: "PEN", opcion: opcion("c6", "prueba-cuenta")))
        #expect(FichaCorreoBanco.ficha(userInfo: avisoCorreoBancoDePrueba(), opciones: o, ahora: ahora) == nil)
    }

    @Test func unComercioConLlaves_saleTalCual() {
        #expect(FichaCorreoBanco.llenar("{comercio}, {monto} {x}", ["{comercio}": "{monto}", "{monto}": "S/ 1"]) == "{monto}, S/ 1 {x}")
    }

    @Test func lasOpciones_vanYVuelvenPorElAppGroup_ySeBorran() throws {
        let defaults = makeIsolatedDefaults(prefix: "correobanco")
        let o = try opciones()
        FichaCorreoBancoAlmacen.escribir(o, en: defaults)
        #expect(FichaCorreoBancoAlmacen.leer(en: defaults) == o)
        FichaCorreoBancoAlmacen.borrar(en: defaults)
        #expect(FichaCorreoBancoAlmacen.leer(en: defaults) == nil)
    }

    @Test func lasOpcionesDeLaApp_salenPorUso_ySinLasArchivadas() throws {
        let context = try makeTestContext()
        let rara = makeTestAccount(context: context, name: "PRUEBA-A", currencyCode: "PEN")
        let usada = makeTestAccount(context: context, name: "PRUEBA-Z", currencyCode: "USD")
        let archivada = makeTestAccount(context: context, name: "PRUEBA-Vieja", currencyCode: "PEN")
        archivada.isArchived = true
        let categoria = makeTestCategory(context: context, name: "PRUEBA-Gastos")
        let comida = makeTestSubcategory(context: context, name: "PRUEBA-Comida", category: categoria)
        _ = makeTestSubcategory(context: context, name: "PRUEBA-Agua", category: categoria)
        context.insert(TransactionItem(date: .now, amount: -10, currencyCode: "USD", note: "PRUEBA", subcategory: comida, account: usada))
        try context.save()
        let o = Avisos24AprobarFichas.opcionesDelCorreo(context: context)
        #expect(o.cuentas.map(\.opcion.nombre) == ["PRUEBA-Z", "PRUEBA-A"])
        #expect(o.cuentas.map(\.moneda) == ["USD", "PEN"])
        #expect(o.subcategorias.first?.nombre == "PRUEBA-Comida")
        #expect(rara.isArchived == false)
    }

    @Test func laCategoria_estaRegistrada_conAprobarYCambiar() throws {
        let categoria = try #require(Avisos24Categorias.todas().first { $0.identifier == "yala.avisos24.correoBanco" })
        #expect(categoria.actions.map(\.identifier) == [Avisos24Categorias.aprobar, Avisos24Categorias.cambiar])
        #expect(categoria.actions[0].options.contains(.authenticationRequired))
        let plist = try repoSource("YalaNotificacionAprobar/Info.plist")
        #expect(plist.contains("<string>yala.avisos24.correoBanco</string>"))
    }

    @Test func laVistaDelCorreo_noOfreceRecordar() throws {
        let ficha = try #require(FichaCorreoBanco.ficha(userInfo: avisoCorreoBancoDePrueba(), opciones: try opciones(), ahora: ahora))
        #expect(Avisos24AprobarBoton.lista(vista: .elegir, ficha: ficha).map(\.id)
            == [Avisos24AprobarBotones.aprobar, Avisos24AprobarBotones.cambiar])
    }

    /// Lo elegido en el aviso espera en la cola a que llegue el borrador, y entonces pasa a su clave.
    @Test func laDecisionDelAviso_pasaAlBorradorCuandoLlega() throws {
        let cola = [Avisos24AprobarDecision(clave: "mail:\(correoBancoIDDePrueba)", cuentaID: "c", subcategoriaID: "s", accion: .aprobar)]
        #expect(LiveActivities24Correo.traducir(cola, pendientes: []).allSatisfy { !$0.clave.hasPrefix("mail:") })
        let otra = [Avisos24AprobarDecision(clave: "B1", cuentaID: "c", subcategoriaID: "s", accion: .aprobar)]
        #expect(LiveActivities24Correo.traducir(otra, pendientes: []) == otra, "Sin nada del correo, la cola no cambia.")
    }
}
