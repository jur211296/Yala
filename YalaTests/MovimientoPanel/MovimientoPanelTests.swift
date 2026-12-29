//
//  MovimientoPanelTests.swift
//  YalaTests / MovimientoPanel
//
//  Las animaciones expresivas de 2.4 (YAL-29, opción C): abrir el Panel, cambiar de período y la píldora. Aquí se prueba
//  lo que decide; que se vea como debe se comprobó cuadro a cuadro en vídeo (parte del PR).
//

import CoreGraphics
import Foundation
import Testing

@testable import Yala

@Suite("Movimiento · cuándo hay movimiento")
struct MovimientoActivoTests {

    @Test func withReduceMotion_thereIsNone_evenWhenATestAsksForIt() {
        #expect(!Movimiento.activo(reduceMotion: true, enPruebasDeInterfaz: false, argumentos: []))
        #expect(!Movimiento.activo(
            reduceMotion: true, enPruebasDeInterfaz: true, argumentos: ["-uitest", "-uitest-movimiento"]))
    }

    @Test func forAPerson_itIsOn() {
        #expect(Movimiento.activo(reduceMotion: false, enPruebasDeInterfaz: false, argumentos: []))
    }

    /// Ninguna prueba de interfaz espera a un resorte, salvo la que lo pide.
    @Test func underUITests_itIsOff_unlessAsked() {
        #expect(!Movimiento.activo(reduceMotion: false, enPruebasDeInterfaz: true, argumentos: ["-uitest"]))
        #expect(Movimiento.activo(
            reduceMotion: false, enPruebasDeInterfaz: true, argumentos: ["-uitest", "-uitest-movimiento"]))
    }

    /// Una lista larga no hace esperar a su última fila.
    @Test func rowsStagger_withACeiling() {
        #expect(Movimiento.esperaDeFila(0) == 0)
        #expect(Movimiento.esperaDeFila(1) < Movimiento.esperaDeFila(2))
        #expect(Movimiento.esperaDeFila(40) == Movimiento.esperaDeFila(Movimiento.maximoDeFilasEscalonadas))
    }
}

@Suite("Movimiento · la cifra rueda dígito a dígito")
struct CifraEnRuedasTests {

    private func contenidos(_ a: String, _ b: String) -> [CifraEnRuedas.Contenido] {
        CifraEnRuedas.piezas(de: a, a: b).map(\.contenido)
    }

    @Test func sameLength_eachDigitGoesToItsNewValue_andTheCommaStays() {
        #expect(contenidos("2,588", "3,106") == [
            .digito(de: 2, a: 3), .signo(de: ",", a: ","), .digito(de: 5, a: 1), .digito(de: 8, a: 0),
            .digito(de: 8, a: 6),
        ])
    }

    /// Al crecer, las unidades siguen siendo las unidades: lo nuevo entra por la izquierda.
    @Test func growing_keepsTheUnits() {
        #expect(contenidos("477", "1,051") == [
            .digito(de: nil, a: 1), .signo(de: nil, a: ","), .digito(de: 4, a: 0), .digito(de: 7, a: 5),
            .digito(de: 7, a: 1),
        ])
    }

    @Test func shrinking_dropsTheLeft() {
        #expect(contenidos("16,574", "446") == [
            .digito(de: 1, a: nil), .digito(de: 6, a: nil), .signo(de: ",", a: nil),
            .digito(de: 5, a: 4), .digito(de: 7, a: 4), .digito(de: 4, a: 6),
        ])
    }

    /// El menos no es un dígito: no hay rueda entre «-» y «1».
    @Test func aSignAgainstADigit_isNotAWheel() {
        #expect(contenidos("-12", "134") == [.signo(de: "-", a: "1"), .digito(de: 1, a: 3), .digito(de: 2, a: 4)])
    }

    /// Cualquier formato de miles y de decimales, y cero mezcla: leer solo el lado nuevo da la cifra nueva.
    @Test(arguments: [("1.234", "98.765"), ("1 234", "12"), (",90", ",05"), ("0", "120,002"), ("-1,234", "56")])
    func theNewSide_readsAsTheNewFigure(_ viejo: String, _ nuevo: String) {
        func lado(_ cual: (CifraEnRuedas.Contenido) -> String) -> String {
            contenidos(viejo, nuevo).map(cual).joined()
        }
        #expect(lado {
            switch $0 {
            case let .digito(_, a): a.map(String.init) ?? ""
            case let .signo(_, a): a.map(String.init) ?? ""
            }
        } == nuevo)
        #expect(lado {
            switch $0 {
            case let .digito(de, _): de.map(String.init) ?? ""
            case let .signo(de, _): de.map(String.init) ?? ""
            }
        } == viejo)
    }

    /// Los millares arrancan primero, y cada puesto conserva su identidad contada desde la derecha.
    @Test func turnsGoLeftToRight_andPlacesCountFromTheRight() {
        let piezas = CifraEnRuedas.piezas(de: "99", a: "1,000")
        #expect(piezas.map(\.turno) == [0, 1, 2, 3, 4])
        #expect(piezas.map(\.id) == [5, 4, 3, 2, 1])
    }
}

