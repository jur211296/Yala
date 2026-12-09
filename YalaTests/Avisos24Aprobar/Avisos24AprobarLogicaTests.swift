//
//  Avisos24AprobarLogicaTests.swift
//  YalaTests
//
//  Notificaciones 2.4, parte 2: la lógica de la vista ampliada del aviso del pago automático. Qué chips salen, qué
//  enseña al abrirse, cuándo deja aprobar, qué botones pone el sistema debajo y qué hace la cola con lo elegido.
//

import Foundation
import Testing
@testable import Yala

struct Avisos24AprobarLogicaTests {

    private static let ahora = Date(timeIntervalSinceReferenceDate: 820_000_000)

    private static func textos() -> Avisos24AprobarTextos {
        Avisos24AprobarTextos(
            encabezado: "Pago automático", comercioYFecha: "Netflix · hoy, miércoles 9", cuenta: "Cuenta",
            subcategoria: "Categoría", otra: "Otra…", voOtraCuenta: "Otra cuenta", voOtraSubcategoria: "Otra categoría",
            voSeleccionada: "seleccionada", aprobar: "Aprobar S/ 44.90", recordar: "Recordar en 1 hora",
            cambiarEnYala: "Cambiar en Yala", completarEnYala: "Completar en Yala",
            abrirParaTerminar: "Abrir Yala para terminar", abrirYala: "Abrir Yala", motivo: "",
            noGuardadoTitulo: "No se pudo guardar", noGuardadoDetalle: "Netflix sigue en tu Bandeja",
            resueltoTitulo: "Ya está resuelto", resueltoDetalle: "Netflix ya no espera")
    }

    private static func opcion(_ id: String) -> Avisos24AprobarOpcion {
        Avisos24AprobarOpcion(id: id, nombre: "PRUEBA-\(id)", icono: "creditcard", rellenoHex: "#3366CC",
                              etiquetaVoz: "Cuenta, PRUEBA-\(id)")
    }

    static func ficha(_ estado: Avisos24AprobarEstado = .listo, cuenta: String? = "c1",
                      sub: String? = "s1") -> Avisos24AprobarFicha {
        Avisos24AprobarFicha(clave: "PRUEBA-clave", estado: estado, monto: "S/ 44.90",
                             cuentas: [opcion("c1"), opcion("c2")], subcategorias: [opcion("s1"), opcion("s2")],
                             cuentaSugerida: cuenta, subcategoriaSugerida: sub, textos: textos())
    }

    private static func decision(_ clave: String, creada: Date = ahora,
                                 accion: Avisos24AprobarDecision.Accion = .aprobar) -> Avisos24AprobarDecision {
        Avisos24AprobarDecision(clave: clave, cuentaID: "c1", subcategoriaID: "s1", accion: accion, creada: creada)
    }

    // MARK: - Chips

    @Test func chips_sonLasTresMasUsadas() {
        #expect(Avisos24AprobarLogica.chips(masUsadas: ["a", "b", "c", "d"], sugerida: "b") == ["a", "b", "c"])
    }

    /// Lo sugerido siempre sale, primero, aunque no esté entre las más usadas: es lo que viene elegido.
    @Test func chips_laSugeridaQueNoEstaEntraPrimeraYEchaALaUltima() {
        #expect(Avisos24AprobarLogica.chips(masUsadas: ["a", "b", "c"], sugerida: "z") == ["z", "a", "b"])
    }

    @Test func chips_sinSugeridaNiUsadas_quedaVacio() {
        #expect(Avisos24AprobarLogica.chips(masUsadas: [String](), sugerida: nil).isEmpty)
    }

    // MARK: - Lo que enseña al abrirse

    @Test func vistaInicial_segunElEstadoDeLaFicha() {
        #expect(Avisos24AprobarLogica.vistaInicial(ficha: Self.ficha(.listo), resueltos: []) == .elegir)
        #expect(Avisos24AprobarLogica.vistaInicial(ficha: Self.ficha(.incompleto), resueltos: []) == .incompleto)
        #expect(Avisos24AprobarLogica.vistaInicial(ficha: Self.ficha(.noGuardado), resueltos: []) == .noGuardado)
    }

