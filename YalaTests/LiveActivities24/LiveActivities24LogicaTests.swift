//
//  LiveActivities24LogicaTests.swift
//  YalaTests
//
//  Live Activities 2.4: qué botones lleva cada tarjeta, cuándo se abre, los colores del presupuesto, los enlaces que
//  abren Yala (con el aviso de respaldo que cancelan) y el reloj de la voz.
//

import Foundation
import Testing
@testable import Yala

struct LiveActivities24LogicaTests {

    // MARK: Cuándo se abre la tarjeta

    @Test func soloAbreCuandoElAvisoSaldriaEnElActo() {
        #expect(LiveActivities24Logica.abreTarjeta(.ahora(.activo)))
        #expect(LiveActivities24Logica.abreTarjeta(.ahora(.pasivo)))
        #expect(!LiveActivities24Logica.abreTarjeta(.noSeManda))
        #expect(!LiveActivities24Logica.abreTarjeta(.aplazado(hasta: .now)))
    }

    @Test func conTarjetaElAvisoEsperaCincoMinutos() {
        #expect(LiveActivities24Logica.respaldo(tarjetaAbierta: true) == .diferida(5 * 60))
        #expect(LiveActivities24Logica.respaldo(tarjetaAbierta: false) == .ahora)
        #expect(LiveActivities24Logica.vidaSinUsar == 5 * 60)
        #expect(LiveActivities24Logica.vidaDelResultado == 2 * 60)
    }

    @Test func unaTarjetaSinTocarVenceASusCincoMinutos() {
        let ahora = Date(timeIntervalSince1970: 1_000_000)
        #expect(LiveActivities24Logica.vencida(estado: true, staleDate: ahora, ahora: ahora))
        #expect(!LiveActivities24Logica.vencida(estado: true, staleDate: ahora.addingTimeInterval(1), ahora: ahora))
        #expect(!LiveActivities24Logica.vencida(estado: false, staleDate: ahora, ahora: ahora))
        #expect(!LiveActivities24Logica.vencida(estado: true, staleDate: nil, ahora: ahora))
    }

    // MARK: Apple Pay