@Suite("Movimiento · las filas no se cruzan al cambiar de período")
struct RelevoDeFilasTests {

    private struct Fila: Identifiable { let id: String }

    private func claves(_ ids: [String], movimiento: Bool) -> [FilaConPuesto<Fila>.Clave] {
        RelevoDeFilas.conPuesto(ids.map(Fila.init), movimiento: movimiento).map(\.id)
    }

    /// La condición de «ningún nombre se pisa»: una fila que sigue en pantalla de un período al otro está en el MISMO
    /// puesto. Si una clave sobreviviera en otro puesto, SwiftUI la haría viajar por encima de las demás.
    @Test func noRowThatSurvives_changesPlace() {
        let antes = claves(["alimentacion", "hogar", "ocio", "compras", "personal", "transporte"], movimiento: true)
        let despues = claves(["alimentacion", "hogar", "ocio", "vehiculo", "transporte", "compras"], movimiento: true)
        let siguen = Set(antes).intersection(despues)
        #expect(siguen.map(\.fila).sorted() == ["alimentacion", "hogar", "ocio"])
        for clave in siguen {
            #expect(antes.firstIndex(of: clave) == despues.firstIndex(of: clave))
        }
    }

    /// Sin movimiento la fila es la misma esté donde esté, como antes de este cambio.
    @Test func withoutMotion_identityIsTheRowAlone() {
        let antes = claves(["a", "b", "c"], movimiento: false)
        let despues = claves(["c", "a", "b"], movimiento: false)
        #expect(Set(antes) == Set(despues))
    }
}

@Suite("Movimiento · la cascada de abrir el Panel")
@MainActor
struct EntradaPanelTests {

    /// Lo primero que sale bajo el saldo no espera a nadie: contar los avisos que no están dejaba el hueco vacío.
    @Test func theFirstVisibleBlock_doesNotWait() {
        #expect(TurnosDeEntrada(hayAvisos: false, hayFinanzas: true).finanzas == 0)
        #expect(TurnosDeEntrada(hayAvisos: false, hayFinanzas: false).widgets == 0)
        #expect(TurnosDeEntrada(hayAvisos: true, hayFinanzas: true).avisos == 0)
    }

    @Test func eachVisibleBlock_goesAfterTheOneAbove() {
        let todo = TurnosDeEntrada(hayAvisos: true, hayFinanzas: true)
        #expect(todo.avisos == 0)
        #expect(todo.finanzas == 1)
        #expect(todo.widgets == 2)
        #expect(TurnosDeEntrada(hayAvisos: false, hayFinanzas: true).widgets == 1)
        #expect(TurnosDeEntrada(hayAvisos: true, hayFinanzas: false).widgets == 1)
    }

    /// Con la carga y el primer cálculo hechos, entra; volver a la pestaña no la repite.
    @Test func withTheFigures_itEnters_once() async {
        let entrada = EntradaPanel()
        await entrada.avanzar(.init(cargado: true, calculado: true))
        #expect(entrada.fase == .dentro)
        await entrada.avanzar(.init(cargado: true, calculado: true))
        #expect(entrada.fase == .dentro)
    }

    /// Sin cargar, el esqueleto sigue.
    @Test func beforeLoading_itStaysCovered() async {
        let entrada = EntradaPanel()
        await entrada.avanzar(.init(cargado: false, calculado: false))
        #expect(entrada.fase == .cubierto)
    }

    /// Un primer cálculo que no llega (muchos registros, o que falla) no deja el Panel tapado.
    @Test func aSlowFirstPass_doesNotKeepThePanelCovered() async {
        let entrada = EntradaPanel()
        await entrada.avanzar(.init(cargado: true, calculado: false))
        #expect(entrada.fase == .dentro)
    }

    /// Cortada mientras espera el cálculo, la siguiente la termina.
    @Test func aCancelledWait_isFinishedByTheNext() async {
        let entrada = EntradaPanel()
        let espera = Task { await entrada.avanzar(.init(cargado: true, calculado: false)) }
        espera.cancel()
        await espera.value
        #expect(entrada.fase == .cubierto)
        await entrada.avanzar(.init(cargado: true, calculado: true))
        #expect(entrada.fase == .dentro)
    }
}

@Suite("Movimiento · cambiar de período en Estadísticas")
struct RelevoDePeriodoTests {

    private func cifras(_ pasada: Duration?, movimiento: Bool = true, pendientes: Bool = true) -> RelevoDePeriodo.Cifras {
        RelevoDePeriodo.cifras(pendientes: pendientes, movimiento: movimiento, ultimaPasada: pasada)
    }

    @Test func aShortPass_keepsTheFiguresAsTheyAre() {
        #expect(cifras(.milliseconds(80)) == .conserva)
        #expect(cifras(.milliseconds(600)) == .conserva)
    }

    /// Con datos pesados la cifra de antes también se queda para rodar, pero atenuada: no pasa por la del rótulo nuevo.
    @Test func aLongPass_dimsThem_insteadOfTheSkeleton() {
        #expect(cifras(.milliseconds(601)) == .enEspera)
        #expect(cifras(.seconds(4)) == .enEspera)
        #expect(cifras(nil) == .enEspera)
    }

