//
//  Build7Lote3PresenciaMascotaTests.swift
//  YalaTests
//
//  Build 7 · lote 3 (card YAL-679): la Gota en la hoja «Tu salud financiera», dentro de un grupo y en el resumen con IA
//  de Tendencias y Distribución. Con la mascota apagada, lo de siempre.
//

import Foundation
import SwiftUI
import Testing

@testable import Yala

@MainActor
@Suite
struct Build7Lote3PresenciaMascotaTests {

    // MARK: - Qué dice en Estadísticas del grupo

    private func dice(_ categorias: [(nombre: String, porcentaje: Double)], hayGastos: Bool = true) -> MascotaDentroDeGrupo? {
        .enEstadisticas(categorias: categorias, sinCategoria: "Sin categoría", hayGastosEnElPeriodo: hayGastos)
    }

    @Test
    func enEstadisticas_diceLaCategoriaConMasGasto() {
        #expect(dice([("Transporte", 20), ("Restaurantes", 50), ("Hotel", 30)])
                == .categoriaTop(nombre: "Restaurantes", porcentaje: 50))
    }

    @Test
    func sinCategoria_noCuentaComoCategoria_aunqueSeaLaMayor() {
        #expect(dice([("Sin categoría", 70), ("Hotel", 30)]) == .categoriaTop(nombre: "Hotel", porcentaje: 30))
        #expect(dice([("Sin categoría", 100)]) == .sinCategorias)
    }

    @Test
    func sinGastos_loDiceSoloSiElPeriodoEstaVacioDeVerdad() {
        #expect(dice([], hayGastos: false) == .periodoSinGastos)
        // Nada en la divisa elegida, pero sí en otra: callar es mejor que decir algo falso.
        #expect(dice([], hayGastos: true) == nil)
    }

    // MARK: - Textos

    @Test
    func losTextos_estanEnLosDieciseisIdiomas_conSusHuecos() throws {
        let recursos = Self.raiz.appendingPathComponent("Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        let huecos = ["gastos": ["%d"], "pagos": ["%d"], "aldia": [], "categoria": ["%1$@", "%2$@"], "periodovacio": []]
        #expect(Set(huecos.keys) == Set(MascotaDentroDeGrupoText.claves))
        for idioma in idiomas {
            let url = recursos.appendingPathComponent("\(idioma)/MascotaDentroDeGrupo.strings")
            let tabla = try #require(NSDictionary(contentsOf: url) as? [String: String], "\(idioma) no tiene la tabla")
            #expect(tabla.count == huecos.count, "\(idioma)")
            for (clave, esperados) in huecos {
                let texto = try #require(tabla["mascotadentro.\(clave)"], "\(idioma) · \(clave)")
                #expect(texto.filter { $0 == "%" }.count == esperados.count, "\(idioma) · \(clave)")
                for hueco in esperados { #expect(texto.contains(hueco), "\(idioma) · \(clave)") }
            }
        }
    }

    @Test
    func laFrase_llevaSuCifra() {
        #expect(MascotaDentroDeGrupo.gastos(8).frase.contains("8"))
        #expect(MascotaDentroDeGrupo.pagosPendientes(2).frase.contains("2"))
        let top = MascotaDentroDeGrupo.categoriaTop(nombre: "Hotel", porcentaje: 45.4).frase
        #expect(top.contains("Hotel"))
        #expect(top.contains("45"))
    }

    // MARK: - Cableado (sin comentarios)

    @Test
    func dentroDelGrupo_laEnciendeSoloElDetalleDeGrupo() throws {
        let detalle = try codigo("Yala/App/Views/Groups/GroupDetailView.swift")
        #expect(detalle.components(separatedBy: "hablaMascota: true").count - 1 == 2, "Gastos y Estadísticas")
        #expect(detalle.contains("cuentasClarasGrupo: .init("), "Saldos")
        #expect(try codigo("Yala/App/Views/Groups/MascotaDentroDeGrupoView.swift").contains("muestraMascota(en: .grupos)"))
    }

    @Test
    func conElGrupoEnCero_oCuentasClaras_oLaOtraFrase() throws {
        let saldos = try codigo("Yala/App/Views/Groups/GroupBalancesView.swift")
        #expect(saldos.contains("} else if cuentasClarasGrupo != nil {"))
        #expect(saldos.components(separatedBy: "dice: .saldosAlDia").count - 1 == 1)
    }

    @Test
    func laHojaDeSalud_yElResumenConIA_conservanLaVistaDeSiempre() throws {
        #expect(SaludFinancieraDetalleView.sitio == .presupuestosHitos)
        let hoja = try codigo("Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleView.swift")
        #expect(hoja.components(separatedBy: "GotaConFrase(").count - 1 == 3)
        #expect(hoja.components(separatedBy: ".mascotaSinAnimar()").count - 1 == 2, "Solo saluda la de la cabecera")
        for ruta in ["Yala/App/Views/Statistics/TrendsTabView.swift", "Yala/App/Views/Statistics/CategoriesTabView.swift"] {
            let fuente = try codigo(ruta)
            #expect(fuente.contains("GotaConGlobo(sitio: InsightCard.sitio)"), "\(ruta)")
            #expect(fuente.contains("conGota: false)"), "\(ruta)")
        }
        #expect(try codigo("Yala/App/Views/Shared/GotaConGlobo.swift").contains("appPreferences.muestraMascota(en: sitio)"))
    }

    // MARK: - Ayudas

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func codigo(_ ruta: String) throws -> String {
        let texto = try String(contentsOf: Self.raiz.appendingPathComponent(ruta), encoding: .utf8)
        return texto.split(separator: "\n", omittingEmptySubsequences: false)
            .map { linea -> String in
                let l = String(linea)
                guard let r = l.range(of: "//") else { return l }
                return String(l[..<r.lowerBound])
            }
            .joined(separator: "\n")
    }
}
