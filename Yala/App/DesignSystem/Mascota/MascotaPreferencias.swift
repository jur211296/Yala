//
//  MascotaPreferencias.swift
//  Yala
//
//  La única pregunta que hacen las piezas antes de pintar la mascota: «¿se muestra aquí?». Solo en la app (lee
//  `AppPreferences`); la regla pura es `MascotaReglas.muestra`, que sí se comparte.
//
//  Los interruptores viven en `AppPreferences` (`mascotaVisible`, `mascotaEnVacios`, `mascotaEnPresupuestos`,
//  `mascotaEnGrupos`), encendidos de fábrica. La pantalla de Ajustes › Personalización › Yala IA es de otra pieza
//  (vacíos-errores-ajustes).
//

import Foundation

extension AppPreferences {
    /// ¿Se muestra la mascota en este sitio? La maestra apaga todo; los sitios con interruptor propio (vacíos, errores
    /// y carga; presupuestos e hitos; Grupos) miran además el suyo. La IA misma, el (i), la bienvenida, Pro y los avisos
    /// solo miran la maestra.
    func muestraMascota(en sitio: MascotaSitio) -> Bool {
        MascotaReglas.muestra(
            en: sitio,
            maestra: mascotaVisible,
            vaciosErroresCarga: mascotaEnVacios,
            presupuestosHitos: mascotaEnPresupuestos,
            grupos: mascotaEnGrupos
        )
    }
}