    @Test func botonesDeApplePay() {
        typealias L = LiveActivities24Logica
        #expect(L.botonesApplePay(tieneMonto: true, tieneCuenta: true, tieneCategoria: true, fase: .propuesta)
            == .editarYGuardar)
        #expect(L.botonesApplePay(tieneMonto: true, tieneCuenta: false, tieneCategoria: true, fase: .propuesta)
            == .completar)
        #expect(L.botonesApplePay(tieneMonto: true, tieneCuenta: true, tieneCategoria: false, fase: .propuesta)
            == .completar)
        #expect(L.botonesApplePay(tieneMonto: false, tieneCuenta: true, tieneCategoria: true, fase: .propuesta)
            == .completarEnYala)
        #expect(L.botonesApplePay(tieneMonto: true, tieneCuenta: true, tieneCategoria: true, fase: .guardado)
            == .deshacer)
        #expect(L.botonesApplePay(tieneMonto: true, tieneCuenta: true, tieneCategoria: true, fase: .devuelto)
            == .ninguno)
    }

    // MARK: Pago planificado

    @Test func botonesDelPago() {
        typealias L = LiveActivities24Logica
        #expect(L.botonesPago(tieneCuenta: true, fase: .vence) == .editarYMarcar)
        #expect(L.botonesPago(tieneCuenta: false, fase: .vence) == .elegirCuenta)
        #expect(L.botonesPago(tieneCuenta: true, fase: .pagado) == .deshacer)
        #expect(L.botonesPago(tieneCuenta: true, fase: .deshecho) == .ninguno)
    }

    @Test func soloLosPagosQueSePaganDeUnToqueAbrenTarjeta() {
        typealias L = LiveActivities24Logica
        #expect(L.pagoAbreTarjeta(esDeGrupo: false, esIngreso: false, tieneCategoria: true, montoVariable: false))
        #expect(!L.pagoAbreTarjeta(esDeGrupo: true, esIngreso: false, tieneCategoria: true, montoVariable: false))
        #expect(!L.pagoAbreTarjeta(esDeGrupo: false, esIngreso: true, tieneCategoria: true, montoVariable: false))
        #expect(!L.pagoAbreTarjeta(esDeGrupo: false, esIngreso: false, tieneCategoria: false, montoVariable: false))
        #expect(!L.pagoAbreTarjeta(esDeGrupo: false, esIngreso: false, tieneCategoria: true, montoVariable: true))
    }

    @MainActor @Test func laReferenciaDelPagoVaYVuelve() throws {
        let id = UUID()
        let vence = Date(timeIntervalSince1970: 1_765_238_400)
        let ref = LiveActivities24Pago.referencia(pagoID: id, vencimiento: vence)
        let partes = try #require(LiveActivities24Pago.partes(ref))
        #expect(partes.pagoID == id)
        #expect(partes.vencimiento == vence)
        #expect(LiveActivities24Pago.partes("no-es-una") == nil)
        // El respaldo y el cierre al tocar comparan este identificador con `"liveActivities24.pago." + pagoID` de la
        // tarjeta, que guarda la referencia entera.
        #expect(LiveActivities24Pago.identificadorRespaldo(pagoID: id, vencimiento: vence) == "liveActivities24.pago." + ref)
    }

    @MainActor @Test func elPagoQueVenceLlevaEditarYMarcarPagado() {
        let datos = LiveActivities24Pago.Datos(pagoID: UUID(), vencimiento: .now, nombre: "PRUEBA-Netflix",
                                               monto: "S/ 44.90", cuenta: "Interbank")
        let vence = LiveActivities24Pago.estado(datos, fase: .vence)
        #expect(vence.botones.map(\.accion) == [.abrir, .marcarPagado])
        #expect(vence.botones.first?.enlace?.contains("editar=1") == true)
        #expect(vence.pildoras.isEmpty)

        var sinCuenta = datos
        sinCuenta.cuenta = nil
        let elegir = LiveActivities24Pago.estado(sinCuenta, fase: .vence)
        #expect(elegir.botones.map(\.accion) == [.abrir])
        #expect(elegir.botones.first?.enlace?.contains("editar=1") == true)
        #expect(elegir.tono == .saber)

        let pagado = LiveActivities24Pago.estado(datos, fase: .pagado)
        #expect(pagado.botones.map(\.accion) == [.deshacerPago])
        #expect(pagado.tono == .hecho)
    }

    // MARK: Presupuesto

    @Test func colorDelPresupuesto() {
        typealias L = LiveActivities24Logica
        #expect(L.tramo(porcentaje: 50, pasado: false) == .bien)
        #expect(L.tramo(porcentaje: 89.99, pasado: false) == .bien)
        #expect(L.tramo(porcentaje: 90, pasado: false) == .cerca)
        #expect(L.tramo(porcentaje: 100, pasado: false) == .cerca)
        // «Pasarse» lo dice `BudgetRemainingLogic.isOver`, no el porcentaje.
        #expect(L.tramo(porcentaje: 100.0002, pasado: false) == .cerca)
        #expect(L.tramo(porcentaje: 100.01, pasado: true) == .pasado)
        #expect(L.progreso(porcentaje: 45) == 0.45)
        #expect(L.progreso(porcentaje: 130) == 1)
        #expect(L.progreso(porcentaje: -5) == 0)
    }

    /// Paridad con la fila de Presupuestos: medio céntimo por encima del límite (una conversión) no es pasarse.
    @MainActor @Test func quedanYPasarseComoLaFilaDePresupuestos() {
        typealias T = LiveActivities24Texto
        let datos = LiveActivities24Presupuesto.Datos(presupuestoID: UUID(), nombre: "PRUEBA-Comida", umbral: 100,
                                                      gastado: 1_800.004, limite: 1_800, divisa: "PEN")
        #expect(!BudgetRemainingLogic.isOver(limit: datos.limite, spent: datos.gastado))
        let estado = LiveActivities24Presupuesto.estado(datos)
        let f = { (v: Double) in YalaFormatterStatic.currency(value: v, currencyCode: "PEN", isEstimate: false) }
        #expect(estado.detalle == T.Presupuesto.detalle(f(1_800.004), f(1_800), quedan: f(0)))
        #expect(estado.tramo == .cerca)
    }

    /// La marca «≈» va en la cifra que se pinta, con su denominador: la misma parte dudosa marca lo que queda (pequeño)
    /// y no lo gastado (grande), como `BudgetsViewModel.rowApproximateMarks`.
    @MainActor @Test func laMarcaAproximadaVaEnLaCifraQueSePinta() {
        typealias T = LiveActivities24Texto
        let datos = LiveActivities24Presupuesto.Datos(presupuestoID: UUID(), nombre: "PRUEBA-Comida", umbral: 90,
                                                      gastado: 960, limite: 1_000, divisa: "PEN", magnitudDudosa: 20)
        let marcas = BudgetsViewModel.rowApproximateMarks(limit: 1_000, spent: 960, approximateMagnitude: 20)
        #expect(!marcas.spent && marcas.remaining, "el caso tiene que separar las dos cifras")
        let f = { (v: Double, e: Bool) in YalaFormatterStatic.currency(value: v, currencyCode: "PEN", isEstimate: e) }
        let estado = LiveActivities24Presupuesto.estado(datos)
        #expect(estado.detalle == T.Presupuesto.detalle(f(960, false), f(1_000, false), quedan: f(40, true)))
        #expect(estado.detalle != T.Presupuesto.detalle(f(960, false), f(1_000, false), quedan: f(40, false)))

        var sinDuda = datos
        sinDuda.magnitudDudosa = 0
        #expect(LiveActivities24Presupuesto.estado(sinDuda).detalle
                == T.Presupuesto.detalle(f(960, false), f(1_000, false), quedan: f(40, false)))
    }

    /// Un límite «según lo que ganas» con ingresos a tasa provisional lleva «≈» en el límite y en lo que queda, aunque
    /// lo gastado sea exacto: la misma regla que la fila de Presupuestos (`limitIsApproximate`, `rowApproximateMarks`).
    @MainActor @Test func elLimiteAproximadoLlevaSuMarcaYLaDeLoQueQueda() {
        typealias T = LiveActivities24Texto
        let f = { (v: Double, e: Bool) in YalaFormatterStatic.currency(value: v, currencyCode: "PEN", isEstimate: e) }
        var datos = LiveActivities24Presupuesto.Datos(presupuestoID: UUID(), nombre: "PRUEBA-Comida", umbral: 90,
                                                      gastado: 2_750, limite: 3_000, divisa: "PEN",
                                                      magnitudDudosa: 0, magnitudDudosaDelLimite: 3_000)
        #expect(LiveActivities24Presupuesto.estado(datos).detalle
                == T.Presupuesto.detalle(f(2_750, false), f(3_000, true), quedan: f(250, true)))

        datos.magnitudDudosaDelLimite = 0
        #expect(LiveActivities24Presupuesto.estado(datos).detalle
                == T.Presupuesto.detalle(f(2_750, false), f(3_000, false), quedan: f(250, false)))
    }

    @MainActor @Test func elPresupuestoNoTieneBotonesYTocarloAbreEsePresupuesto() throws {
        let id = UUID()
        let datos = LiveActivities24Presupuesto.Datos(presupuestoID: id, nombre: "PRUEBA-Comida", umbral: 90,
                                                      gastado: 455, limite: 500, divisa: "PEN")
        let estado = LiveActivities24Presupuesto.estado(datos)
        #expect(estado.botones.isEmpty)
        #expect(estado.cifra == "91 %")
        #expect(estado.compacto == estado.cifra)
        #expect(estado.tramo == .cerca)
        #expect(estado.progreso == 0.91)
        let url = try #require(estado.enlace.flatMap(URL.init(string:)))
        let leido = try #require(LiveActivities24Enlaces.leer(url))
        #expect(leido.destino == BudgetAlertRouting.deepLink(for: id))
        #expect(leido.respaldo == LiveActivities24Presupuesto.identificadorRespaldo(datos))

        var pasado = datos
        pasado.gastado = 600
        let encima = LiveActivities24Presupuesto.estado(pasado)
        #expect(encima.tramo == .pasado)
        // Nada negativo en la pantalla bloqueada: el rosa va en la barra, no en el tono.
        #expect(encima.tono == .saber)
    }

    // MARK: Enlaces

    @Test func elEnlaceDeLaTarjetaVaYVuelve() throws {
        let url = try #require(LiveActivities24Enlaces.url(destino: "scheduledPayments/abc", abrirEditor: true,
                                                           respaldo: "liveActivities24.pago.x|1"))
        let leido = try #require(LiveActivities24Enlaces.leer(url))
        #expect(leido.destino == "scheduledPayments/abc")
        #expect(leido.abrirEditor)
        #expect(leido.respaldo == "liveActivities24.pago.x|1")

        let simple = try #require(LiveActivities24Enlaces.url(destino: "inbox"))
        let leidoSimple = try #require(LiveActivities24Enlaces.leer(simple))
        #expect(!leidoSimple.abrirEditor)
        #expect(leidoSimple.respaldo == nil)
    }

    @Test func otrosEnlacesNoSonDeTarjeta() throws {
        #expect(LiveActivities24Enlaces.leer(try #require(URL(string: "yala://inbox"))) == nil)
        #expect(LiveActivities24Enlaces.leer(try #require(URL(string: "yala://live"))) == nil)
        #expect(LiveActivities24Enlaces.leer(try #require(URL(string: "yala://live?d="))) == nil)
    }

    @MainActor @Test func elEditorPedidoSeAbreUnaVezYCaduca() {
        let editor = LiveActivities24AbrirEditor()
        let id = UUID()
        let ahora = Date(timeIntervalSince1970: 1_000_000)
        editor.pedir(id, ahora: ahora)
        #expect(!editor.consumir(UUID(), ahora: ahora))
        #expect(editor.consumir(id, ahora: ahora.addingTimeInterval(60)))
        #expect(!editor.consumir(id, ahora: ahora.addingTimeInterval(61)))

        editor.pedir(id, ahora: ahora)
        #expect(!editor.consumir(id, ahora: ahora.addingTimeInterval(LiveActivities24AbrirEditor.maxAge + 1)))
    }

    // MARK: Voz

    @Test func botonesDeLaVoz() {
        typealias L = LiveActivities24Logica
        #expect(L.botonesVoz(.escuchando) == .cancelarYListo)
        #expect(L.botonesVoz(.pausa) == .seguir)
        #expect(L.botonesVoz(.bandeja) == .ninguno)
        #expect(L.botonesVoz(.error) == .ninguno)
        #expect(L.vozTermina(.bandeja))
        #expect(L.vozTermina(.error))
        #expect(!L.vozTermina(.pausa))
    }

    @MainActor @Test func relojDeLaVoz() {
        #expect(LiveActivities24Voz.reloj(0) == "0:00")
        #expect(LiveActivities24Voz.reloj(67.9) == "1:07")
        #expect(LiveActivities24Voz.reloj(600) == "10:00")
        #expect(LiveActivities24Voz.reloj(-3) == "0:00")
    }

    @MainActor @Test func ultimasPalabrasCortaPorPalabra() {
        #expect(LiveActivities24Voz.ultimasPalabras("  25 en el almuerzo ") == "25 en el almuerzo")
        let largo = "gasté veinticinco soles en el almuerzo con los compañeros de la oficina del centro de Lima"
        let corto = LiveActivities24Voz.ultimasPalabras(largo, maximo: 30)
        #expect(corto.hasPrefix("…"))
        #expect(corto.count <= 31)
        #expect(largo.hasSuffix(String(corto.dropFirst())))
        #expect(!corto.dropFirst().hasPrefix(" "))
    }

    @MainActor @Test func laVozEnPausaParaElRelojYOfreceSeguir() {
        let ahora = Date(timeIntervalSince1970: 1_000_000)
        let escuchando = LiveActivities24Voz.estado(.escuchando, duracion: 12, texto: "", ahora: ahora)
        #expect(escuchando.relojDesde == ahora.addingTimeInterval(-12))
        #expect(escuchando.botones.map(\.accion) == [.vozCancelar, .vozListo])

        let pausa = LiveActivities24Voz.estado(.pausa, duracion: 67, texto: "algo", ahora: ahora)
        #expect(pausa.relojDesde == nil)
        #expect(pausa.relojPausado == "1:07")
        #expect(pausa.botones.map(\.accion) == [.vozSeguir])

        let bandeja = LiveActivities24Voz.estado(.bandeja, duracion: 67, texto: "S/ 25.00 · Almuerzo", ahora: ahora)
        #expect(bandeja.terminado)
        #expect(bandeja.botones.isEmpty)
        #expect(bandeja.detalle == "S/ 25.00 · Almuerzo")
    }
}

