//
//  AvisosInteligentesReglasTests.swift
//  YalaTests
//
//  Presupuestos y avisos con IA 2.4, lote 3: las reglas de los avisos inteligentes y su tope (7 días, +25 %, segunda
//  racha), con 0 y 1 mes de historia, los umbrales al encenderlos, los bordes del silencio y que nunca van en rojo.
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct AvisosInteligentesReglasTests {

    private static let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    /// Un mes de 30 días que gasta `total` repartido igual cada día, con su límite.
    private static func mes(_ n: Int, total: Double, limite: Double = 900, dias: Int = 30) -> MesDelPresupuesto {
        let inicio = calendario.date(from: DateComponents(year: 2026, month: n, day: 1)) ?? .now
        let porDia = total / Double(dias)
        return MesDelPresupuesto(inicio: inicio, total: total,
                                 acumuladoPorDia: (1...dias).map { Double($0) * porDia }, limite: limite)
    }

    private static func entrada(gastado: Double, dia: Int, diasDelMes: Int = 31, meses: [MesDelPresupuesto],
                                limite: Double = 900, ya: Set<String> = []) -> EntradaAvisosInteligentes {
        EntradaAvisosInteligentes(limite: limite, gastado: gastado, diaDeHoy: dia, diasDelMes: diasDelMes,
                                  meses: meses, yaAvisados: ya)
    }

    private static func claves(_ a: [AvisoInteligente]) -> [String] { a.map(\.clave) }

    // MARK: - Historia

    @Test("sin ningún mes completo no sale ningún aviso inteligente (queda solo el del 100 %)")
    func sinHistoria_ninguno() {
        let a = AvisosInteligentesReglas.evaluar(Self.entrada(gastado: 880, dia: 10, meses: []))
        #expect(a.isEmpty)
    }

    @Test("con un mes: solo «a punto», y desde el 90 %")
    func unMes_soloAPuntoDesdeEl90() {
        let meses = [Self.mes(11, total: 1_500)]
        // 80 %: la predicción pasa el límite, pero con un mes no se avisa todavía.
        #expect(AvisosInteligentesReglas.evaluar(Self.entrada(gastado: 720, dia: 10, meses: meses)).isEmpty)
        // 92 %: sí, y solo «a punto».
        let a = AvisosInteligentesReglas.evaluar(Self.entrada(gastado: 828, dia: 10, meses: meses))
        #expect(Self.claves(a) == ["aPunto"])
    }

    // MARK: - A punto de pasarte

    @Test("a punto: con 7 días por delante sí, con 6 ya no")
    func aPunto_sieteDias() {
        let meses = [Self.mes(10, total: 1_200), Self.mes(11, total: 1_200)]
        let con7 = AvisosInteligentesReglas.evaluar(Self.entrada(gastado: 700, dia: 24, meses: meses))
        #expect(Self.claves(con7).contains("aPunto"))
        let con6 = AvisosInteligentesReglas.evaluar(Self.entrada(gastado: 700, dia: 25, meses: meses))
        #expect(!Self.claves(con6).contains("aPunto"))
    }

    @Test("a punto: solo si la predicción pasa el límite, y propone su cifra redondeada")
    func aPunto_soloSiPasa() {
        let meses = [Self.mes(10, total: 600), Self.mes(11, total: 600)]
        #expect(!Self.claves(AvisosInteligentesReglas.evaluar(Self.entrada(gastado: 200, dia: 10, meses: meses)))
            .contains("aPunto"))
        let pasa = AvisosInteligentesReglas.evaluar(Self.entrada(gastado: 612.40, dia: 14, meses: [
            Self.mes(10, total: 1_100), Self.mes(11, total: 1_100)]))
        guard case let .aPunto(prediccion, ajuste) = pasa.first else {
            Issue.record("No salió «a punto»: \(pasa)")
            return
        }
        #expect(prediccion > 900)
        #expect(ajuste == SugerenciaDeLimite.redondear(prediccion))
    }

    @Test("a punto: uno por presupuesto y período")
    func aPunto_uno() {
        let meses = [Self.mes(10, total: 1_200), Self.mes(11, total: 1_200)]
        let a = AvisosInteligentesReglas.evaluar(Self.entrada(gastado: 700, dia: 15, meses: meses, ya: ["aPunto"]))
        #expect(!Self.claves(a).contains("aPunto"))
    }

    @Test("a punto: ya pasado el límite no avisa (es el aviso del 100 % de siempre)")
    func aPunto_yaPasado() {
        let meses = [Self.mes(10, total: 1_200), Self.mes(11, total: 1_200)]
        let a = AvisosInteligentesReglas.evaluar(Self.entrada(gastado: 950, dia: 15, meses: meses))
        #expect(!Self.claves(a).contains("aPunto"))
    }

    // MARK: - Ritmo alto

    @Test("ritmo alto: +25 % sobre lo normal a esta altura sí; +23 % no")
    func ritmoAlto_veinticincoPorCiento() {
        // Normal a día 10: 300. Límite alto para que «a punto» no se cuele, y meses fuera de su límite de entonces para
        // que tampoco salga la buena racha.
        let meses = [Self.mes(10, total: 900, limite: 800), Self.mes(11, total: 900, limite: 800)]
        let sube = AvisosInteligentesReglas.evaluar(Self.entrada(gastado: 375, dia: 10, meses: meses, limite: 5_000))
        #expect(Self.claves(sube) == ["ritmoAlto"])
        let casi = AvisosInteligentesReglas.evaluar(Self.entrada(gastado: 369, dia: 10, meses: meses, limite: 5_000))
        #expect(casi.isEmpty)
    }

    @Test("ritmo alto: uno al mes, y no el mismo mes que «a punto»")
    func ritmoAlto_tope() {
        let meses = [Self.mes(10, total: 900, limite: 800), Self.mes(11, total: 900, limite: 800)]
        let ya = AvisosInteligentesReglas.evaluar(Self.entrada(gastado: 400, dia: 10, meses: meses, limite: 5_000,
                                                               ya: ["ritmoAlto"]))
        #expect(ya.isEmpty)
        let conAPunto = AvisosInteligentesReglas.evaluar(Self.entrada(gastado: 400, dia: 10, meses: meses, limite: 5_000,
                                                                      ya: ["aPunto"]))
        #expect(conAPunto.isEmpty)
    }

    // MARK: - Buena racha

    @Test("buena racha: los dos últimos meses dentro de su límite; con uno fuera, no")
    func buenaRacha() {
        let dentro = [Self.mes(9, total: 2_000), Self.mes(10, total: 800), Self.mes(11, total: 850)]
        #expect(Self.claves(AvisosInteligentesReglas.evaluar(
            Self.entrada(gastado: 10, dia: 2, meses: dentro))).contains("buenaRacha"))
        let unoFuera = [Self.mes(10, total: 950), Self.mes(11, total: 850)]
        #expect(!Self.claves(AvisosInteligentesReglas.evaluar(
            Self.entrada(gastado: 10, dia: 2, meses: unoFuera))).contains("buenaRacha"))
        #expect(!Self.claves(AvisosInteligentesReglas.evaluar(
            Self.entrada(gastado: 10, dia: 2, meses: dentro, ya: ["buenaRacha"]))).contains("buenaRacha"))
    }

    @Test("buena racha: cada mes se juzga con el límite que tenía entonces")
    func buenaRacha_limiteDeEntonces() {
        // Octubre gastó 1,000 con un límite de entonces de 1,100: dentro, aunque hoy el límite sea 900.
        let meses = [Self.mes(10, total: 1_000, limite: 1_100), Self.mes(11, total: 850)]
        #expect(Self.claves(AvisosInteligentesReglas.evaluar(
            Self.entrada(gastado: 10, dia: 2, meses: meses))).contains("buenaRacha"))
    }

    // MARK: - Redondeo, umbrales, nivel y silencio

    @Test("la cifra propuesta se redondea hacia arriba, igual en todos lados")
    func redondeo() {
        #expect(SugerenciaDeLimite.redondear(1_160) == 1_200)
        #expect(SugerenciaDeLimite.redondear(1_040) == 1_050)
        #expect(SugerenciaDeLimite.redondear(1_050) == 1_050)
        #expect(SugerenciaDeLimite.redondear(143) == 150)
        #expect(SugerenciaDeLimite.redondear(.nan) == 0)
    }

    @Test("al encender los inteligentes se quitan 50, 75 y 90 %; el 100 % se queda; apagados, nada cambia")
    func umbrales() {
        let todos: Set<Int> = [50, 75, 90, 100]
        #expect(AvisosInteligentesAjuste.umbralesEfectivos(todos, inteligentesEncendidos: true) == [100])
        #expect(AvisosInteligentesAjuste.umbralesEfectivos(todos, inteligentesEncendidos: false) == todos)
        #expect(AvisosInteligentesMotor.aplicaA(periodType: "monthly", encendidos: true))
        #expect(!AvisosInteligentesMotor.aplicaA(periodType: "weekly", encendidos: true))
        #expect(!AvisosInteligentesMotor.aplicaA(periodType: "monthly", encendidos: false))
    }

    @Test("nunca en rojo: «a punto» y «ritmo alto» son Te conviene saber, «buena racha» Para tu registro; solo suena «a punto»")
    func nivelYSonido() {
        #expect(TipoAviso24.presupuestoAPunto.nivel == .saber)
        #expect(TipoAviso24.presupuestoRitmoAlto.nivel == .saber)
        #expect(TipoAviso24.presupuestoBuenaRacha.nivel == .registro)
        #expect(TipoAviso24.presupuestoAPunto.suena)
        #expect(!TipoAviso24.presupuestoRitmoAlto.suena)
        #expect(!TipoAviso24.presupuestoBuenaRacha.suena)
        for t in [TipoAviso24.presupuestoAPunto, .presupuestoRitmoAlto, .presupuestoBuenaRacha] {
            #expect(t.interruptor == .presupuesto)
            #expect(t.seGuardaEnAvisos)
        }
    }

    private static func hora(_ h: Int, _ m: Int) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: h, minute: m)) ?? .now
    }

    @Test("«a punto» respeta el silencio de 22:00 a 7:00: 21:59 suena, 22:00 y 6:59 se aplazan, 7:00 suena",
          arguments: [(21, 59, true), (22, 0, false), (6, 59, false), (7, 0, true)])
    func silencio(h: Int, m: Int, sueña: Bool) {
        let d = DecidirAviso24.decidir(.presupuestoAPunto, ajustes: .deFabrica, ahora: Self.hora(h, m),
                                       calendar: Self.calendario)
        if sueña {
            #expect(d == .ahora(.activo))
        } else {
            guard case .aplazado = d else {
                Issue.record("A las \(h):\(m) debía aplazarse: \(d)")
                return
            }
        }
    }

    @Test("con el interruptor de presupuestos apagado no sale ninguno")
    func interruptorApagado() {
        var ajustes = Ajustes24.deFabrica
        ajustes.interruptores[.presupuesto] = false
        for t in [TipoAviso24.presupuestoAPunto, .presupuestoRitmoAlto, .presupuestoBuenaRacha] {
            #expect(DecidirAviso24.decidir(t, ajustes: ajustes, ahora: Self.hora(12, 0), calendar: Self.calendario)
                    == .noSeManda)
        }
    }

    // MARK: - Predicción mínima

    @Test("la predicción no usa los meses aislados, y sin meses no predice")
    func prediccion() {
        let p = PrediccionPorHistoria()
        #expect(p.cierre(EntradaPrediccion(gastado: 100, diaDeHoy: 10, diasDelMes: 30, meses: [])) == nil)
        let normales = [Self.mes(7, total: 900), Self.mes(8, total: 900), Self.mes(9, total: 900)]
        let conAislado = normales + [Self.mes(10, total: 9_000)]
        let a = p.cierre(EntradaPrediccion(gastado: 300, diaDeHoy: 10, diasDelMes: 30, meses: normales))
        let b = p.cierre(EntradaPrediccion(gastado: 300, diaDeHoy: 10, diasDelMes: 30, meses: conAislado))
        #expect(a?.cifra == b?.cifra)
        #expect(abs((a?.cifra ?? 0) - 900) < 0.01)
    }
}
