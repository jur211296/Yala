//
//  Avisos24ChipLista.swift
//  Yala
//
//  El chip Avisos de la Bandeja (variante B de las maquetas del 14-dic-2026): una lista agrupada por «Hoy», «Ayer»,
//  «Esta semana» y «Antes», un aviso por tarjeta como en Pendientes y Archivados (YAL-592). Cada tarjeta: ícono circular
//  del color de su nivel, título, hasta dos líneas de detalle, la cápsula del nivel y la hora. Sin leer: punto índigo y
//  un tinte muy suave. Tocarla lleva a su sitio y la deja leída; deslizarla a la
//  derecha la marca leída, a la izquierda la descarta (del todo, también). La franja «Por vencer» de Pendientes usa la
//  misma fila.
//

import SwiftUI

/// Los textos nuevos del chip. Van en `Avisos24.strings`, con el mismo lector que `Avisos24Text`.
enum Avisos24ChipTexto {
    static var porVencer: String { Avisos24Text.string("bandeja.porVencer") }
    static var leido: String { Avisos24Text.string("bandeja.leido") }

    static func dia(_ dia: DiaAviso24) -> String {
        switch dia {
        case .hoy: Avisos24Text.string("bandeja.dia.hoy")
        case .ayer: Avisos24Text.string("bandeja.dia.ayer")
        case .estaSemana: Avisos24Text.string("bandeja.dia.estaSemana")
        case .antes: Avisos24Text.string("bandeja.dia.antes")
        }
    }
}

// MARK: - La lista del chip

/// El contenido del chip Avisos. `cabecera` es lo de arriba de la Bandeja cuando se desplaza con la lista (texto de
/// accesibilidad); a tamaño normal la Bandeja la deja fija y aquí no va nada.
struct Avisos24ChipLista<Cabecera: View>: View {
    let modelo: Avisos24BandejaModelo
    let onOpen: (AvisoGuardado24) -> Void
    @ViewBuilder let cabecera: () -> Cabecera

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Lo que abre un botón del recordatorio de un préstamo (YAL-127).
    @State private var hojaPrestamo: Avisos24PrestamoHoja?

