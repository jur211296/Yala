//
//  CambioDeDivisa24AvanceTests.swift
//  YalaTests
//
//  Cuentas 2.4 · la lógica de la pantalla del cambio de divisa (`CambioDeDivisaAvance`): el porcentaje sube y no
//  retrocede, los pasos se marcan en orden, «Cancelar» solo mientras no se escribe nada y el tiempo que falta solo sale
//  cuando hay base para estimarlo. Lógica pura: sin modelos ni contexto.
//
//  Mutantes verificados:
//  M1 `sePuedeCancelar` también en `.guardando` → `cancelar_soloMientrasNoSeEscribe`.
//  M2 quitar el peso de las tasas cuando no hay tasas (`diasDeTasas > 0 ? … : 0`) → `sinTasas_losRegistrosLlenanLaBarra`.
//  M3 quitar el umbral de 2 s en `segundosQueFaltan` → `tiempoQueFalta_soloConBase`.
//

import Foundation
import Testing

@testable import Yala

@Suite("Cuentas 2.4 · avance del cambio de divisa")
struct CambioDeDivisa24AvanceTests {

    private let inicio = Date(timeIntervalSince1970: 1_800_000_000)

    private func avance(dias: Int = 10, fase: CambioDeDivisaAvance.Fase) -> CambioDeDivisaAvance {
        CambioDeDivisaAvance(
            nombreCuenta: "PRUEBA", desde: "PEN", hacia: "USD", diasDeTasas: dias, registros: 400,
            empezo: inicio, fase: fase)
    }

    @Test func elPorcentajeSubeYNoRetrocede() {
        let fases: [CambioDeDivisaAvance.Fase] = [
            .tasas(hechos: 0, total: 10), .tasas(hechos: 5, total: 10), .tasas(hechos: 10, total: 10),
            .registros(hechos: 0, total: 400), .registros(hechos: 200, total: 400), .registros(hechos: 400, total: 400),
            .guardando, .terminada(.init(registros: 400, aproximados: 0, planes: 0, borradores: 0)),
        ]
        let fracciones = fases.map { avance(fase: $0).fraccion }
        #expect(zip(fracciones, fracciones.dropFirst()).allSatisfy { $0 <= $1 })
        #expect(fracciones.first == 0)
        #expect(fracciones.last == 1)
        #expect(avance(fase: .tasas(hechos: 5, total: 10)).porcentaje == 37)
        #expect(avance(fase: .tasas(hechos: 10, total: 10)).porcentaje == 75)
        #expect(avance(fase: .registros(hechos: 200, total: 400)).porcentaje == 85)
    }

    @Test func sinTasas_losRegistrosLlenanLaBarra() {
        let mitad = avance(dias: 0, fase: .registros(hechos: 200, total: 400))
        #expect(mitad.porcentaje == 47)
        #expect(mitad.pasos == [.registros, .guardar])
        #expect(avance(dias: 3, fase: .guardando).pasos == [.tasas, .registros, .guardar])
    }

    @Test func losPasosSeMarcanEnOrden() {
        let enRegistros = avance(fase: .registros(hechos: 1, total: 400))
        #expect(enRegistros.estado(de: .tasas) == .hecho)
        #expect(enRegistros.estado(de: .registros) == .enCurso)
        #expect(enRegistros.estado(de: .guardar) == .pendiente)
        let terminada = avance(fase: .terminada(.init(registros: 1, aproximados: 0, planes: 0, borradores: 0)))
        #expect(terminada.estado(de: .guardar) == .hecho)
        #expect(avance(fase: .cancelada).estado(de: .tasas) == .pendiente)
    }

    @Test func cancelar_soloMientrasNoSeEscribe() {
        #expect(avance(fase: .tasas(hechos: 1, total: 10)).sePuedeCancelar)
        #expect(avance(fase: .registros(hechos: 1, total: 400)).sePuedeCancelar)
        #expect(avance(fase: .guardando).sePuedeCancelar == false)
        #expect(avance(fase: .cancelada).sePuedeCancelar == false)
        #expect(avance(fase: .sinConexion(dias: 3)).sePuedeCancelar == false)
        #expect(avance(fase: .guardando).enCurso)
        #expect(avance(fase: .cancelada).enCurso == false)
    }

    @Test func tiempoQueFalta_soloConBase() {
        // 37 % en 10 s: faltan ~17 s.
        let a = avance(fase: .tasas(hechos: 5, total: 10))
        #expect(a.segundosQueFaltan(ahora: inicio.addingTimeInterval(10)) == 17)
        // Con el mismo avance, antes de 2 s no se estima.
        #expect(a.segundosQueFaltan(ahora: inicio.addingTimeInterval(1)) == nil)
        // Por debajo del 5 % tampoco.
        #expect(avance(fase: .tasas(hechos: 0, total: 10)).segundosQueFaltan(ahora: inicio.addingTimeInterval(30)) == nil)
        // Terminada, no hay nada que esperar.
        let fin = avance(fase: .terminada(.init(registros: 1, aproximados: 0, planes: 0, borradores: 0)))
        #expect(fin.segundosQueFaltan(ahora: inicio.addingTimeInterval(30)) == nil)
    }

    @Test func elTextoDelTiempoPasaAMinutos() {
        #expect(CambioDeDivisaTexto.quedan(segundos: 40).contains("40"))
        #expect(CambioDeDivisaTexto.quedan(segundos: 150).contains("3"))
        #expect(!CambioDeDivisaTexto.quedan(segundos: 150).contains("150"))
    }
}