    /// Sin movimiento no ruedan: la de antes nunca se enseña como la del período nuevo.
    @Test func withoutMotion_theyAlwaysWaitDimmed() {
        #expect(cifras(.milliseconds(80), movimiento: false) == .enEspera)
    }

    @Test func withTheFiguresOfThePeriod_nothingWaits() {
        #expect(cifras(.seconds(4), pendientes: false) == .alDia)
        #expect(cifras(nil, movimiento: false, pendientes: false) == .alDia)
    }
}

@Suite("Movimiento · la píldora")
struct CapsulaDeSeleccionTests {
    private let carril = CGRect(x: 0, y: 0, width: 200, height: 30)

    @Test func atRest_itCoversItsOption() {
        let segunda = CapsulaDeSeleccion(puesto: 1, opciones: 2).marco(en: carril)
        #expect(segunda.minX == 100)
        #expect(segunda.width == 100)
        #expect(segunda.height == 30)
        let primera = CapsulaDeSeleccion(puesto: 0, opciones: 4).marco(en: carril)
        #expect(primera.width == 50)
    }

    /// El rebote se pasa de la última opción (o de la primera): la cápsula se encoge contra la pared, no se sale.
    @Test func bouncing_itStaysInsideTheTrack() {
        let alFinal = CapsulaDeSeleccion(puesto: 1.12, opciones: 2).marco(en: carril)
        #expect(alFinal.maxX == 200)
        #expect(alFinal.minX > 100)
        let alPrincipio = CapsulaDeSeleccion(puesto: -0.12, opciones: 2).marco(en: carril)
        #expect(alPrincipio.minX == 0)
        #expect(alPrincipio.maxX < 100)
    }
}

@Suite("Movimiento · cableado (source-scan)")
struct MovimientoCableadoTests {

    private static func codigo(_ relativo: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let texto = try String(contentsOf: raiz.appendingPathComponent(relativo), encoding: .utf8)
        return texto.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// Quien quita la tapa: sin esta tarea, con movimiento el Panel se queda en el esqueleto para siempre.
    @Test func thePanel_uncoversItself() throws {
        let panel = try Self.codigo("Yala/App/Views/Panel/PanelView.swift")
        #expect(panel.contains(".task(id: EntradaPanel.Momento(cargado: viewModel.isReady, calculado: viewModel.hasCalculatedPlanning))"))
        #expect(panel.contains("await entrada.avanzar("))
        #expect(panel.contains(".environment(entrada)"))
    }

    /// En Distribución, el cambio de período se calcula por tramos: de una vez congelaba la lista a mitad de su movimiento.
    @Test func distribution_calculatesInSteps_whenThePeriodChanges() throws {
        let vista = try Self.codigo("Yala/App/Views/Statistics/DetailContainerView.swift")
        #expect(vista.contains("if hasCalculatedOnce, !cambiaDePeriodoConMovimiento(inputs) {"))
        #expect(vista.contains("selectedTab == .categories && Movimiento.activo(reduceMotion: reduceMotion)"))
    }

    /// Las listas ordenadas por importe usan la clave con puesto y su transición.
    @Test(arguments: [
        ("Yala/App/Views/Statistics/CategoriesTabView.swift", 2),
        ("Yala/App/Views/Panel/TopCategoriesWidget.swift", 2),
    ])
    func rankedLists_relayTheirRows(_ fichero: String, _ listas: Int) throws {
        let codigo = try Self.codigo(fichero)
        #expect(codigo.components(separatedBy: "ForEach(RelevoDeFilas.conPuesto(").count - 1 == listas)
        #expect(codigo.components(separatedBy: ".transition(.relevoDeFila(puesto: fila.puesto").count - 1 == listas)
    }

    /// La dona se reconstruye con cada dato: interpolar sus sectores provocaba cierres.
    @Test func thePie_isStillRebuilt_notInterpolated() throws {
        let dona = try Self.codigo("Yala/App/Views/Panel/CategoriesPieWidget.swift")
        #expect(dona.contains(".id(dataHash)"))
        #expect(dona.contains(".animation(nil, value: dataHash)"))
    }

    /// Dos señales: la cifra grande espera a la vista en todas las páginas, Resumen incluido, y la franja de salud se tapa
    /// siempre: su nota es del período de antes y no rueda.
    @Test func theBigFigureAndTheHealthStrip_haveTheirOwnSignals() throws {
        let contenedor = try Self.codigo("Yala/App/Views/Statistics/DetailContainerView.swift")
        #expect(contenedor.contains(".environment(\\.statsHeroFiguresPending, figuresPending)"))
        #expect(contenedor.contains(".environment(\\.statsHeroCifras, RelevoDePeriodo.cifras("))
        #expect(!contenedor.contains("tab != .insights"))
        let franja = try Self.codigo("Yala/App/Views/Statistics/ResumenOpcionB/ResumenOpcionBViews.swift")
        #expect(franja.contains("@Environment(\\.statsHeroFiguresPending)"))
        #expect(!franja.contains("statsHeroCifras"))
    }
}