    /// Un borrador que la app ya resolvió manda sobre lo que diga la ficha: nada de botones que ya no hacen nada.
    @Test func vistaInicial_resueltoGanaATodo() {
        for estado: Avisos24AprobarEstado in [.listo, .incompleto, .noGuardado] {
            #expect(Avisos24AprobarLogica.vistaInicial(ficha: Self.ficha(estado), resueltos: ["PRUEBA-clave"]) == .resuelto)
        }
        #expect(Avisos24AprobarLogica.vistaInicial(ficha: Self.ficha(.listo), resueltos: ["otra"]) == .elegir)
    }

    // MARK: - Cuándo deja aprobar

    @Test func puedeAprobar_soloConCuentaYCategoriaEnUnBorradorListo() {
        #expect(Avisos24AprobarLogica.puedeAprobar(vista: .elegir, cuentaID: "c", subcategoriaID: "s"))
        #expect(!Avisos24AprobarLogica.puedeAprobar(vista: .elegir, cuentaID: nil, subcategoriaID: "s"))
        #expect(!Avisos24AprobarLogica.puedeAprobar(vista: .elegir, cuentaID: "c", subcategoriaID: nil))
        for vista: Avisos24AprobarLogica.Vista in [.incompleto, .noGuardado, .resuelto] {
            #expect(!Avisos24AprobarLogica.puedeAprobar(vista: vista, cuentaID: "c", subcategoriaID: "s"))
        }
    }

    // MARK: - Los botones del sistema

