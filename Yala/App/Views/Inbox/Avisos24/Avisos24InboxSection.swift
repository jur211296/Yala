//
//  Avisos24InboxSection.swift
//  Yala
//
//  Bandeja › Avisos: lo que la Bandeja sabe de sus avisos (el chip Avisos y la franja «Por vencer» de Pendientes, variante
//  B del 14-dic-2026). Lee el archivo del App Group y se repinta cuando cambia. La franja tiene aquí su forma sin `List`,
//  para la Bandeja vacía.
//

import SwiftUI

/// Lo que la Bandeja necesita saber de sus avisos.
@MainActor
@Observable
final class Avisos24BandejaModelo {
    private(set) var avisos: [AvisoGuardado24] = []
    private(set) var ahora = Date.now

    /// El número del chip Avisos: sus no leídos, sin los vencimientos.
    var noLeidosDelChip: Int { AvisosGuardados24Logica.noLeidosDelChip(avisos) }
    /// Los no leídos del chip, para «Marcar todo como leído».
    var idsSinLeerDelChip: Set<String> {
        Set(AvisosGuardados24Logica.delChip(avisos).filter { !$0.leido }.map(\.id))
    }
    /// La lista del chip, por día.
    var porDia: [GrupoDiaAviso24] { AvisosGuardados24Logica.porDia(avisos, ahora: ahora) }
    /// La franja «Por vencer» de Pendientes.
    var porVencer: [AvisoGuardado24] { AvisosGuardados24Logica.porVencer(avisos) }

    func cargar() {
        ahora = .now
        let nuevos = AvisosGuardados24Almacen.leer(ahora: ahora)
        if nuevos != avisos { avisos = nuevos }
    }

    /// Recoge lo que iOS entregó sin pasar por la app y vuelve a leer.
    func recogerYCargar() async {
        await Avisos24Envio.recogerEntregados()
        cargar()
    }
}

/// «Por vencer» fuera de una `List` (Pendientes sin borradores): el mismo bloque, sin deslizar.
struct Avisos24PorVencerBloque: View {
    let modelo: Avisos24BandejaModelo
    let onOpen: (AvisoGuardado24) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let avisos = modelo.porVencer
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Avisos24EncabezadoSeccion(titulo: Avisos24ChipTexto.porVencer, identificador: "avisos24_por_vencer")
            VStack(spacing: DS.Spacing.none) {
                ForEach(Array(avisos.enumerated()), id: \.element.id) { indice, aviso in
                    Avisos24Fila(aviso: aviso, ahora: modelo.ahora) { onOpen(aviso) }
                        .background(Avisos24FondoFila(leido: aviso.leido, esPrimera: indice == 0,
                                                      esUltima: indice == avisos.count - 1))
                        .transition(.opacity)
                }
            }
        }
        .dsAnimation(DS.Animation.appear, value: avisos.map(\.id), reduceMotion: reduceMotion)
        .accessibilityElement(children: .contain)
    }
}
