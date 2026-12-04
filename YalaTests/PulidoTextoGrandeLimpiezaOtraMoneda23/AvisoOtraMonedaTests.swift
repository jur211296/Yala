//
//  AvisoOtraMonedaTests.swift
//  YalaTests
//
//  Pulido 2.3 (30-nov-2026), punto 6: el aviso que evita la notificación doble sigue la regla de la Bandeja para un
//  cargo en otra moneda (opción A de Jürgen, 29-nov): se une solo con la tasa EXACTA del día y ±1 %; si no, se pregunta.
//  La extensión no abre SwiftData: la app deja en el resumen una tabla con las tasas exactas de los días de los
//  pendientes (`ResumenBandeja.tasas`) y la extensión llama a la MISMA `InboxMatchLogic.decide` con esas tasas.
//
//  Lo que fija:
//  - tasa exacta y ≤1 % → un aviso (texto de unión); tasa aproximada, >1 % o sin tasa → dos avisos (texto de siempre);
//  - la app solo escribe tasas exactas, de los días de los pendientes, y un resumen sin tabla se sigue leyendo;
//  - el veredicto del aviso es el de la Bandeja con las mismas tasas (paridad).
//

import Foundation
import Testing
@testable import Yala

@Suite("Pulido 2.3 · aviso sin duplicar con otra moneda")
@MainActor
struct AvisoOtraMonedaTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }()

    private func dia(_ hora: Int, _ minuto: Int = 0, dia: Int = 28) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: dia, hour: hora, minute: minuto))!
    }

    private let cuenta = UUID()

    /// S/ 69.00 en Benino por Apple Pay a las 13:05, tarjeta ****9523.
    private func consumoApplePay() -> ResumenBandeja.Consumo {
        .init(clave: "k-applepay", miembros: [
            .init(fuente: "applePay", importe: -69, moneda: "PEN", fecha: dia(13, 5), conHora: true,
                  cuenta: cuenta, ultimos4: "9523", comercio: "Benino"),
        ])
    }

    /// El correo del banco del mismo cargo, en dólares.
    private func correoUSD(_ importe: Double) -> NotificacionSinDuplicar.Llegada {
        .init(fuente: .bankEmail, importe: importe, moneda: "USD", fecha: dia(12), conHora: false, cuenta: nil,
              ultimos4: "9523", comercio: "BENINO MIRAFLORES", referencia: "mail-usd")
    }

    /// La tabla que escribe la app con un conversor que da 3,75 soles por dólar, con la calidad pedida.
    private func tabla(exacta: Bool, factor: Decimal = 3.75) -> [ResumenBandeja.TasasDelDia] {
        AvisosDeBandeja.tablaDeTasas(consumos: [consumoApplePay()], ahora: dia(13, 6), calendar: calendar) { codigos, a, fechas in
            var salida: [Date: [String: RateFactor]] = [:]
            for fecha in fechas {
                var porCodigo: [String: RateFactor] = [:]
                for codigo in codigos where codigo == "USD" && a == "PEN" {
                    porCodigo[codigo] = RateFactor(factor: factor, quality: exacta ? .exact : .carriedForward(fromDateKey: "2026-11-27"))
                }
                salida[fecha] = porCodigo
            }
            return salida
        }
    }

    private func resumen(tasas: [ResumenBandeja.TasasDelDia]?) -> ResumenBandeja {
        ResumenBandeja(escritoEn: dia(13, 6), consumos: [consumoApplePay()], tasas: tasas)
    }

    // MARK: - Los cuatro casos del encargo

    @Test func tasaExacta_mismoImporte_unAviso() {
        // 18,40 × 3,75 = 69,00.
        #expect(NotificacionSinDuplicar.decidir(correoUSD(-18.40), resumen: resumen(tasas: tabla(exacta: true)),
                                                calendar: calendar) == .unido(clave: "k-applepay"))
    }

    @Test func tasaExacta_dentroDel1PorCiento_unAviso() {
        // 18,55 × 3,75 = 69,5625 → 0,82 %.
        #expect(NotificacionSinDuplicar.decidir(correoUSD(-18.55), resumen: resumen(tasas: tabla(exacta: true)),
                                                calendar: calendar) == .unido(clave: "k-applepay"))
    }

    @Test func tasaExacta_masDel1PorCiento_dosAvisos() {
        // 18,70 × 3,75 = 70,125 → 1,63 %: la Bandeja pregunta, el aviso sale aparte.
        #expect(NotificacionSinDuplicar.decidir(correoUSD(-18.70), resumen: resumen(tasas: tabla(exacta: true)),
                                                calendar: calendar) == .original)
    }

    @Test func tasaAproximada_dosAvisos() {
        let tasas = tabla(exacta: false)
        // La app no escribe una tasa aproximada: para la extensión es como no tenerla.
        #expect(tasas.allSatisfy { $0.factores["USD"] == nil })
        #expect(NotificacionSinDuplicar.decidir(correoUSD(-18.40), resumen: resumen(tasas: tasas), calendar: calendar)
            == .original)
    }

    @Test func sinTasaEnLaExtension_dosAvisos() {
        #expect(NotificacionSinDuplicar.decidir(correoUSD(-18.40), resumen: resumen(tasas: nil), calendar: calendar)
            == .original)
        #expect(NotificacionSinDuplicar.decidir(correoUSD(-18.40), resumen: resumen(tasas: []), calendar: calendar)
            == .original)
    }

    @Test func tasaDeOtroDia_dosAvisos() {
        // La tabla solo trae los días de los pendientes; un correo de otro día no encuentra tasa y no se inventa.
        let otroDia = NotificacionSinDuplicar.Llegada(
            fuente: .bankEmail, importe: -18.40, moneda: "USD", fecha: dia(12, dia: 20), conHora: false, cuenta: nil,
            ultimos4: "9523", comercio: "BENINO", referencia: "mail-otro")
        let conversor = NotificacionSinDuplicar.convertidorDeTasas(tabla(exacta: true), calendar: calendar)
        #expect(conversor(18.40, "USD", "PEN", otroDia.fecha) == nil)
        #expect(NotificacionSinDuplicar.decidir(otroDia, resumen: resumen(tasas: tabla(exacta: true)), calendar: calendar)
            == .original)
    }

    // MARK: - Misma regla que la Bandeja

    @Test func paridadConLaBandeja() throws {
        let tasas = tabla(exacta: true)
        let conversor = NotificacionSinDuplicar.convertidorDeTasas(tasas, calendar: calendar)
        let consumo = try #require(NotificacionSinDuplicar.consumption(de: consumoApplePay()))
        for importe in [-18.40, -18.55, -18.70, -19.50] {
            let llegada = correoUSD(importe)
            let candidato = try #require(NotificacionSinDuplicar.candidato(de: llegada.miembro))
            let bandeja = InboxMatchLogic.decide(candidato, pending: [consumo], rates: conversor, calendar: calendar)
            let aviso = NotificacionSinDuplicar.decidir(llegada, resumen: resumen(tasas: tasas), calendar: calendar)
            let bandejaUne: Bool
            if case .join = bandeja { bandejaUne = true } else { bandejaUne = false }
            #expect(bandejaUne == (aviso != .original), "importe \(importe)")
        }
    }

    // MARK: - Lo que escribe la app

    @Test func laTabla_traeLosDiasDelPendienteYSuVecino() {
        let tasas = tabla(exacta: true)
        let dias = Set(tasas.map(\.dia))
        #expect(dias == ["2026-11-27", "2026-11-28", "2026-11-29"])
        #expect(tasas.allSatisfy { $0.aMoneda == "PEN" && $0.factores == ["USD": 3.75] })
    }

    @Test func laTabla_ignoraPendientesViejos() {
        let viejo = ResumenBandeja.Consumo(clave: "k-viejo", miembros: [
            .init(fuente: "applePay", importe: -10, moneda: "PEN", fecha: dia(13, dia: 1), conHora: true,
                  cuenta: nil, ultimos4: nil, comercio: nil),
        ])
        var pedidas: [Date] = []
        let tasas = AvisosDeBandeja.tablaDeTasas(consumos: [viejo], ahora: dia(13, 6), calendar: calendar) { _, _, fechas in
            pedidas += fechas
            return [:]
        }
        #expect(pedidas.isEmpty)
        #expect(tasas.isEmpty)
    }

    @Test func laTabla_descartaTasasInservibles() {
        for factor: Decimal in [0, -3.75] {
            #expect(tabla(exacta: true, factor: factor).allSatisfy { $0.factores.isEmpty })
        }
    }

    @Test func unResumenSinTabla_seSigueLeyendo() throws {
        let json = #"{"version":1,"escritoEn":1764360000,"consumos":[]}"#
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        let leido = try decoder.decode(ResumenBandeja.self, from: Data(json.utf8))
        #expect(leido.tasas == nil)
    }

    @Test func laTabla_viajaPorElAppGroup() throws {
        let carpeta = FileManager.default.temporaryDirectory
            .appendingPathComponent("aviso-otra-moneda-\(UUID().uuidString)", isDirectory: true)
        defer {
            do { try FileManager.default.removeItem(at: carpeta) } catch { print("AvisoOtraMonedaTests: Error: \(error)") }
        }
        let escrito = resumen(tasas: tabla(exacta: true))
        #expect(ResumenBandejaAlmacen.escribirResumen(escrito, en: carpeta))
        #expect(ResumenBandejaAlmacen.leerResumen(en: carpeta) == escrito)
    }
}
