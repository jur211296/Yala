//
//  Build7Lote1AyudaWidgetsYAjustesTests.swift
//  YalaTests
//
//  Comentarios de Jürgen sobre la build 7 de 2.4, lote 1 (card YAL-677): la vista previa de la ayuda de un widget mide lo
//  que mide el widget, la × de «Presupuestos para ti» pospone la propuesta, los asistentes llevan su logo real y
//  Estadísticas › Resumen ya no termina en «Ir a».
//

import Foundation
import SwiftUI
import Testing
import UIKit

@testable import Yala

@MainActor
@Suite(.serialized)
struct Build7Lote1AyudaWidgetsYAjustesTests {

    // MARK: - La caja de la vista previa

    /// Una hoja como la de la ayuda: algo arriba, la caja y algo debajo. Con el alto fijo de antes (280 en Tendencia) la
    /// suma no crecía y un widget de 292 pt pisaba a los dos vecinos.
    private func altoDeLaHoja(widget: CGFloat, ancho: CGFloat, isSmall: Bool = false) -> CGFloat {
        let vista = VStack(spacing: 0) {
            Color.red.frame(height: 40)
            WidgetInfoPreviewBox(isSmall: isSmall, availableWidth: ancho) {
                // Como los widgets del Panel: se estiran si se lo ofrecen, y su alto natural es el de su contenido.
                Color.blue.frame(height: widget).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            Color.red.frame(height: 40)
        }
        .frame(width: ancho)
        return UIHostingController(rootView: vista)
            .sizeThatFits(in: CGSize(width: ancho, height: UIView.layoutFittingExpandedSize.height)).height
    }

    @Test("la caja reserva el alto del widget: ni pisa lo de al lado ni deja hueco",
          arguments: [120, 192, 292, 404, 1_045] as [CGFloat], [335, 400] as [CGFloat])
    func caja_mideLoQueMideElWidget(widget: CGFloat, ancho: CGFloat) {
        #expect(abs(altoDeLaHoja(widget: widget, ancho: ancho) - (widget + 80)) < 1)
        #expect(abs(altoDeLaHoja(widget: widget, ancho: ancho, isSmall: true) - (widget + 80)) < 1)
    }

    @Test("«Necesidades» pequeño con «Sin clasificar» (cuatro filas) crece en su ayuda y también en el Panel (YAL-686)")
    func necesidadesPequeno_creceEnLaVistaPreviaYEnElPanel() {
        func alto(vistaPrevia: Bool) -> CGFloat {
            let widget = NeedTrendWidget(
                trendPoints: .previewSample, selectedNeeds: [], currencyCode: "PEN", size: .small, grouping: .day,
                interval: DetailPeriod.thisMonth.dateInterval(), onSelectNeed: { _ in })
                .environment(\.isWidgetPreviewMode, vistaPrevia)
                .environment(AppPreferences(defaults: makeIsolatedDefaults()))
                .frame(width: 187)
                .fixedSize(horizontal: false, vertical: true)
            return UIHostingController(rootView: widget)
                .sizeThatFits(in: CGSize(width: 187, height: UIView.layoutFittingExpandedSize.height)).height
        }
        #expect(alto(vistaPrevia: false) > WidgetSize.smallHeight)
        #expect(alto(vistaPrevia: true) > WidgetSize.smallHeight)
    }

    @Test("ningún widget vuelve a llevar una caja de alto fijo en su ayuda")
    func caja_sinAltoFijo() throws {
        let hoja = try Self.leer("Yala/App/Views/Panel/InfoSheets/WidgetInfoSheet.swift")
        #expect(hoja.contains("WidgetInfoPreviewBox(isSmall: shownSize == .small"))
        #expect(!hoja.contains(".frame(height:"))
        #expect(!hoja.contains(".clipped()"))
    }

    // MARK: - La × de «Presupuestos para ti»

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
        return c
    }()

    private static func fecha(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendario.date(from: DateComponents(year: y, month: m, day: d, hour: h)) ?? .distantPast
    }

