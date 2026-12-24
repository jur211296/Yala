//
//  DivisaConGota.swift
//  Yala
//
//  La Gota sentada en la tarjeta de «Convirtiendo a USD» (maqueta C2, card YAL-728): piensa con las tasas, pesa los registros
//  con la balanza, propone al guardar y celebra al final en lugar del ✓. Cancelado o sin conexión, no sale.
//

import SwiftUI

enum DivisaConGota {
    /// Cuánto se mete la Gota en la tarjeta para quedar sentada en su borde.
    static let asiento: CGFloat = 18

    static func estado(_ fase: CambioDeDivisaAvance.Fase) -> MascotaEstado? {
        switch fase {
        case .tasas: .pensando
        case .registros: .cuentaSinTomarPartido
        case .guardando: .propone
        case .terminada: .loHizo
        case .cancelada, .sinConexion: nil
        }
    }
}

extension View {
    /// Sienta la Gota en el borde de arriba de la tarjeta. Con `estado` nil la tarjeta queda como está.
    func gotaSentada(_ estado: MascotaEstado?) -> some View {
        VStack(spacing: -DivisaConGota.asiento) {
            if let estado {
                GotaDeEspera(estado: estado, lado: GotaDeEsperaLado.divisa, sigue: estado != .loHizo, luz: .cuenta)
                    .mascotaContexto(.bienvenida)
                    .zIndex(1)
            }
            self
        }
    }
}
