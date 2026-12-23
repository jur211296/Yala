//
//  MascotaEsperas1Tests.swift
//  YalaTests
//
//  La Gota en la Bandeja vacía, «Conciliar con tu banco» y «Empieza con tu último mes» (card YAL-725): las fichas caen una
//  sola vez, cada uno de los tres últimos pasos del conciliador dura al menos 0,8 s y nunca más de 2,4 s en total, los
//  números son los de la lectura y, con la mascota apagada, las pantallas son las de siempre.
//

import Foundation
import SwiftUI
import Testing
@testable import Yala

// MARK: - La Bandeja vacía

@Suite
struct BandejaAlcanciaTests {

    /// Una ficha está en su sitio antes de caer, llega a la ranura y vuelve a su sitio.
    @Test(arguments: FichaDeLaBandeja.allCases)
    func cadaFicha_caeEnLaRanura_yVuelve(ficha: FichaDeLaBandeja) {
        let sale = CaidaEnLaAlcancia.primera + Double(ficha.rawValue) * CaidaEnLaAlcancia.entreFichas
        #expect(CaidaEnLaAlcancia.ficha(ficha, segundo: sale) == .init())

        let llega = CaidaEnLaAlcancia.ficha(ficha, segundo: sale + 0.4)
        let centroX = ficha.sitio.x + CaidaEnLaAlcancia.ladoFicha / 2 + llega.x
        let centroY = ficha.sitio.y + CaidaEnLaAlcancia.ladoFicha / 2 + llega.y
        #expect(abs(centroX - CaidaEnLaAlcancia.ranura.x) < 0.5)
        #expect(abs(centroY - CaidaEnLaAlcancia.ranura.y) < 0.5)
        #expect(abs(llega.escala - 0.22) < 0.01)

        #expect(CaidaEnLaAlcancia.ficha(ficha, segundo: sale + 0.5).opacidad == 0, "Dentro de la alcancía no se ve.")
        #expect(CaidaEnLaAlcancia.ficha(ficha, segundo: sale + 1.1) == .init(), "Vuelve a su sitio.")
    }

    /// No hay ciclo: pasada la animación, nada se mueve por mucho que siga el reloj (en la maqueta se repetía cada 8 s).
    @Test(arguments: [CaidaEnLaAlcancia.duracion, 8.0, 8.9, 16.7, 60])
    func pasadaLaAnimacion_todoQuieto(t: Double) {
        #expect(CaidaEnLaAlcancia.gota(segundo: t) == CaidaEnLaAlcancia.gota(segundo: 0))
        for ficha in FichaDeLaBandeja.allCases {
            #expect(CaidaEnLaAlcancia.ficha(ficha, segundo: t) == .init())
        }
    }

    /// El saltito va al final, con las seis dentro.
    @Test
    func elSaltito_vaAlFinal() {
        let ultima = CaidaEnLaAlcancia.primera + 5 * CaidaEnLaAlcancia.entreFichas + 0.448
        for paso in stride(from: 0.0, to: ultima, by: 0.05) {
            #expect(CaidaEnLaAlcancia.gota(segundo: paso).desplazamientoY == 0, "Salta antes de tiempo, en \(paso).")
        }
        #expect(CaidaEnLaAlcancia.gota(segundo: 4.35 + 1.4 * 0.35).desplazamientoY < -19)
    }

    /// Una vez por visita, y nunca con «Reducir movimiento» ni donde las mascotas van quietas.
    @Test
    func pasaUnaVez() {
        #expect(CaidaEnLaAlcancia.pasa(yaPaso: false, permitida: true, reducirMovimiento: false))
        #expect(!CaidaEnLaAlcancia.pasa(yaPaso: true, permitida: true, reducirMovimiento: false))
        #expect(!CaidaEnLaAlcancia.pasa(yaPaso: false, permitida: true, reducirMovimiento: true))
        #expect(!CaidaEnLaAlcancia.pasa(yaPaso: false, permitida: false, reducirMovimiento: false))
    }
}

// MARK: - La duración mínima de los pasos

@Suite
@MainActor
struct ConciliadorEsperaTests {

    /// Un reloj de mentira: dormir lo adelanta.
    @MainActor
    private final class Reloj {
        let inicio = ContinuousClock.now
        var pasado: Duration = .zero
        var alDormir: () -> Void = {}
        var ahora: ContinuousClock.Instant { inicio.advanced(by: pasado) }
        func dormir(_ cuanto: Duration) { pasado += cuanto; alDormir() }
    }