    private func candidata(_ id: String) -> CandidataPresupuesto {
        CandidataPresupuesto(id: id, clase: .nuevo, nombre: "Supermercado", monto: 450, limiteActual: nil,
                             currencyCode: "PEN", totalesPorMes: [450])
    }

    @Test("la × pospone hasta el 1 del mes siguiente, también leída por otra instancia (la app reiniciada)")
    func descartar_hastaElMesSiguiente() {
        let d = makeIsolatedDefaults()
        let hoy = Self.fecha(2026, 12, 22)
        MascotaParaTiPropuesta.descartar(candidata("n-1"), pospuestas: SugerenciasPospuestas(defaults: d), now: hoy,
                                         calendar: Self.calendario)
        let trasReiniciar = SugerenciasPospuestas(defaults: d)
        #expect(trasReiniciar.estaPospuesta("n-1", now: hoy))
        #expect(trasReiniciar.estaPospuesta("n-1", now: Self.fecha(2026, 12, 31, 23)))
        #expect(!trasReiniciar.estaPospuesta("n-1", now: Self.fecha(2027, 1, 1, 0)))
        #expect(!trasReiniciar.estaPospuesta("n-2", now: hoy), "Descartar una no descarta las demás")
    }

    @Test("lo descartado deja de valer en la memoria de la tarjeta, aunque los datos no hayan cambiado")
    func descartar_vaciaLaMemoriaDeLaTarjeta() {
        let pospuestas = SugerenciasPospuestas(defaults: makeIsolatedDefaults())
        let c = candidata("n-1")
        MascotaParaTiPropuesta.guardar(c, dataVersion: -7)
        #expect(MascotaParaTiPropuesta.guardada(dataVersion: -7, pospuestas: pospuestas)?.propuesta == c)
        MascotaParaTiPropuesta.descartar(c, pospuestas: pospuestas)
        #expect(MascotaParaTiPropuesta.guardada(dataVersion: -7, pospuestas: pospuestas) == nil)
        // «Nada que proponer» sí se guarda: no vuelve a leer meses de movimientos en cada aparición.
        MascotaParaTiPropuesta.guardar(nil, dataVersion: -7)
        #expect(MascotaParaTiPropuesta.guardada(dataVersion: -7, pospuestas: pospuestas) != nil)
        MascotaParaTiPropuesta.guardar(nil, dataVersion: .min)
    }

    @Test("la × tiene nombre en los 16 idiomas", arguments: [
        "de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl", "pt", "pt-BR", "pt-PT",
        "zh-Hans",
    ])
    func descartar_tieneNombre(idioma: String) throws {
        let tabla = try Self.leer("Yala/Resources/\(idioma).lproj/PresupuestosIAAvisos.strings")
        #expect(tabla.contains("\"presupuestosIA.paraTi.descartar\" = \""))
    }

    // MARK: - Los logos de los asistentes

    @Test("Claude, ChatGPT y Grok llevan su logo, que existe y se tiñe; los demás siguen con su símbolo")
    func logos() throws {
        #expect(IntegracionKind.allCases.filter { $0.logo != nil } == [.claude, .chatgpt, .grok])
        for nombre in IntegracionKind.allCases.compactMap(\.logo) {
            let imagen = try #require(UIImage(named: nombre), "Falta \(nombre) en Assets.xcassets")
            #expect(imagen.renderingMode == .alwaysTemplate, "\(nombre) no se teñiría en claro y oscuro")
            #expect(imagen.size.width == imagen.size.height)
        }
    }

    // MARK: - Sin «Ir a»

    @Test("Estadísticas › Resumen ya no monta la fila «Ir a»")
    func resumen_sinIrA() throws {
        for ruta in ["Yala/App/Views/Statistics/InsightsTabView.swift",
                     "Yala/App/Views/Statistics/ResumenOpcionB/ResumenOpcionBViews.swift"] {
            let fuente = try Self.leer(ruta)
            #expect(!fuente.contains("ResumenIrA"), "\(ruta)")
            #expect(!fuente.contains("insights_goto_"), "\(ruta)")
        }
    }

    private static func leer(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }
}
