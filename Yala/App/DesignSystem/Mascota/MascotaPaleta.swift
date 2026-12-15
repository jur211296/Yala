//
//  MascotaPaleta.swift
//  Yala
//
//  Los colores de la Gota, pasados como parámetro. COMPARTIBLE CON YalaWidgets: solo SwiftUI, sin tema ni
//  preferencias. En la app se construye desde el tema con `MascotaPaleta(tema:)` (`MascotaPaleta+Tema.swift`); en un
//  widget o en la Live Activity, con `MascotaPaleta(cuerpo:)` y el color que ese target ya tenga.
//
//  Los tonos de los objetos (la tarjeta del «?», la barra del presupuesto, la chispa) son los medidos en las maquetas
//  (`formas.py`, `estado_extra`), y no cambian con el tema: son parte del dibujo. Solo el cuerpo sigue al tema.
//

import SwiftUI

struct MascotaPaleta: Equatable, Sendable {
    /// El color del cuerpo. En la app, el acento del tema (`theme.accent`, índigo en el de fábrica).
    var cuerpo: Color
    /// Tinta de la cara (ojos, boca, cejas). Oscura fija: la cara va sobre el cuerpo de color, no sobre el fondo.
    var tinta: Color = MascotaPaleta.rgb(0x17, 0x15, 0x1F)
    /// La chispa de «lo hizo Yala IA» (ámbar).
    var chispa: Color = MascotaPaleta.rgb(0xF5, 0xA5, 0x24)
    /// La chispa pequeña de acompañamiento (turquesa de marca).
    var chispaSecundaria: Color = MascotaPaleta.rgb(0x00, 0xC2, 0xCB)
    /// Papel de los objetos (tarjeta del «?», sobre, papelito): blanco, con su borde.
    var papel: Color = .white
    var bordePapel: Color = MascotaPaleta.rgb(0xD9, 0xD5, 0xEA)
    /// Trazos grises de los objetos (líneas del papel, puntos de «pensando», flecha de sincronizar).
    var trazo: Color = MascotaPaleta.rgb(0x8A, 0x87, 0xA8)
    /// Trazo gris oscuro (la nube tachada del error, la balanza).
    var trazoOscuro: Color = MascotaPaleta.rgb(0x56, 0x53, 0x6A)
    /// El «?» y la campana sobre papel.
    var marca: Color = MascotaPaleta.rgb(0x43, 0x38, 0xCA)
    /// Lo que salió bien (el ✓ del primer registro, el «0» de cuentas claras). Nunca va solo: lleva su signo.
    var exito: Color = MascotaPaleta.rgb(0x0F, 0x7A, 0x4B)
    /// El desborde del presupuesto pasado. Ámbar, nunca rojo.
    var desborde: Color = MascotaPaleta.rgb(0xF5, 0x9E, 0x0B)
    /// El carril de la barra del presupuesto.
    var carril: Color = MascotaPaleta.rgb(0xE3, 0xDF, 0xD6)
    /// La píldora «PRO».
    var proFondo: Color = MascotaPaleta.rgb(0x16, 0x15, 0x2B)
    var proTexto: Color = MascotaPaleta.rgb(0xF5, 0xC4, 0x51)
    /// Las estrellas del hito (cuatro colores de la marca).
    var hitoRosa: Color = MascotaPaleta.rgb(0xFF, 0x4F, 0xA8)

    /// La paleta de las maquetas con el cuerpo que pidas.
    init(cuerpo: Color) {
        self.cuerpo = cuerpo
    }

    /// El índigo de las maquetas (#6063F1). Para previews y para donde no haya tema.
    static let maqueta = MascotaPaleta(cuerpo: MascotaPaleta.rgb(0x60, 0x63, 0xF1))

    static func rgb(_ r: Int, _ g: Int, _ b: Int) -> Color {
        Color(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255)
    }
}
