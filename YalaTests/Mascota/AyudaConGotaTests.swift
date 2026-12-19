//
//  AyudaConGotaTests.swift
//  YalaTests
//
//  Pieza 2 de 4 de la revisión profunda de la mascota (card YAL-621, opción 3A): vuelven los «?» y la Gota explica
//  dentro de la ayuda que abren.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite
struct AyudaConGotaTests {

    // MARK: - El botón vuelve a ser el «?»

    @Test
    func elBotonDeAyuda_yaNoPintaLaGota_conLaMascotaEncendida() throws {
        #expect(AyudaConGota.etiquetaLlevaGota == false)
        let fuente = try Self.leer("Yala/App/DesignSystem/Mascota/MascotaInfoCirculo.swift")
        let etiqueta = try #require(Self.cuerpo(de: "struct InfoAyudaEtiqueta", en: fuente))
        // La etiqueta ya no consulta la mascota: el «?» sale igual encendida o apagada.
        #expect(!etiqueta.contains("muestraMascota"))
        #expect(etiqueta.contains("WidgetHelpCircleLabel()"))
    }

    @Test
    func elInfoDeCadaPantalla_vuelveAlDeHoy_conLaMascotaEncendida() throws {
        let fuente = try Self.leer("Yala/App/Views/Mascota/InfoConMascota.swift")
        #expect(!fuente.contains("muestraMascota"))
        #expect(fuente.contains("AyudaConGota.etiquetaLlevaGota"))
    }

    // MARK: - La Gota habla dentro de la ayuda

    @Test
    func laAyudaLlevaLaGota_soloConLaMascotaEncendida() {
        #expect(AyudaConGota.ayudaLlevaGota(muestraMascota: true))
        #expect(!AyudaConGota.ayudaLlevaGota(muestraMascota: false))
    }

