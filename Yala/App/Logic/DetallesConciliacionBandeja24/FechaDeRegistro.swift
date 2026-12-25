//
//  FechaDeRegistro.swift
//  Yala
//
//  La fecha con la que se guarda un registro (card YAL-747). Los períodos son intervalos cerrados que acaban a las
//  23:59:59 en punto y el siguiente empieza a las 00:00 (`DetailPeriod.dateInterval` y unos setenta sitios más): lo
//  apuntado entre medias no caía en ninguno, y en un cierre de mes se perdía para siempre. El segundo de menos evita contar
//  dos veces lo fechado a medianoche, así que no se toca: se ajusta la fecha al guardar, no los períodos.
//
//  Yala web hace lo mismo (`instanteGuardable`, `webapp/src/worker/escrituraMovimientos.ts`).
//

import Foundation

enum FechaDeRegistro {
    /// La misma fecha; si cae después de las 23:59:59 en punto de su día, las 23:59:59.
    static func guardable(_ fecha: Date, calendar: Calendar = .current) -> Date {
        guard let manana = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: fecha)),
              let cierre = calendar.date(byAdding: .second, value: -1, to: manana) else { return fecha }
        return min(fecha, cierre)
    }
}
