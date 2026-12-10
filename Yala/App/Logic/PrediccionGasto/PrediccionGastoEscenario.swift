//
//  PrediccionGastoEscenario.swift
//  Yala
//
//  El escenario de las maquetas de «Presupuestos y avisos con IA» 2.4: Comida fuera, S/ 900 al mes, S/ 612.40 gastados
//  al 14 de diciembre (con una cena de S/ 186.00 el día 6), los viernes y sábados pesando cerca del 58 %. Lo usan la
//  semilla de XCUITest (`PrediccionGastoSiembra`) y los tests del motor: así la prueba de «más cerca del cierre real que
//  la línea recta» mide el mismo dinero que las capturas.
//
//  Cada día gasta lo mismo según sea viernes o sábado (66.40) o no (16.08), a escala de cada mes; con 3 meses o más de
//  historia, el antepenúltimo trae un gasto aislado de S/ 3,000.00 (una cena de aniversario) que no se repite.
//

import Foundation

enum PrediccionGastoEscenario {
    struct Gasto: Equatable {
        let fecha: Date
        let importe: Double
        let nota: String
    }

    static let limite: Double = 900
    static let diaPesado: Double = 66.40
    static let diaLigero: Double = 16.08
    static let cena: Double = 186.00
    static let diaDeLaCena = 6
    static let aislado: Double = 3_000.00
    /// Cada mes de la historia gasta a esta escala (el mes anterior, el primero), para que los meses no sean idénticos.
    static let escalas: [Double] = [1.0, 0.96, 1.04, 0.98, 1.02, 0.97, 1.03, 1.0, 0.99, 1.01, 0.95, 1.05]

    /// Lo gastado de cada día de `mes` hasta `hastaDia` incluido, a `escala`.
    static func dias(mes: Date, hastaDia: Int, escala: Double, calendar: Calendar) -> [Gasto] {
        (1...max(1, hastaDia)).compactMap { dia in
            guard let dia0 = calendar.date(byAdding: .day, value: dia - 1, to: mes),
                  let fecha = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: dia0) else { return nil }
            let semana = calendar.component(.weekday, from: fecha)
            let pesado = semana == 6 || semana == 7
            let importe = ((pesado ? diaPesado : diaLigero) * escala * 100).rounded() / 100
            return Gasto(fecha: fecha, importe: importe, nota: pesado ? "Cena con amigos" : "Almuerzo")
        }
    }

    /// Los gastos del escenario: `meses` meses completos de historia y el mes en curso hasta `hoy` (con la cena del 6).
    static func gastos(hoy: Date, meses: Int, calendar: Calendar) -> [Gasto] {
        guard let inicio = calendar.dateInterval(of: .month, for: hoy)?.start else { return [] }
        var result: [Gasto] = []
        for atras in stride(from: meses, through: 1, by: -1) {
            guard let mes = calendar.date(byAdding: .month, value: -atras, to: inicio),
                  let dias = calendar.range(of: .day, in: .month, for: mes)?.count else { continue }
            result += self.dias(mes: mes, hastaDia: dias, escala: escalas[(atras - 1) % escalas.count], calendar: calendar)
            if meses >= 3, atras == 3,
               let dia = calendar.date(byAdding: .day, value: 11, to: mes),
               let fecha = calendar.date(bySettingHour: 21, minute: 0, second: 0, of: dia) {
                result.append(Gasto(fecha: fecha, importe: aislado, nota: "Cena de aniversario"))
            }
        }
        result += Self.mesEnCurso(hoy: hoy, hastaFinDeMes: false, calendar: calendar)
        return result
    }

    /// El mes en curso: hasta hoy, o hasta fin de mes (el cierre real con el que se compara la predicción).
    static func mesEnCurso(hoy: Date, hastaFinDeMes: Bool, calendar: Calendar) -> [Gasto] {
        guard let mes = calendar.dateInterval(of: .month, for: hoy)?.start,
              let diasDelMes = calendar.range(of: .day, in: .month, for: hoy)?.count else { return [] }
        let hoyDia = calendar.component(.day, from: hoy)
        var result = dias(mes: mes, hastaDia: hastaFinDeMes ? diasDelMes : hoyDia, escala: 1, calendar: calendar)
        if hoyDia >= diaDeLaCena,
           let dia = calendar.date(byAdding: .day, value: diaDeLaCena - 1, to: mes),
           let fecha = calendar.date(bySettingHour: 21, minute: 30, second: 0, of: dia) {
            result.append(Gasto(fecha: fecha, importe: cena, nota: "Cena de cumpleaños"))
        }
        return result
    }
}