    @Test(arguments: [
        "Yala/App/Views/Panel/InfoSheets/WidgetInfoSheet.swift",
        "Yala/App/Views/Panel/InfoSheets/PanelSaldoInfoSheet.swift",
    ])
    func cadaHojaDeAyuda_empiezaConLaGotaQueHabla_soloConLaMascota(ruta: String) throws {
        let fuente = try Self.leer(ruta)
        let puerta = try #require(fuente.range(of: "AyudaConGota.ayudaLlevaGota(muestraMascota: appPreferences.muestraMascota(en: .ayuda))"),
                                  "\(ruta): la Gota tiene que ir detrás de la puerta de la mascota")
        let tras = fuente[puerta.upperBound...].prefix(200)
        #expect(tras.contains("GotaQueHabla(sitio: .ayuda"), "\(ruta)")
        #expect(fuente.components(separatedBy: "GotaQueHabla(").count == 2, "\(ruta): una sola Gota que habla")
    }

    @Test(arguments: [
        "Yala/App/Views/Shared/InfoHintButton.swift",
        "Yala/App/Views/Inbox/BandejaEncabezado/BandejaTituloConInfo.swift",
    ])
    func losGlobosDeAyuda_piden_laGota_soloConLaMascota(ruta: String) throws {
        let fuente = try Self.leer(ruta)
        #expect(fuente.contains("InfoAyudaEtiqueta()"), "\(ruta): el botón es el «?» compartido")
        #expect(fuente.contains("conMascota: appPreferences.muestraMascota(en: .ayuda)"), "\(ruta)")
    }

    @Test
    func elGlobo_conMascota_esLaGotaQueHabla_quieta_ySinTocarSuAncho() throws {
        let fuente = try Self.leer("Yala/App/Views/Shared/HintPopoverContent.swift")
        #expect(fuente.contains("GotaQueHabla(sitio: .ayuda, dice: AyudaConGota.globo(message))"))
        #expect(fuente.contains(".mascotaSinAnimar()"))
        #expect(fuente.contains(".frame(width: 280, alignment: .leading)"))
        // Sin la mascota, el símbolo de siempre y ninguna Gota suelta.
        #expect(!fuente.contains("MascotaGota("))
    }

    // MARK: - Lo que dice

    @Test
    func laAyudaDelSaldo_diceLaFraseDeLaMaqueta_conSaldoYDineroEnNegrita() {
        let partes = AyudaConGota.partes("Te explico la diferencia entre %1$@ y %2$@ con un ejemplo.",
                                         destacados: ["tu saldo", "tu dinero"])
        #expect(partes == [.texto("Te explico la diferencia entre "), .destacado("tu saldo"), .texto(" y "),
                           .destacado("tu dinero"), .texto(" con un ejemplo.")])
        #expect(GotaQueHablaLogic.texto(partes, ocultarMontos: true)
                == "Te explico la diferencia entre tu saldo y tu dinero con un ejemplo.")
    }

    @Test
    func losHuecos_siguenElOrdenDeCadaIdioma() {
        // Japonés: el orden de la frase cambia, pero cada hueco lleva su destacado.
        let partes = AyudaConGota.partes("%2$@より%1$@", destacados: ["A", "B"])
        #expect(partes == [.destacado("B"), .texto("より"), .destacado("A")])
        // Un %@ suelto toma el primero; un % sin hueco se queda como texto.
        #expect(AyudaConGota.partes("Va al 90 % en %@.", destacados: ["Comidas"])
                == [.texto("Va al 90 % en "), .destacado("Comidas"), .texto(".")])
    }

    @Test
    func laAyudaDeUnWidget_nombraElWidgetEnNegrita_yNoLlevaCifras() {
        let dice = AyudaConGota.widget("Tendencias")
        #expect(dice.estado == .ayuda)
        #expect(dice.partes.contains(.destacado("Tendencias")))
        // «Ocultar montos»: nada de lo que dice la Gota en una ayuda es una cifra.
        #expect(!dice.partes.contains { if case .cifra = $0 { return true } else { return false } })
        #expect(!AyudaConGota.saldo.partes.contains { if case .cifra = $0 { return true } else { return false } })
    }

    @Test
    func voiceOver_leeYalaIA_yElMensajeDelGlobo() {
        let hablado = GotaQueHablaLogic.hablado(AyudaConGota.globo("Aquí llega lo que Yala apuntó por ti."),
                                                conMascota: true, ocultarMontos: false)
        #expect(hablado.hasPrefix(MascotaText.nombre))
        #expect(hablado.contains("Aquí llega lo que Yala apuntó por ti."))
    }

    @Test
    func losTextosDeLaAyuda_estanEnLosDieciseisIdiomas_conSusHuecos() throws {
        let recursos = URL(fileURLWithPath: Self.ruta("Yala/Resources"))
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let tabla = recursos.appendingPathComponent(idioma).appendingPathComponent("Mascota.strings")
            let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String], "\(idioma)")
            let saldo = try #require(datos["mascota.ayuda.saldo"], "\(idioma) sin la ayuda del saldo")
            #expect(saldo.contains("%1$@") && saldo.contains("%2$@"), "\(idioma)")
            #expect(!(datos["mascota.ayuda.saldo.tuSaldo"] ?? "").isEmpty, "\(idioma)")
            #expect(!(datos["mascota.ayuda.saldo.tuDinero"] ?? "").isEmpty, "\(idioma)")
            #expect((datos["mascota.ayuda.widget"] ?? "").contains("%@"), "\(idioma)")
        }
    }

    // MARK: - Ayudas

    private static func leer(_ relativa: String) throws -> String {
        try String(contentsOfFile: ruta(relativa), encoding: .utf8)
    }

    /// El texto entre la declaración y la llave que la cierra.
    private static func cuerpo(de declaracion: String, en fuente: String) -> Substring? {
        guard let inicio = fuente.range(of: declaracion) else { return nil }
        var profundidad = 0
        var empezado = false
        var indice = inicio.upperBound
        while indice < fuente.endIndex {
            let c = fuente[indice]
            if c == "{" { profundidad += 1; empezado = true }
            if c == "}" { profundidad -= 1 }
            if empezado && profundidad == 0 { return fuente[inicio.lowerBound...indice] }
            indice = fuente.index(after: indice)
        }
        return nil
    }

    private static func ruta(_ relativa: String) -> String {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent(relativa).path
    }
}
