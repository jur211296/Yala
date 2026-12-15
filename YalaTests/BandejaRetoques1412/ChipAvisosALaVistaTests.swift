//
//  ChipAvisosALaVistaTests.swift
//  YalaTests
//
//  YAL-436 · En el iPhone SE con texto grande y «De tu IA» encendido, el chip «Avisos» quedaba entero fuera de la
//  pantalla con su número. Con avisos sin leer, la fila de chips se desplaza lo justo para enseñarlo.
//

import Foundation
import Testing
@testable import Yala

struct ChipAvisosALaVistaTests {

    @Test func alAbrirConSinLeer_loTrae() {
        #expect(Avisos24ChipALaVistaLogica.debeTraer(noLeidos: 2, antes: nil, elegido: false))
    }

    @Test func sinSinLeer_noMueveLaFila() {
        #expect(!Avisos24ChipALaVistaLogica.debeTraer(noLeidos: 0, antes: nil, elegido: false))
        #expect(!Avisos24ChipALaVistaLogica.debeTraer(noLeidos: 0, antes: 2, elegido: false))
    }

    /// Los avisos se cargan después de abrir: el paso de 0 a N también lo trae.
    @Test func cuandoSubeElNumero_loTrae() {
        #expect(Avisos24ChipALaVistaLogica.debeTraer(noLeidos: 1, antes: 0, elegido: false))
        #expect(Avisos24ChipALaVistaLogica.debeTraer(noLeidos: 3, antes: 2, elegido: false))
    }

    /// Marcar leído baja el número: la fila no se mueve bajo el dedo.
    @Test func cuandoBaja_noLoTrae() {
        #expect(!Avisos24ChipALaVistaLogica.debeTraer(noLeidos: 1, antes: 2, elegido: false))
    }

    @Test func yaElegido_noLoTrae() {
        #expect(!Avisos24ChipALaVistaLogica.debeTraer(noLeidos: 2, antes: nil, elegido: true))
    }

    /// Cableado: la fila de chips de la Bandeja lleva el modificador con el número del chip y el id de su `ForEach`.
    @Test func cableado_laFilaDeChipsLoLleva() throws {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let fuente = try String(contentsOf: raiz.appendingPathComponent("Yala/App/Views/Inbox/InboxView.swift"),
                                encoding: .utf8)
        let codigo = fuente.split(separator: "\n")
            .map { linea in linea.range(of: "//").map { String(linea[..<$0.lowerBound]) } ?? String(linea) }
            .joined()
            .filter { !$0.isWhitespace }
        #expect(codigo.contains("ScrollViewReader{proxyinScrollView(.horizontal,showsIndicators:false){"))
        #expect(codigo.contains("ForEach(visibleFilters,id:\\.self)"))
        #expect(codigo.contains(".modifier(Avisos24ChipALaVista(noLeidos:avisos24.noLeidosDelChip,elegido:selectedFilter==.avisos,proxy:proxy,id:InboxFilter.avisos))"))
    }
}
