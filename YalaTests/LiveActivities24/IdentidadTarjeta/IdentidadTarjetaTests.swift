//
//  IdentidadTarjetaTests.swift
//  YalaTests
//
//  La tarjeta viva con la identidad de Yala (propuesta B «Tarjeta índigo», card YAL-421): el logo escrito y el icono
//  de Yala viven en el catálogo del WIDGET, que es otro bundle, y son copias exactas de los de la app. `YalaTests` no
//  compila `YalaWidgets`, así que la red es leer los ficheros: un `Image("…")` sin su imageset en el catálogo del
//  widget no falla al compilar, pinta un hueco en la pantalla bloqueada.
//
//  El contraste del fondo índigo lo fija `WidgetDesignSystemParityTests`.
//

import Foundation
import Testing

struct IdentidadTarjetaTests {

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static let catalogoApp = raiz.appending(path: "Yala/Resources/Assets.xcassets")
    private static let catalogoWidget = raiz.appending(path: "YalaWidgets/Assets.xcassets")
    private static let tarjetas = raiz.appending(path: "YalaWidgets/LiveActivities24/LiveActivities24Tarjetas.swift")

    /// El código sin comentarios: un `Image("…")` citado en un comentario no cuenta.
    private static func codigo(_ url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") && !$0.trimmingCharacters(in: .whitespaces).hasPrefix("///") }
            .joined(separator: "\n")
    }

    @Test(arguments: ["YalaLogo", "YalaIconBranded"])
    func elImagesetDelWidgetEsCopiaExactaDelDeLaApp(nombre: String) throws {
        let app = Self.catalogoApp.appending(path: "\(nombre).imageset")
        let widget = Self.catalogoWidget.appending(path: "\(nombre).imageset")
        let ficheros = try FileManager.default.contentsOfDirectory(atPath: app.path()).sorted()
        #expect(!ficheros.isEmpty, "El imageset \(nombre) de la app está vacío: el test no mira nada.")
        #expect(try FileManager.default.contentsOfDirectory(atPath: widget.path()).sorted() == ficheros,
                "El imageset \(nombre) del widget no tiene los mismos ficheros que el de la app.")
        for fichero in ficheros {
            let deLaApp = try Data(contentsOf: app.appending(path: fichero))
            let delWidget = try Data(contentsOf: widget.appending(path: fichero))
            #expect(deLaApp == delWidget, "\(nombre).imageset/\(fichero) del widget no es el de la app.")
        }
    }

    /// El logo es vectorial: sin `preserves-vector-representation` se rasteriza al tamaño del SVG (120×40) y se ve
    /// borroso al escalarlo en la isla expandida.
    @Test func elLogoDelWidgetSigueSiendoVectorial() throws {
        let contents = try Data(contentsOf: Self.catalogoWidget.appending(path: "YalaLogo.imageset/Contents.json"))
        let json = try #require(try JSONSerialization.jsonObject(with: contents) as? [String: Any])
        let propiedades = try #require(json["properties"] as? [String: Any])
        #expect(propiedades["preserves-vector-representation"] as? Bool == true)
    }

    /// Cada imagen con nombre que pinta la tarjeta existe en el catálogo del widget.
    @Test func cadaImagenDeLaTarjetaEstaEnElCatalogoDelWidget() throws {
        let codigo = try Self.codigo(Self.tarjetas)
        let nombres = Set(codigo.matches(of: /Image\("([^"]+)"\)/).map { String($0.1) })
        #expect(nombres == ["YalaLogo", "YalaIconBranded"], "La tarjeta pinta \(nombres.sorted()).")
        for nombre in nombres {
            let imageset = Self.catalogoWidget.appending(path: "\(nombre).imageset/Contents.json")
            #expect(FileManager.default.fileExists(atPath: imageset.path()), "Falta \(nombre).imageset en el widget.")
        }
    }

    /// La cara de la tarjeta: el degradado índigo en la pantalla bloqueada, el texto en blanco, el logo en la isla
    /// compacta y expandida, el icono en la mínima y el borde de la isla en índigo. Lo de la maqueta B, pieza a pieza.
    @Test func laTarjetaLlevaLaCaraIndigoDeYala() throws {
        let codigo = try Self.codigo(Self.tarjetas)
        let pantalla = try #require(codigo.range(of: "struct TarjetaVivaPantalla"))
        let isla = try #require(codigo.range(of: "enum TarjetaVivaIsla"))
        let finPantalla = codigo.range(of: "\nstruct ", range: pantalla.upperBound..<codigo.endIndex)?.lowerBound ?? codigo.endIndex
        let deLaPantalla = String(codigo[pantalla.lowerBound..<finPantalla])
        let deLaIsla = String(codigo[isla.lowerBound...])

        #expect(deLaPantalla.contains("WidgetColors.tarjetaVivaArriba"))
        #expect(deLaPantalla.contains("WidgetColors.tarjetaVivaAbajo"))
        #expect(deLaPantalla.contains(".foregroundStyle(.white)"))
        #expect(deLaPantalla.contains(".activityBackgroundTint(WidgetColors.tarjetaVivaAbajo)"))

        let compacta = try #require(deLaIsla.range(of: "compactLeading:"))
        let trasera = try #require(deLaIsla.range(of: "compactTrailing:"))
        let minima = try #require(deLaIsla.range(of: "minimal:"))
        #expect(deLaIsla[compacta.upperBound..<trasera.lowerBound].contains("TarjetaVivaLogo("))
        #expect(deLaIsla[minima.upperBound...].contains("TarjetaVivaIconoYala("))
        #expect(deLaIsla[..<compacta.lowerBound].contains("TarjetaVivaLogo("), "La isla expandida no lleva el logo.")
        #expect(deLaIsla.contains(".keylineTint(WidgetColors.primary)"))
    }
}
