//
//  AsistenteCreacionView.swift
//  Yala
//
//  El contenedor de los asistentes de creación: una pregunta por pantalla para crear algo que se hace pocas veces y
//  trae jerga (presupuesto primero; después pago planificado, grupo, cuenta y favorito). Referencia de UI:
//  `docs/design/referencias/2026-09-15-flujo-por-pasos-cancelar-suscripcion.jpg` (progreso arriba, una pregunta grande,
//  un solo botón abajo).
//
//  Qué pinta (y por eso un asistente nuevo no lo vuelve a escribir):
//   · Arriba, siempre a la vista: la X, lo que se crea («Nuevo presupuesto») con «Paso 2 de 6», «Usar formulario» y los
//     tramos (`MascotaPreguntaCabecera`).
//   · La tarjeta de lo que se crea, llenándose, y debajo la Gota que pregunta (`MascotaPregunta`, card YAL-726).
//   · Al crear, la Gota celebra y la hoja se cierra sola. Con la mascota apagada se cierra en el acto.
//   · Abajo, una sola fila: Atrás (círculo con flecha, desde la segunda pregunta) y el botón principal ancho
//     («Siguiente»; en la última, el verbo de crear). Nunca un botón debajo del otro, a ningún tamaño de letra.
//   · La X y el gesto de bajar la hoja, con algo respondido, preguntan antes de descartar (`Descartar` / `Seguir`).
//
//  Cómo se usa en un asistente nuevo (molde: `Presupuesto/AsistentePresupuestoView.swift`):
//   1. Un `enum` de pasos y una función pura que da los que tocan con lo respondido (las preguntas que dependen de otra
//      entran y salen de la lista). La lógica, sin vista, en un `nonisolated enum` con tests.
//   2. Lo respondido vive en un `@Observable` que crea QUIEN PRESENTA la hoja y que se tira en su `onDismiss`, con un
//      `AsistenteCreacionNavegador` dentro (regla de `swiftui-ds.md`: el contenido de una hoja puede rehacerse y
//      perder su `@State`). Cada pregunta llega con el valor sugerido ya elegido: «Siguiente» siempre sirve.
//   3. La vista del asistente monta este contenedor, le da en `tarjeta` la de lo que se crea y pone en `contenido` la
//      respuesta de cada pregunta, con las piezas
//      de `AsistenteCreacionPiezas.swift` (opción marcable, tarjeta, fila del resumen).
//   4. «Usar formulario» cambia el contenido de LA MISMA hoja al formulario de siempre con lo respondido pasado
//      (nunca cierra una hoja para abrir otra), y el formulario abierto así pregunta también antes de descartar.
//   5. El resumen es la última pregunta: cada respuesta se toca para cambiarla (`navegador.cambiar(_:desde:)`) y el
//      botón principal crea; al guardar, `navegador.terminar()`. Editar algo que ya existe sigue abriendo el formulario.
//   Textos del contenedor: `asistente.*` en `AsistentePresupuesto.strings` (los 16 idiomas); los del asistente, en su
//   propia tabla o con prefijo propio. Ids de XCUITest fijos: `asistente_close`, `asistente_use_form`, `asistente_back`,
//   `asistente_next`, `asistente_progress`, `asistente_question`, `asistente_discard_confirm`, `asistente_discard_keep`.
//

import SwiftUI

struct AsistenteCreacionView<Tarjeta: View, Contenido: View>: View {
    /// El título de la barra: lo que se está creando («Nuevo presupuesto»).
    let titulo: String
    let pregunta: String
    let detalle: String?
    /// La pregunta actual, desde 0, y cuántas hay con lo respondido.
    let indice: Int
    let total: Int
    /// Cambia con cada pregunta: la nueva se funde y el scroll vuelve arriba.
    let identidad: String
    let tituloPrincipal: String
    let puedeSeguir: Bool
    let puedeRetroceder: Bool
    /// Hay algo respondido: la X y el gesto de bajar preguntan antes de cerrar.
    let tieneRespuestas: Bool
    /// El título del aviso de descartar («¿Descartar este presupuesto?»).
    let tituloDescartar: String
    var ocupado: Bool = false
    /// Lo que dice la Gota al crear; `nil` mientras no se haya creado.
    var celebracion: String? = nil
    let alSeguir: () -> Void
    let alRetroceder: () -> Void
    let alUsarFormulario: () -> Void
    let alCerrar: () -> Void
    /// Lo que se crea, con lo respondido hasta ahora: a la vista en todas las preguntas.
    @ViewBuilder let tarjeta: () -> Tarjeta
    @ViewBuilder let contenido: () -> Contenido

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(AppPreferences.self) private var appPreferences
    @State private var preguntaDescartar = false

    private var avance: MascotaPreguntaAvance {
        MascotaPreguntaAvance(indice: indice, total: total, terminado: celebra)
    }

    /// Lo que se ve debajo de la tarjeta: cambia con cada pregunta y al celebrar.
    private var vista: String { celebra ? "creado" : identidad }