    private func montar(aLaVista: Bool = true) -> (ConciliadorEspera, Reloj, UUID) {
        let reloj = Reloj()
        let espera = ConciliadorEspera(ahora: { reloj.ahora }, dormir: { reloj.dormir($0) })
        let id = UUID()
        if aLaVista { espera.entra(id) }
        return (espera, reloj, id)
    }

    @Test
    func cadaPaso_dura08_yLosTres24() async {
        let (espera, reloj, id) = montar()
        let pasos = espera.pasos(de: id, desenlace: .completo(registros: 24))
        for vuelta in 1...3 {
            await pasos.completar()
            #expect(reloj.pasado == .milliseconds(800 * vuelta))
        }
    }

    /// Lo que un paso ya tardó cuenta; si pasó de 0,8 s, no se añade nada.
    @Test
    func loQueYaTardo_cuenta() async {
        let (espera, reloj, id) = montar()
        let pasos = espera.pasos(de: id, desenlace: .completo(registros: 24))
        reloj.pasado += .milliseconds(300)
        await pasos.completar()
        #expect(reloj.pasado == .milliseconds(800))
        reloj.pasado += .seconds(3)
        await pasos.completar()
        #expect(reloj.pasado == .milliseconds(3800))
    }

    /// Un error se enseña al momento.
    @Test(arguments: [Importar24Logica.Desenlace.nada, .fallo(.noConnection),
                      .parcial(registros: 5, leidas: [1], fallidas: [2])])
    func conError_noEspera(desenlace: Importar24Logica.Desenlace) async {
        let (espera, reloj, id) = montar()
        let pasos = espera.pasos(de: id, desenlace: desenlace)
        for _ in 1...3 { await pasos.completar() }
        #expect(reloj.pasado == .zero)
    }

    /// Con la mascota apagada la pantalla no avisa de que se ve, así que no hay espera.
    @Test
    func sinLaGotaALaVista_noEspera() async {
        let (espera, reloj, id) = montar(aLaVista: false)
        let pasos = espera.pasos(de: id, desenlace: .completo(registros: 24))
        for _ in 1...3 { await pasos.completar() }
        #expect(reloj.pasado == .zero)
    }

    /// Si la persona cierra la hoja a mitad de un paso, se corta ahí.
    @Test
    func alSalir_seCorta() async {
        let (espera, reloj, id) = montar()
        reloj.alDormir = { if reloj.pasado >= .milliseconds(200) { espera.sale(id) } }
        let pasos = espera.pasos(de: id, desenlace: .completo(registros: 24))
        for _ in 1...3 { await pasos.completar() }
        #expect(reloj.pasado == .milliseconds(200))
    }

    /// Dos hojas a la vez (dos ventanas del iPad): cerrar una no corta la otra.
    @Test
    func otraHoja_noCorta() async {
        let (espera, reloj, id) = montar()
        let otra = UUID()
        espera.entra(otra)
        espera.sale(otra)
        await espera.pasos(de: id, desenlace: .completo(registros: 24)).completar()
        #expect(reloj.pasado == .milliseconds(800))
    }
}

// MARK: - Los gestos y los pasos

@Suite
@MainActor
struct MascotaEsperas1PasosTests {

    private let mes = DateInterval(start: Date(timeIntervalSince1970: 1_762_819_200), duration: 29 * 86_400)

    /// Cada gesto se ve entero dentro de los 0,8 s de su paso: cara y objeto a la vista.
    @Test(arguments: [MascotaEstado.propone, .cuentaSinTomarPartido, .ayuda, .loHizo])
    func elGesto_seVeDentroDelPaso(estado: MascotaEstado) {
        let pose = MascotaEsperaPose.pose(estado, segundo: 0.6, sigue: true)
        #expect(pose.objetoOpacidad > 0.95)
        #expect(pose.caraPrincipal > 0.95)
    }

    /// Un gesto que se hace una vez no vuelve a empezar.
    @Test
    func elGestoFinal_noSeRepite() {
        let fin = MascotaEsperaPose.pose(.loHizo, segundo: MascotaEsperaPose.duracionUnaVez, sigue: false)
        #expect(MascotaEsperaPose.pose(.loHizo, segundo: 6, sigue: false) == fin)
        #expect(fin.desplazamientoY == 0)
        #expect(fin.objetoOpacidad == 1)
    }