/// El pago planificado NO tiene «Posponer» (decisión de Jürgen): ni botón, ni texto, ni intent.
struct LiveActivities24SinPosponerTests {

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static let carpetas = [
        "Yala/App/Logic/LiveActivities24",
        "Yala/App/Intents/LiveActivities24",
        "YalaWidgets/LiveActivities24",
    ]

    @Test func ningunFicheroNiTextoHablaDePosponer() throws {
        let fm = FileManager.default
        var leidos = 0
        var ficheros: [URL] = []
        for carpeta in Self.carpetas {
            let dir = Self.raiz.appendingPathComponent(carpeta)
            ficheros += try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "swift" }
        }
        for base in ["Yala/Resources", "YalaWidgets/Resources"] {
            let dir = Self.raiz.appendingPathComponent(base)
            for idioma in try fm.contentsOfDirectory(atPath: dir.path) where idioma.hasSuffix(".lproj") {
                let f = dir.appendingPathComponent(idioma).appendingPathComponent("LiveActivities24.strings")
                if fm.fileExists(atPath: f.path) { ficheros.append(f) }
            }
        }
        for f in ficheros {
            // Los comentarios que explican la decisión no cuentan: solo el código y los textos.
            let texto = try String(contentsOf: f, encoding: .utf8)
                .split(separator: "\n", omittingEmptySubsequences: false)
                .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//")
                    && !$0.trimmingCharacters(in: .whitespaces).hasPrefix("/*") }
                .joined(separator: "\n").lowercased()
            leidos += 1
            for palabra in ["posponer", "pospon", "postpone", "snooze", "verschieb", "reporter", "rimanda", "adiar"] {
                #expect(!texto.contains(palabra), "«\(palabra)» en \(f.lastPathComponent)")
            }
        }
        // Control: si la ruta se rompe, el test no puede pasar en blanco.
        #expect(leidos >= 3 + 32)
    }

    @MainActor @Test func ningunEstadoDelPagoOfreceOtraAccionQueLasElegidas() {
        let permitidas: Set<TarjetaVivaAccion> = [.abrir, .marcarPagado, .deshacerPago]
        for cuenta in ["Interbank", nil] as [String?] {
            for fase in [LiveActivities24Logica.FasePago.vence, .pagado, .deshecho] {
                let datos = LiveActivities24Pago.Datos(pagoID: UUID(), vencimiento: .now, nombre: "PRUEBA-Luz",
                                                       monto: "S/ 90.00", cuenta: cuenta)
                let acciones = Set(LiveActivities24Pago.estado(datos, fase: fase).botones.map(\.accion))
                #expect(acciones.isSubset(of: permitidas))
            }
        }
    }
}
