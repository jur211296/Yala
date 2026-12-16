//
//  BandejaEncabezadoLogica.swift
//  Yala
//
//  El encabezado compacto de la Bandeja, opción B de Jürgen (14-dic-2026; pieza 11 de la mascota «Yala IA», card YAL-457):
//  el título grande se queda con un (i) al lado, fuera «Toca ✓ para elegir varios» y el chip «N pendientes», «Seleccionar»
//  con texto arriba a la derecha y «Guardar los N listos» en una barra fija abajo, solo cuando hay listos. El texto
//  explicativo sale las tres primeras veces y después vive detrás del (i).
//
//  Aquí van solo las reglas, sin vistas, para que las pruebas las fijen sin montar la Bandeja.
//

import Foundation

enum BandejaEncabezadoLogica {

    // MARK: - El texto explicativo

    /// Cuántas aperturas de la Bandeja enseñan el texto «Aquí llega lo que Yala apuntó por ti…» debajo del título.
    static let aperturasConTexto = 3

    /// La clave de este dispositivo (sin sincronizar, como «Mostrar ayudas»): cuántas veces se abrió la Bandeja.
    static let clave = "bandeja.explicacion.aperturas"

    /// Si el texto sale en una apertura, sabiendo cuántas hubo antes.
    static func muestraTexto(aperturasPrevias: Int) -> Bool {
        aperturasPrevias < aperturasConTexto
    }

    /// Cuenta una apertura y dice si en ella sale el texto. Se llama una vez por apertura y la vista guarda la respuesta:
    /// así el texto no desaparece a mitad de la visita que lo enseña por tercera vez.
    static func registrarApertura(defaults: UserDefaults = .standard) -> Bool {
        let previas = defaults.integer(forKey: clave)
        // Pasado el tope no se sigue escribiendo: nada cambia y cada apertura dejaría una escritura de más.
        if previas < aperturasConTexto {
            defaults.set(previas + 1, forKey: clave)
        }
        return muestraTexto(aperturasPrevias: previas)
    }

    // MARK: - La barra de abajo

    /// Desde cuántos borradores listos sale «Guardar los N listos». Es el mismo umbral que tenía el botón de arriba: con
    /// uno solo se guarda deslizándolo.
    static let listosParaBarra = 2

    /// «Guardar los N listos» en la barra fija de abajo: en una lista de pendientes, fuera del modo selección y con al
    /// menos dos listos. Con la Bandeja al día, en Archivados o en Avisos no hay barra.
    static func muestraBarraGuardar(esListaDePendientes: Bool, enSeleccion: Bool, listos: Int) -> Bool {
        esListaDePendientes && !enSeleccion && listos >= listosParaBarra
    }

    // MARK: - «Seleccionar»

    /// «Seleccionar» arriba a la derecha: con borradores a la vista y fuera de Avisos, que no tiene nada que elegir.
    static func muestraSeleccionar(hayBorradores: Bool, enAvisos: Bool) -> Bool {
        hayBorradores && !enAvisos
    }
}
