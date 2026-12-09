//
//  Avisos24InboxSection.swift
//  Yala
//
//  Bandeja › Avisos: la sección fija arriba de la Bandeja con «AVISOS · N SIN LEER», las dos tarjetas que más importan
//  (primero lo no leído) y «Ver los N». Lee el archivo del App Group y se repinta cuando cambia.
//

import SwiftUI

/// Lo que la Bandeja necesita saber de sus avisos.
@MainActor
@Observable
final class Avisos24BandejaModelo {
    private(set) var avisos: [AvisoGuardado24] = []
    private(set) var ahora = Date.now

    var noLeidos: Int { AvisosGuardados24Logica.noLeidos(avisos) }
    var destacados: [AvisoGuardado24] { AvisosGuardados24Logica.destacados(avisos) }
    var hayAvisos: Bool { !avisos.isEmpty }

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

struct Avisos24InboxSection: View {
    let modelo: Avisos24BandejaModelo
    let onOpen: (AvisoGuardado24) -> Void
    let onSeeAll: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text(Avisos24Text.Bandeja.encabezado(noLeidos: modelo.noLeidos).uppercased())
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(Color(uiColor: .secondaryLabel))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("avisos24_encabezado")
                Spacer(minLength: DS.Spacing.sm)
                if modelo.avisos.count > AvisosGuardados24Logica.enLaBandeja {
                    // Los 44 pt dentro de la etiqueta: fuera del botón no agrandan la zona de toque.
                    Button(action: onSeeAll) {
                        Text(Avisos24Text.Bandeja.verTodos(modelo.avisos.count))
                            .font(DS.Typography.subheadlineEmphasized)
                            .foregroundStyle(.thAccentText)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("avisos24_ver_todos")
                }
            }
            ForEach(modelo.destacados) { aviso in
                Avisos24Card(aviso: aviso, ahora: modelo.ahora,
                             onOpen: { onOpen(aviso) },
                             onDiscard: { Avisos24Envio.descartar(aviso.id) })
                    .transition(.opacity)
            }
        }
        .dsAnimation(DS.Animation.appear, value: modelo.destacados.map(\.id), reduceMotion: reduceMotion)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("avisos24_seccion")
    }
}

/// «Ver los N»: todos los avisos de los últimos 30 días, con «Marcar todo como leído».
struct Avisos24ListView: View {
    let modelo: Avisos24BandejaModelo
    let onOpen: (AvisoGuardado24) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: DS.Spacing.md) {
                    ForEach(modelo.avisos) { aviso in
                        Avisos24Card(aviso: aviso, ahora: modelo.ahora,
                                     onOpen: { onOpen(aviso) },
                                     onDiscard: { Avisos24Envio.descartar(aviso.id) })
                    }
                }
                .padding(DS.Spacing.lg)
                .readableColumn()
                .dsAnimation(DS.Animation.appear, value: modelo.avisos.map(\.id), reduceMotion: reduceMotion)
            }
            .overlay {
                if modelo.avisos.isEmpty {
                    YalaEmptyState(icon: "checkmark.circle", title: Avisos24Text.Bandeja.vacioTitulo,
                                   message: Avisos24Text.Bandeja.vacioCuerpo)
                }
            }
            .yalaScreenBackground(.subtle)
            .navigationTitle(Avisos24Text.Bandeja.titulo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarTextButton(Avisos24Text.Bandeja.listo) { dismiss() }
                        .accessibilityIdentifier("avisos24_listo")
                }
                if modelo.noLeidos > 0 {
                    ToolbarItem(placement: .topBarTrailing) {
                        YalaToolbarTextButton(Avisos24Text.Bandeja.marcarLeidos) {
                            AvisosGuardados24Almacen.marcarTodosLeidos()
                        }
                        .accessibilityIdentifier("avisos24_marcar_leidos")
                    }
                }
            }
        }
    }
}