    @Test
    func conciliador_unGestoPorPaso() {
        #expect((0...4).map(ConciliadorLecturaPasos.gesto) == [.pensando, .propone, .cuentaSinTomarPartido, .ayuda, .loHizo])
    }

    @Test(arguments: 0...4)
    func conciliador_unSoloPasoActivo_yElDetalleEsSuyo(paso: Int) {
        let pasos = ConciliadorLecturaPasos.pasos(paso: paso, pagina: paso == 0 ? 2 : nil, paginas: 3, todas: true,
                                                  leidos: 9, mes: mes)
        #expect(pasos.count == 4)
        #expect(pasos.filter { $0.estado == .activo }.map(\.id) == (paso < 4 ? [pasos[paso].id] : []))
        #expect(pasos.prefix(paso).allSatisfy { $0.estado == .hecho })
        #expect(pasos.filter { $0.detalle != nil }.allSatisfy { $0.estado == .activo })
    }

    @Test
    func conciliador_noDiceQueLeyoTodas_siNoLasLeyo() {
        let si = ConciliadorLecturaPasos.pasos(paso: 2, pagina: nil, paginas: 3, todas: true, leidos: 9, mes: mes)
        let no = ConciliadorLecturaPasos.pasos(paso: 2, pagina: nil, paginas: 3, todas: false, leidos: 9, mes: mes)
        #expect(si[0].texto == MascotaEsperas1Texto.paginasLeidas(3))
        #expect(no[0].texto == ConciliadorTexto.pasoLeer)
    }

    private func linea(_ id: String, _ estado: Importar24LineaDeAvance.Estado) -> Importar24LineaDeAvance {
        .init(id: id, texto: "línea \(id)", estado: estado)
    }

    @Test
    func ultimoMes_losTresPasosDesdeElPrincipio() {
        let lineas = [linea("open", .enCurso)]
        let pasos = Importar24LeerPasos.pasos(archivo: "a.pdf", tipo: .pdf, lineas: lineas, avance: .init())
        #expect(pasos.map(\.estado) == [.activo, .falta, .falta])
        #expect(Importar24LeerPasos.gesto(lineas: lineas, notaEsError: false) == .propone)
    }

    @Test
    func ultimoMes_leyendo_cuentaLoQueVa() {
        let lineas = [linea("open", .hecha), linea("pages", .enCurso)]
        let pasos = Importar24LeerPasos.pasos(archivo: "a.pdf", tipo: .pdf, lineas: lineas,
                                              avance: .init(paginas: 3, registros: 11))
        #expect(pasos.map(\.estado) == [.hecho, .activo, .falta])
        #expect(pasos[1].detalle == MascotaEsperas1Texto.registrosHastaAhora(11))
        #expect(Importar24LeerPasos.gesto(lineas: lineas, notaEsError: false) == .pensando)
        #expect(Importar24LeerPasos.sigue(lineas: lineas))
    }

    @Test
    func ultimoMes_completo() {
        let lineas = [linea("open", .hecha), linea("pages", .hecha), linea("result", .hecha)]
        let pasos = Importar24LeerPasos.pasos(archivo: "a.pdf", tipo: .pdf, lineas: lineas,
                                              avance: .init(paginas: 3, registros: 28))
        #expect(pasos.allSatisfy { $0.estado == .hecho })
        #expect(pasos[1].texto == MascotaEsperas1Texto.paginasLeidas(3))
        #expect(Importar24LeerPasos.gesto(lineas: lineas, notaEsError: false) == .loHizo)
        #expect(!Importar24LeerPasos.sigue(lineas: lineas))

        let conFuera = Importar24LeerPasos.pasos(archivo: "a.pdf", tipo: .pdf, lineas: lineas,
                                                 avance: .init(paginas: 10, registros: 28, paginasFuera: 5))
        #expect(conFuera[1].texto == "línea pages", "Con páginas fuera no dice que las leyó todas.")
    }