    var body: some View {
        let grupos = modelo.porDia
        Group {
            if grupos.isEmpty {
                vacio
            } else {
                List {
                    Section {
                        cabecera()
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                    ForEach(grupos) { grupo in
                        Avisos24SeccionLista(
                            titulo: Avisos24ChipTexto.dia(grupo.dia),
                            identificador: "avisos24_dia_\(grupo.dia.rawValue)",
                            avisos: grupo.avisos, ahora: modelo.ahora, onOpen: onOpen,
                            onPrestamo: { hojaPrestamo = $0 })
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .dsAnimation(DS.Animation.appear, value: grupos.map(\.avisos), reduceMotion: reduceMotion)
        .modifier(Avisos24PrestamoHojas(hoja: $hojaPrestamo))
    }

    /// «Todo al día», centrado; se desplaza con la cabecera si la lleva.
    private var vacio: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: DS.Spacing.none) {
                    cabecera()
                    Spacer(minLength: DS.Spacing.xxl)
                    YalaEmptyState(icon: "checkmark.circle", title: Avisos24Text.Bandeja.vacioTitulo,
                                   message: Avisos24Text.Bandeja.vacioCuerpo)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("avisos24_vacio")
                    Spacer(minLength: DS.Spacing.xxl)
                }
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

// MARK: - Una sección de filas dentro de una `List`

/// Una sección con su encabezado («Hoy», «Por vencer») y un aviso por tarjeta, con deslizar «Leído» a la derecha y
/// «Descartar» a la izquierda. Va dentro de una `List`: la del chip o la de Pendientes. Las tarjetas llevan el aire de
/// las de Pendientes y Archivados (YAL-592).
struct Avisos24SeccionLista: View {
    let titulo: String
    let identificador: String
    let avisos: [AvisoGuardado24]
    let ahora: Date
    let onOpen: (AvisoGuardado24) -> Void
    /// Los botones del recordatorio de un préstamo; sin él, su fila es como las demás.
    var onPrestamo: ((Avisos24PrestamoHoja) -> Void)? = nil

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        Section {
            ForEach(avisos) { aviso in
                fila(aviso)
                    .listRowInsets(EdgeInsets(top: DS.Spacing.xs, leading: DS.Spacing.lg,
                                              bottom: DS.Spacing.xs, trailing: DS.Spacing.lg))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        if !aviso.leido {
                            Button {
                                DS.Haptic.selection()
                                AvisosGuardados24Almacen.marcarLeido(aviso.id)
                            } label: {
                                Label(Avisos24ChipTexto.leido, systemImage: "checkmark.circle")
                            }
                            .tint(theme.accent)
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            DS.Haptic.warning()
                            Avisos24Envio.descartar(aviso.id)
                        } label: {
                            Label(Avisos24Text.Bandeja.descartar, systemImage: "trash")
                        }
                        // Sin tinte heredaba el blanco de la Bandeja: en oscuro, una píldora blanca vacía (YAL-593).
                        .tint(DS.Semantic.errorForeground)
                    }
            }
        } header: {
            Avisos24EncabezadoSeccion(titulo: titulo, identificador: identificador)
        }
    }

    @ViewBuilder private func fila(_ aviso: AvisoGuardado24) -> some View {
        if let onPrestamo, Avisos24Prestamo.id(de: aviso) != nil {
            Avisos24FilaPrestamo(aviso: aviso, ahora: ahora, onOpen: { onOpen(aviso) }, onHoja: onPrestamo)
        } else {
            Avisos24Fila(aviso: aviso, ahora: ahora) { onOpen(aviso) }
        }
    }
}

/// La superficie de una tarjeta de aviso; sin leer, un tinte muy suave del acento encima.
struct Avisos24Tarjeta: ViewModifier {
    let leido: Bool
    @Environment(\.yalaTheme) private var theme

    func body(content: Content) -> some View {
        let forma = RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
        content
            .background {
                ZStack {
                    forma.fill(.thCard)
                    forma.fill(theme.accent.opacity(leido ? 0 : 0.06))
                }
            }
            .clipShape(forma)
            .shadow(color: Color.black.opacity(theme.shadowOpacity), radius: 6, x: 0, y: 3)
    }
}

/// «Hoy», «Por vencer»: el encabezado de una sección de avisos, como las fechas de Pendientes y Archivados.
struct Avisos24EncabezadoSeccion: View {
    let titulo: String
    let identificador: String

    var body: some View {
        Text(titulo)
            .font(DS.Typography.subheadlineEmphasized)
            .foregroundStyle(.secondary)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(identificador)
    }
}

// MARK: - La fila

/// Un aviso en su tarjeta, con el molde de las de Pendientes (`InboxDraftRowView`): ícono circular, título, hasta dos
/// líneas de detalle y la cápsula de su nivel. Es un botón: abre su destino y lo deja leído.
struct Avisos24Fila: View {
    let aviso: AvisoGuardado24
    let ahora: Date
    /// `false` si la tarjeta la pone quien la envuelve (`Avisos24FilaPrestamo`, con sus botones dentro).
    var enTarjeta = true
    let onOpen: () -> Void

    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.amountsHidden) private var amountsHidden

    private var cuando: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = LanguageManager.resolved.locale
        formatter.unitsStyle = .short
        return formatter.localizedString(for: min(aviso.fecha, ahora), relativeTo: ahora)
    }

    /// Desde XXL: ahí, en el iPhone SE, las dos líneas junto a la hora ya cortaban el dato («Netflix · S/ 44.90 venció…»).
    private var usaAnchoEntero: Bool { dynamicTypeSize >= .xxLarge }

    var body: some View {
        if enTarjeta {
            boton.modifier(Avisos24Tarjeta(leido: aviso.leido))
        } else {
            boton
        }
    }

    private var boton: some View {
        Button(action: onOpen) {
            Group {
                if usaAnchoEntero {
                    // Con texto grande la hora baja debajo del título y el texto toma el ancho entero.
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        HStack(alignment: .center) { icono; Spacer(minLength: DS.Spacing.sm); puntoSinLeer }
                        textos
                        Text(cuando)
                            .font(DS.Typography.caption)
                            .foregroundStyle(Color(uiColor: .secondaryLabel))
                    }
                } else {
                    HStack(alignment: .center, spacing: DS.ListRow.spacing) {
                        icono
                        textos
                        VStack(alignment: .trailing, spacing: DS.Spacing.xs) {
                            HStack(spacing: DS.Spacing.xxs) {
                                Text(cuando)
                                if aviso.destino != nil {
                                    Image(systemName: "chevron.right")
                                        .font(DS.Typography.captionSmall)
                                }
                            }
                            .font(DS.Typography.caption)
                            .foregroundStyle(Color(uiColor: .tertiaryLabel))
                            .lineLimit(1)
                            puntoSinLeer
                        }
                        .fixedSize()
                    }
                }
            }
            .padding(.vertical, DS.ListRow.paddingV)
            .padding(.horizontal, DS.ListRow.paddingH)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(aviso.destino == nil ? "" : Avisos24Text.Bandeja.abrir)
        .accessibilityIdentifier("avisos24_fila_\(aviso.id)")
    }

    private var icono: some View {
        Image(systemName: aviso.tipo.icono24)
            .font(DS.Typography.label)
            .foregroundStyle(aviso.nivel.tinta(theme))
            .frame(width: DS.ListRow.iconSize, height: DS.ListRow.iconSize)
            .background(Circle().fill(aviso.nivel.fondo(theme)))
            .accessibilityHidden(true)
    }

    private var textos: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            // Lo guardado lleva su cifra; con el ojo cerrado se tapa al pintarla.
            TextoConMontos(aviso.titulo)
                .font(DS.Typography.label)
                .foregroundStyle(aviso.leido ? Color(uiColor: .secondaryLabel) : Color.primary)
                // Dos líneas: el título lleva el dato (monto, a quién, cuándo vence) y a una se cortaba.
                .lineLimit(usaAnchoEntero ? nil : 2)
                .fixedSize(horizontal: false, vertical: usaAnchoEntero)
            if !aviso.cuerpo.isEmpty {
                TextoConMontos(aviso.cuerpo)
                    .font(DS.Typography.caption)
                    .foregroundStyle(Color(uiColor: .secondaryLabel))
                    .lineLimit(usaAnchoEntero ? nil : 2)
                    .fixedSize(horizontal: false, vertical: usaAnchoEntero)
            }
            capsulaNivel
                .padding(.top, DS.Spacing.xxs)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// El nivel del aviso con la forma de la cápsula de origen de Pendientes y Archivados. VoiceOver ya lo lee en la
    /// etiqueta de la fila.
    private var capsulaNivel: some View {
        Text(aviso.nivel.nombre)
            .font(DS.Typography.captionSmall)
            .lineLimit(1)
            .foregroundStyle(.secondary)
            .padding(.horizontal, DS.Spacing.sm)
            .padding(.vertical, DS.Spacing.xxs)
            .background(Capsule().fill(Color.secondary.opacity(0.12)))
            .accessibilityHidden(true)
    }

    /// El punto índigo de lo no leído. Leído, el hueco se queda para que la hora no salte.
    private var puntoSinLeer: some View {
        Circle()
            .fill(theme.accent)
            .frame(width: DS.Spacing.sm, height: DS.Spacing.sm)
            .opacity(aviso.leido ? 0 : 1)
            .accessibilityHidden(true)
    }

    private var accessibilityLabel: String {
        var partes = [aviso.titulo]
        if !aviso.cuerpo.isEmpty { partes.append(aviso.cuerpo) }
        partes.append(cuando)
        partes.append(aviso.nivel.nombre)
        if !aviso.leido { partes.insert(Avisos24Text.Bandeja.sinLeer, at: 0) }
        let texto = partes.joined(separator: ", ")
        return amountsHidden ? AmountPrivacy.masked(in: texto) : texto
    }
}

// MARK: - El chip «Avisos» a la vista (YAL-436)

/// Cuándo la fila de chips de la Bandeja se desplaza para enseñar «Avisos». En el iPhone SE con texto grande y «De tu
/// IA» encendido, el chip empezaba fuera de la pantalla con su número de sin leer: nada decía que había avisos nuevos.
/// Solo con sin leer, al abrir o cuando el número sube; no si ya está elegido ni si el número baja (marcar leído no
/// mueve la fila bajo el dedo).
nonisolated enum Avisos24ChipALaVistaLogica {
    static func debeTraer(noLeidos: Int, antes: Int?, elegido: Bool) -> Bool {
        guard noLeidos > 0, !elegido else { return false }
        guard let antes else { return true }
        return noLeidos > antes
    }
}

/// Va en el scroll horizontal de los chips (`InboxView.filterChips`). El desplazamiento es el mínimo que deja el chip
/// entero a la vista (`scrollTo` sin ancla): si ya cabe, la fila no se mueve.
struct Avisos24ChipALaVista<ID: Hashable>: ViewModifier {
    let noLeidos: Int
    let elegido: Bool
    let proxy: ScrollViewProxy
    let id: ID

    func body(content: Content) -> some View {
        content
            .onAppear { traer(antes: nil) }
            .onChange(of: noLeidos) { antes, _ in traer(antes: antes) }
    }

    private func traer(antes: Int?) {
        guard Avisos24ChipALaVistaLogica.debeTraer(noLeidos: noLeidos, antes: antes, elegido: elegido) else { return }
        // Una vuelta del main actor después: en el primer `onAppear` la fila todavía no tiene su sitio.
        Task { @MainActor in proxy.scrollTo(id, anchor: nil) }
    }
}