    @Test func botones_listo_aprobarConFaceIDRecordarYCambiar() {
        let botones = Avisos24AprobarBoton.lista(vista: .elegir, ficha: Self.ficha())
        #expect(botones.map(\.id) == [Avisos24AprobarBotones.aprobar, Avisos24AprobarBotones.recordar,
                                      Avisos24AprobarBotones.cambiar])
        #expect(botones.map(\.tipo) == [.autenticado, .enSegundoPlano, .abreYala])
        #expect(botones.first?.titulo == "Aprobar S/ 44.90")
    }

    /// Un borrador sin cuenta o sin categoría NO ofrece «Aprobar»: solo completarlo en Yala.
    @Test func botones_incompleto_noOfreceAprobar() {
        let botones = Avisos24AprobarBoton.lista(vista: .incompleto, ficha: Self.ficha(.incompleto))
        #expect(botones.map(\.id) == [Avisos24AprobarBotones.completar])
        #expect(botones.allSatisfy { $0.tipo == .abreYala })
    }

    @Test func botones_noGuardadoYResuelto_soloAbrenYala() {
        #expect(Avisos24AprobarBoton.lista(vista: .noGuardado, ficha: Self.ficha()).map(\.id)
                == [Avisos24AprobarBotones.abrirParaTerminar])
        #expect(Avisos24AprobarBoton.lista(vista: .resuelto, ficha: Self.ficha()).map(\.id)
                == [Avisos24AprobarBotones.abrirYala])
    }

    @Test func accion_aprobarSoloSiSePuede() {
        let id = Avisos24AprobarBotones.aprobar
        #expect(Avisos24AprobarBoton.accion(paraBoton: id, vista: .elegir, puedeAprobar: true) == .aprobar)
        #expect(Avisos24AprobarBoton.accion(paraBoton: id, vista: .elegir, puedeAprobar: false) == nil)
        #expect(Avisos24AprobarBoton.accion(paraBoton: id, vista: .resuelto, puedeAprobar: true) == nil)
        #expect(Avisos24AprobarBoton.accion(paraBoton: Avisos24AprobarBotones.cambiar, vista: .elegir,
                                            puedeAprobar: true) == .abrir)
        #expect(Avisos24AprobarBoton.accion(paraBoton: Avisos24AprobarBotones.recordar, vista: .elegir,
                                            puedeAprobar: true) == nil)
    }

    // MARK: - La cola

    @Test func encolar_unaDecisionPorBorrador_laUltimaManda() {
        let primera = Self.decision("A")
        let otra = Self.decision("B")
        var segunda = Self.decision("A")
        segunda.cuentaID = "c2"
        let cola = Avisos24AprobarLogica.encolar(segunda, en: [primera, otra])
        #expect(cola.map(\.clave) == ["B", "A"])
        #expect(cola.last?.cuentaID == "c2")
    }

    /// Lo de un borrador que ya no está pendiente se descarta y queda resuelto; lo caducado se descarta sin más.
    @Test func plan_separaLoQueSeAplicaDeLoQueSeDescarta() {
        let vigente = Self.decision("vivo")
        let deResuelto = Self.decision("aprobado")
        let caducada = Self.decision("viejo", creada: Self.ahora.addingTimeInterval(-8 * 24 * 3600))
        let plan = Avisos24AprobarLogica.plan(cola: [vigente, deResuelto, caducada],
                                              pendientes: ["vivo", "viejo"], ahora: Self.ahora)
        #expect(plan.aplicar.map(\.clave) == ["vivo"])
        #expect(Set(plan.descartar.map(\.clave)) == ["aprobado", "viejo"])
        #expect(plan.resueltos == ["aprobado"])
    }

    @Test func recordar_sinRepetirYConTope() {
        let muchos = (0..<60).map { "k\($0)" }
        let recordados = Avisos24AprobarLogica.recordar(["k1", "nuevo"], en: muchos)
        #expect(recordados.count == Avisos24AprobarLogica.maximoResueltos)
        #expect(recordados.suffix(2) == ["k1", "nuevo"])
        #expect(recordados.filter { $0 == "k1" }.count == 1)
    }

    // MARK: - La ficha viaja en el aviso

    @Test func ficha_vaYVuelvePorElUserInfo() throws {
        let ficha = Self.ficha()
        let texto = try #require(ficha.comoTexto())
        #expect(Avisos24AprobarFicha.de(userInfo: [Avisos24AprobarFicha.claveUserInfo: texto]) == ficha)
        #expect(Avisos24AprobarFicha.de(userInfo: [:]) == nil)
        #expect(Avisos24AprobarFicha.de(userInfo: [Avisos24AprobarFicha.claveUserInfo: "{no es json"]) == nil)
    }

    // MARK: - El modelo de la vista

    @MainActor
    @Test func modelo_arrancaConLoSugeridoYCambiaAlTocar() {
        let modelo = Avisos24AprobarModelo(ficha: Self.ficha(), resueltos: [])
        #expect(modelo.vista == .elegir)
        #expect(modelo.cuentaID == "c1")
        #expect(modelo.subcategoriaID == "s1")
        #expect(modelo.puedeAprobar)
        modelo.elegirCuenta("c2")
        modelo.elegirSubcategoria("s2")
        let decision = modelo.decision(.aprobar)
        #expect(decision.cuentaID == "c2")
        #expect(decision.subcategoriaID == "s2")
        #expect(decision.clave == "PRUEBA-clave")
    }

    @MainActor
    @Test func modelo_sinSugerencia_noDejaAprobarHastaElegir() {
        let modelo = Avisos24AprobarModelo(ficha: Self.ficha(cuenta: nil, sub: nil), resueltos: [])
        #expect(!modelo.puedeAprobar)
        modelo.elegirCuenta("c1")
        #expect(!modelo.puedeAprobar)
        modelo.elegirSubcategoria("s1")
        #expect(modelo.puedeAprobar)
    }

    @MainActor
    @Test func modelo_otra_dejaLoElegidoParaAbrirYala() {
        let modelo = Avisos24AprobarModelo(ficha: Self.ficha(), resueltos: [])
        var recibida: Avisos24AprobarDecision?
        modelo.alPedirOtra = { recibida = $0 }
        modelo.elegirCuenta("c2")
        modelo.pedirOtra()
        #expect(recibida?.accion == .abrir)
        #expect(recibida?.cuentaID == "c2")
    }
}