    /// Creado y con la Gota a la vista: sin ella no hay nada que enseñar y la hoja se cierra en el acto.
    private var celebra: Bool {
        celebracion != nil && MascotaPreguntaLogic.seVe(muestraMascota: appPreferences.muestraMascota(en: .bienvenida),
                                                        tipoDeLetra: dynamicTypeSize)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                        tarjeta()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id("asistente_top")
                        cuerpo
                            .id(vista)
                        // La nueva se funde y la anterior se va en el acto: fundidas las dos, se leían una encima de la
                        // otra (`swiftui-ds.md`, «Un Text que cambia de valor con animación se funde con el anterior»).
                        .transition(.asymmetric(insertion: .opacity, removal: .identity))
                    }
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.top, DS.Spacing.sm)
                    .padding(.bottom, DS.Spacing.xl)
                    .readableColumn()
                    .animation(reduceMotion ? nil : DS.Animation.appear, value: vista)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: vista) { _, _ in proxy.scrollTo("asistente_top", anchor: .top) }
            }
            .safeAreaBar(edge: .top, spacing: DS.Spacing.none) { cabecera }
            .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) {
                if !celebra { botones }
            }
            .yalaScreenBackground(.subtle)
            // El título y los botones van en la cabecera, no en la barra del sistema: ahí, con «Usar formulario» al lado,
            // el título se cortaba («Nuevo presupue…»). En la cabecera baja de línea.
            .toolbar(.hidden, for: .navigationBar)
        }
        .onSheetDismissAttempt(isActive: tieneRespuestas && celebracion == nil) { preguntaDescartar = true }
        .task(id: celebracion) { await cerrarAlCelebrar() }
        // «Seguir» es la salida segura y va como `.cancel` (siempre al final en una alerta).
        .alert(tituloDescartar, isPresented: $preguntaDescartar) {
            Button(AsistenteCreacionTexto.descartar, role: .destructive, action: alCerrar)
                .accessibilityIdentifier("asistente_discard_confirm")
            Button(AsistenteCreacionTexto.seguir, role: .cancel) {}
                .accessibilityIdentifier("asistente_discard_keep")
        } message: {
            Text(AsistenteCreacionTexto.descartarMensaje)
        }
    }

    private var cabecera: some View {
        MascotaPreguntaCabecera(
            titulo: titulo,
            subtitulo: AsistenteCreacionTexto.pasoDe(avance.actual, avance.total),
            avance: avance,
            etiqueta: "\(titulo), \(AsistenteCreacionTexto.pasoDe(avance.actual, avance.total))",
            identificador: "asistente_progress"
        ) {
            MascotaPreguntaBotonCabecera(icono: "xmark", etiqueta: L10n.Action.close, accion: cerrar)
                .accessibilityIdentifier("asistente_close")
        } lateral: {
            if !celebra {
                MascotaPreguntaBotonTexto(titulo: AsistenteCreacionTexto.usarFormulario, accion: alUsarFormulario)
                    .accessibilityHint(AsistenteCreacionTexto.usarFormularioPista)
                    .accessibilityIdentifier("asistente_use_form")
            }
        }
        .readableColumn()
    }

    @ViewBuilder
    private var cuerpo: some View {
        if celebra, let celebracion {
            MascotaPreguntaFinal(titulo: celebracion, identificador: "asistente_creado")
        } else {
            VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                encabezado
                contenido()
            }
        }
    }

    /// La celebración se ve un momento y la hoja se cierra sola. Si la persona la baja antes, la tarea se cancela.
    private func cerrarAlCelebrar() async {
        guard celebracion != nil else { return }
        if celebra {
            do {
                try await Task.sleep(for: .seconds(MascotaPreguntaLogic.duracionCelebracion))
            } catch {
                return
            }
        }
        alCerrar()
    }

    /// El resumen es siempre la última pregunta: ahí la Gota propone.
    private var encabezado: some View {
        MascotaPregunta(
            momento: indice + 1 >= total ? .resumen : .pregunta,
            pregunta: pregunta, detalle: detalle, identidad: identidad, identificador: "asistente_question"
        )
    }

    /// Atrás y el botón principal en la MISMA fila: Atrás es un círculo, así que cabe también a AX5.
    private var botones: some View {
        HStack(spacing: DS.Spacing.sm) {
            if puedeRetroceder {
                Button(action: alRetroceder) {
                    Image(systemName: "chevron.left")
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)
                        .frame(width: 52, height: 52)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel(L10n.Action.back)
                .accessibilityIdentifier("asistente_back")
            }
            YalaPrimaryButton(
                tituloPrincipal,
                isDisabled: !puedeSeguir,
                isLoading: ocupado,
                keepsDisabledToneInBar: true,
                action: alSeguir
            )
            .accessibilityIdentifier("asistente_next")
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.bottom, DS.Spacing.sm)
        .readableColumn()
    }

    private func cerrar() {
        if tieneRespuestas, celebracion == nil {
            preguntaDescartar = true
        } else {
            alCerrar()
        }
    }
}

// MARK: - Textos del contenedor

/// Los textos del contenedor y de los asistentes, de la tabla `AsistentePresupuesto` con el idioma de la app (variante →
/// padre → main → la clave), como `ReusarRegistroText`.
enum AsistenteCreacionTexto {
    static let tabla = "AsistentePresupuesto"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        var value = resolution.bundle.localizedString(forKey: key, value: sentinel, table: tabla)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: key, value: sentinel, table: tabla)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: key, value: sentinel, table: tabla)
        }
        return value == sentinel ? key : value
    }

    static func format(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    static var usarFormulario: String { string("asistente.useForm") }
    static var usarFormularioPista: String { string("asistente.useFormHint") }
    static func pasoDe(_ paso: Int, _ total: Int) -> String { format("asistente.stepOf", paso, total) }
    static var descartarMensaje: String { string("asistente.discard.message") }
    static var descartar: String { string("asistente.discard.confirm") }
    static var seguir: String { string("asistente.discard.keep") }
    static var cambiarPista: String { string("asistente.changeHint") }
}
