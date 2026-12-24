//
//  MascotaPreguntaTests.swift
//  YalaTests
//
//  «La Gota pregunta» (card YAL-726): por qué paso va, qué tramos van en color, qué cara lleva la Gota en cada momento,
//  que celebra al final, cuándo la pregunta va sin ella y que sus textos están en los 16 idiomas.
//

import SwiftUI
import Testing

@testable import Yala

@MainActor
@Suite("La Gota pregunta · pieza común")
struct MascotaPreguntaTests {

    // MARK: - Avance

    @Test func elPaso_seCuentaDesdeUno() {
        let avance = MascotaPreguntaAvance(indice: 1, total: 4)
        #expect(avance.actual == 2)
        #expect((0..<4).map(avance.lleno) == [true, true, false, false])
    }

    @Test func alTerminar_todosLosTramosVanLlenos() {
        let avance = MascotaPreguntaAvance(indice: 0, total: 3, terminado: true)
        #expect(avance.actual == 3)
        #expect((0..<3).allSatisfy(avance.lleno))
    }

    @Test func unIndiceFueraDeRango_noSeSaleDeLosTramos() {
        #expect(MascotaPreguntaAvance(indice: 9, total: 4).actual == 4)
        #expect(MascotaPreguntaAvance(indice: -1, total: 4).actual == 1)
        #expect(MascotaPreguntaAvance(indice: 0, total: 0).actual == 1)
    }

    @Test func enElChat_losTramosSiguenAlMotor() {
        var estado = ChatGuidedFlowState(kind: .budget, step: .categories, answers: ChatGuidedAnswers())
        let inicio = ChatGuidedFlowCard.avance(estado)
        #expect(inicio.actual == 1)
        #expect(!inicio.terminado)
        estado.step = .confirm
        let resumen = ChatGuidedFlowCard.avance(estado)
        #expect(resumen.terminado)
        #expect(resumen.actual == resumen.total)
    }

    // MARK: - La Gota

    @Test func cadaMomento_tieneSuCara() {
        #expect(MascotaPreguntaMomento.pregunta.estado == .ayuda)
        #expect(MascotaPreguntaMomento.resumen.estado == .propone)
        #expect(MascotaPreguntaMomento.logrado.estado == .loHizo)
    }

    @Test func alPreguntar_noSacaLaTarjetaDelSigno() {
        #expect(MascotaPreguntaMomento.pregunta.pose(segundo: nil).objetoOpacidad == 0)
        #expect(MascotaPreguntaMomento.pregunta.pose(segundo: 0.5).objetoOpacidad == 0)
        // En el resumen sí lleva lo suyo: propone.
        #expect(MascotaPreguntaMomento.resumen.pose(segundo: nil).objetoOpacidad > 0)
    }

    @Test func seMueveUnaVez_ySeQuedaQuieta() {
        for momento in [MascotaPreguntaMomento.pregunta, .resumen, .logrado] {
            #expect(momento.pose(segundo: momento.duracion + 0.1) == momento.pose(segundo: nil))
        }
    }

    @Test func conReducirMovimiento_noSeMueve() {
        #expect(!MascotaGota.anima(pedida: true, permitida: true, reducirMovimiento: true))
    }

    @Test func sinMascotaOConTextoDeAccesibilidad_laPreguntaVaSola() {
        #expect(MascotaPreguntaLogic.seVe(muestraMascota: true, tipoDeLetra: .large))
        #expect(MascotaPreguntaLogic.seVe(muestraMascota: true, tipoDeLetra: .xxxLarge))
        #expect(!MascotaPreguntaLogic.seVe(muestraMascota: false, tipoDeLetra: .large))
        #expect(!MascotaPreguntaLogic.seVe(muestraMascota: true, tipoDeLetra: .accessibility1))
    }

    @Test func losTamanos_sonLosDeLasMaquetas() {
        #expect(MascotaPreguntaLogic.lado == 72)
        #expect(MascotaPreguntaLogic.ladoExito == 88)
    }

    // MARK: - Asistentes: al crear

    @Test func elAsistente_recuerdaQueYaCreo() {
        var navegador = AsistenteCreacionNavegador<Int>(inicio: 0)
        #expect(!navegador.creado)
        navegador.terminar()
        #expect(navegador.creado)
    }

    // MARK: - Textos

    @Test func losTextos_estanEnLosDieciseisIdiomas() throws {
        let recursos = MascotaPreguntaFuente.raiz.appendingPathComponent("Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        for idioma in idiomas {
            let tabla = recursos.appendingPathComponent(idioma).appendingPathComponent("MascotaPregunta.strings")
            let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String], "\(idioma) sin su tabla")
            #expect(Set(datos.keys) == ["mascotaPregunta.stepOf", "mascotaPregunta.done.loan"], "\(idioma)")
            let paso = String(format: datos["mascotaPregunta.stepOf"] ?? "", 2, 4)
            #expect(paso.contains("2") && paso.contains("4"), "\(idioma): «\(paso)»")
            #expect(datos["mascotaPregunta.done.loan"]?.isEmpty == false, "\(idioma)")
        }
    }
}

enum MascotaPreguntaFuente {
    static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static func codigo(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appendingPathComponent("Yala/App/Views").appendingPathComponent(ruta), encoding: .utf8)
    }
}
