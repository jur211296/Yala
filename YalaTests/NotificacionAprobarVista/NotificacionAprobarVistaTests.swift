//
//  NotificacionAprobarVistaTests.swift
//  YalaTests
//
//  YAL-465: la vista ampliada del aviso del pago automático salía como un recuadro vacío. Aquí se fija que la extensión
//  construida puede arrancar y que, llegue lo que llegue en el aviso, siempre hay algo que enseñar.
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct NotificacionAprobarVistaTests {

    nonisolated private static let titulo = "PRUEBA-Claro · S/ 114.80 listo para aprobar"
    nonisolated private static let cuerpo = "Pago automático de hoy · PRUEBA-BCP Crédito · Telefonía y comunicaciones"

    /// El `userInfo` como lo arma `Avisos24PagoAutomatico.avisar`, con la ficha que escribe la app.
    private static func userInfo(_ ficha: String?) -> [AnyHashable: Any] {
        var info: [AnyHashable: Any] = [NotificacionesQueSeLimpian.claveDraftID: "PRUEBA-clave",
                                        "deepLink": Avisos24PagoAutomaticoLogica.enlace(clave: "PRUEBA-clave")]
        info[Avisos24AprobarFicha.claveUserInfo] = ficha
        return info
    }

    private static func ficha() -> Avisos24AprobarFicha {
        func opcion(_ id: String) -> Avisos24AprobarOpcion {
            .init(id: id, nombre: "PRUEBA-\(id)", icono: "creditcard", rellenoHex: "#3366CC", etiquetaVoz: id)
        }
        return Avisos24AprobarFicha(
            clave: "PRUEBA-clave", estado: .listo, monto: "S/ 114.80", cuentas: [opcion("c1"), opcion("c2")],
            subcategorias: [opcion("s1")], cuentaSugerida: "c1", subcategoriaSugerida: "s1",
            textos: Avisos24AprobarFichas.textos(comercio: "PRUEBA-Claro", monto: "S/ 114.80", motivo: "", ahora: .now))
    }

    private static func contenido(_ ficha: String?, titulo: String = titulo,
                                  cuerpo: String = cuerpo) -> Avisos24AprobarContenido {
        Avisos24AprobarContenido.de(userInfo: userInfo(ficha), titulo: titulo, cuerpo: cuerpo)
    }

    private static var elTexto: Avisos24AprobarContenido { .texto(titulo: titulo, cuerpo: cuerpo) }

    // MARK: - La extensión construida

    /// La causa: sin `UserNotificationsUI` enlazado, iOS no encuentra la clase con la que abre la extensión y la cierra
    /// antes de dibujar. Se mira el binario que va dentro de la app, no el proyecto.
    @Test func laExtensionConstruidaEnlazaUserNotificationsUI() throws {
        let plugins = try #require(Bundle.main.builtInPlugInsURL)
        let appex = plugins.appendingPathComponent("YalaNotificacionAprobar.appex")
        // En Debug el código vive en `….debug.dylib`; en Release, en el propio ejecutable.
        let binarios = try FileManager.default.contentsOfDirectory(at: appex, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "dylib" || $0.lastPathComponent == "YalaNotificacionAprobar" }
        #expect(!binarios.isEmpty)
        let ruta = Data("/UserNotificationsUI.framework/UserNotificationsUI".utf8)
        let enlazan = try binarios.filter { try Data(contentsOf: $0).range(of: ruta) != nil }
        #expect(!enlazan.isEmpty, "La vista ampliada saldría como un recuadro vacío.")
    }

    // MARK: - El aviso entero

    @Test func conTodasLasClaves_ensenaElPagoConLoSugeridoElegido() {
        let original = Self.ficha()
        guard case .ficha(let leida) = Self.contenido(original.comoTexto()) else {
            Issue.record("La ficha entera no se leyó.")
            return
        }
        #expect(leida == original)
        let modelo = Avisos24AprobarModelo(ficha: leida, resueltos: [])
        #expect(modelo.vista == .elegir)
        #expect(modelo.cuentaID == "c1")
        #expect(modelo.subcategoriaID == "s1")
        #expect(modelo.botones.map(\.id) == [Avisos24AprobarBotones.aprobar, Avisos24AprobarBotones.recordar,
                                            Avisos24AprobarBotones.cambiar])
    }

    /// Un borrador sin cuenta ni categoría sugeridas no lleva esas claves, y sigue siendo una ficha válida.
    @Test func sinSugerencias_sigueEnsenandoElPago() {
        var ficha = Self.ficha()
        ficha.cuentaSugerida = nil
        ficha.subcategoriaSugerida = nil
        #expect(Self.contenido(ficha.comoTexto()) == .ficha(ficha))
    }

    // MARK: - El aviso a medias

    @Test func sinFicha_ensenaElTextoDelAviso() {
        #expect(Self.contenido(nil) == Self.elTexto)
    }

    @Test(arguments: ["", "{}", "no es json", "[]"])
    func fichaRota_ensenaElTextoDelAviso(_ rota: String) {
        #expect(Self.contenido(rota) == Self.elTexto)
    }

    /// Quita cada clave obligatoria, una a una, de la ficha y de sus textos.
    @Test func fichaALaQueLeFaltaCualquierClave_ensenaElTextoDelAviso() throws {
        let texto = try #require(Self.ficha().comoTexto())
        let entera = try #require(try JSONSerialization.jsonObject(with: Data(texto.utf8)) as? [String: Any])
        let textos = try #require(entera["textos"] as? [String: Any])
        func sinLeer(_ objeto: [String: Any]) throws -> Avisos24AprobarContenido {
            Self.contenido(String(decoding: try JSONSerialization.data(withJSONObject: objeto), as: UTF8.self))
        }
        for clave in entera.keys where !["cuentaSugerida", "subcategoriaSugerida"].contains(clave) {
            var sin = entera
            sin[clave] = nil
            #expect(try sinLeer(sin) == Self.elTexto, "Sin «\(clave)»")
        }
        for clave in textos.keys {
            var sinTexto = textos
            sinTexto[clave] = nil
            var sin = entera
            sin["textos"] = sinTexto
            #expect(try sinLeer(sin) == Self.elTexto, "Sin «textos.\(clave)»")
        }
    }

    @Test func fichaSinMonto_ensenaElTextoDelAviso() {
        var ficha = Self.ficha()
        ficha.monto = ""
        #expect(Self.contenido(ficha.comoTexto()) == Self.elTexto)
    }

    @Test func sinFichaNiTexto_nuncaQuedaVacio() {
        #expect(Self.contenido(nil, titulo: "", cuerpo: "") == .texto(titulo: "Yala", cuerpo: ""))
    }
}