    @Test
    func ultimoMes_conPaginasFallidas_oSinAbrir() {
        let parcial = [linea("open", .hecha), linea("pages", .hecha), linea("result", .aviso)]
        let pasos = Importar24LeerPasos.pasos(archivo: "a.pdf", tipo: .pdf, lineas: parcial,
                                              avance: .init(paginas: 3, registros: 9))
        #expect(pasos[1].texto == "línea pages")
        #expect(pasos[2].estado == .aviso)
        #expect(Importar24LeerPasos.gesto(lineas: parcial, notaEsError: false) == .propone)
        #expect(Importar24LeerPasos.gesto(lineas: parcial, notaEsError: true) == .iaNoPudo)

        let cerrado = [linea("open", .aviso)]
        #expect(Importar24LeerPasos.pasos(archivo: "a.pdf", tipo: .pdf, lineas: cerrado, avance: .init()).count == 1)
        #expect(Importar24LeerPasos.gesto(lineas: cerrado, notaEsError: true) == .iaNoPudo)
    }
}

// MARK: - Textos y cableado

@Suite
struct MascotaEsperas1CableadoTests {

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func codigo(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    private static func tabla(_ idioma: String) throws -> [String: String] {
        let url = raiz.appendingPathComponent("Yala/Resources/\(idioma).lproj/MascotaEsperas1.strings")
        let datos = try Data(contentsOf: url)
        return try #require(try PropertyListSerialization.propertyList(from: datos, format: nil) as? [String: String])
    }

    private static func formatos(_ texto: String) -> [String] {
        texto.matches(of: /%(\d\$)?[@d]/).map { String($0.output.0) }.sorted()
    }

    @Test
    func losTextos_estanEnLos16Idiomas_conLosMismosHuecos() throws {
        let idiomas = try FileManager.default
            .contentsOfDirectory(atPath: Self.raiz.appendingPathComponent("Yala/Resources").path)
            .filter { $0.hasSuffix(".lproj") }.map { String($0.dropLast(6)) }
        #expect(idiomas.count == 16)
        let referencia = try Self.tabla("es-419")
        for idioma in idiomas {
            let tabla = try Self.tabla(idioma)
            #expect(Set(tabla.keys) == Set(referencia.keys), "\(idioma) no tiene las mismas claves")
            for (clave, texto) in tabla {
                #expect(!texto.isEmpty)
                #expect(Self.formatos(texto) == Self.formatos(referencia[clave] ?? ""), "\(idioma): \(clave)")
            }
        }
        #expect(referencia["mascotaEsperas1.bandeja.vacio"]
            == "Aquí llega lo que apunté por ti: voz, fotos, correo, Apple Pay, Siri y pagos planificados.")
    }

    /// Con la mascota apagada, las tres pantallas son las de siempre.
    @Test
    func conLaMascotaApagada_laPantallaDeSiempre() throws {
        let bandeja = try Self.codigo("Yala/App/Views/Inbox/BandejaEncabezado/BandejaVaciaConMascota.swift")
        #expect(bandeja.contains("""
                } else {
                    YalaEmptyState(icon: "tray", title: title, message: message)
        """))

        let conciliar = try Self.codigo("Yala/App/Views/Accounts/Conciliador/ConciliadorLecturaView.swift")
        #expect(conciliar.contains("if appPreferences.muestraMascota(en: .vaciosErroresCarga) {"))
        #expect(conciliar.contains("""
                } else {
                    ConciliadorLecturaSinGota(modelo: modelo)
        """))
        let sinGota = try #require(conciliar.components(separatedBy: "struct ConciliadorLecturaSinGota").last)
        #expect(!sinGota.contains("GotaDeEspera") && !sinGota.contains("ConciliadorEspera"))

        let mes = try Self.codigo("Yala/App/Views/Onboarding/Importar24/ImportarUltimoMesPasos.swift")
        #expect(mes.contains("""
                } else {
                    Importar24PasoLeerSinGota(
        """))
    }

    /// Los tres últimos pasos pasan por la espera, en su orden, y las fichas las recuerda la Bandeja.
    @Test
    func elModeloYLaBandeja_estanConectados() throws {
        let modelo = try Self.codigo("Yala/App/Logic/Conciliador/ConciliadorModelo.swift")
        #expect(modelo.components(separatedBy: "await espera.completar()").count == 4)
        let bandeja = try Self.codigo("Yala/App/Views/Inbox/InboxView.swift")
        #expect(bandeja.contains("yaCayeron: $fichasYaCayeron"))
    }
}
