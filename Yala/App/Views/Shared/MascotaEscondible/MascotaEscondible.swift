//
//  MascotaEscondible.swift
//  Yala
//
//  La Gota viva del «+» que se puede esconder (card YAL-771): empujada hacia la derecha queda recogida en el borde, a la
//  misma altura, asomando como una pestaña. Tocar la pestaña o arrastrarla hacia la izquierda la devuelve a su sitio;
//  ese toque no abre Yala IA. Se recuerda en el teléfono y vale en todas las pantallas (`@AppStorage` y no
//  `AppPreferences`: lo pidió así el encargo, y las páginas montadas se enteran a la vez).
//
//  Desde la card YAL-815, escondida se arrastra también hacia arriba y hacia abajo y recuerda su altura
//  (`MascotaAlturaLogic`), y en el Panel cuenta hasta dos veces que se la puede esconder (`MascotaBurbujaLogic`).
//
//  La monta `BotonMas` en el hueco de encima del «+». El arrastre va con prioridad sobre el botón de la Gota: en cuanto
//  el dedo se mueve, el toque se cancela y no abre nada. No toca el gesto del «+», que es otra vista.
//

import SwiftUI

struct MascotaEscondible: View {
    let opcion: BotonMasOpcion
    /// Del borde derecho del hueco del «+» al borde de la página.
    let margen: CGFloat
    /// El borde de la página no es el de la pantalla (iPhone girado, barra vertical del Duo): la pestaña cierra sus
    /// cuatro esquinas, porque a su derecha se ve el fondo.
    let bordeLibre: Bool
    /// La página, para saber hasta dónde sube la pestaña y cuánto sitio tiene el globo.
    let sitio: MascotaPagina
    /// El abanico del «+» está abierto y la mascota no se ve.
    let tapada: Bool
    let alTocar: () -> Void

    @AppStorage(MascotaEscondibleLogic.clave) private var escondida = false
    @AppStorage(MascotaAlturaLogic.clave) private var altura: Double?
    @AppStorage(MascotaBurbujaLogic.claveMostradas) private var burbujasMostradas = 0
    @AppStorage(MascotaBurbujaLogic.clavePrimeraVez) private var burbujaPrimeraVez = 0.0
    @AppStorage(MascotaBurbujaLogic.claveEscondidaAlgunaVez) private var escondidaAlgunaVez = false

    @GestureState private var arrastre: CGFloat = 0
    @GestureState private var conElDedo = false
    /// El sentido del arrastre en curso; `nil` sin dedo.
    @State private var eje: MascotaAlturaLogic.Eje?
    /// Lo que el dedo lleva la pestaña hacia arriba o abajo. No es `@GestureState`: al soltar tiene que pasar a `altura` en
    /// el mismo paso, o la pestaña daría un salto.
    @State private var arrastreVertical: CGFloat?
    /// El centro de su sitio de siempre, en la ventana.
    @State private var base: CGFloat = 0
    @State private var aviso: MascotaAviso?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.mascotaAvisaAqui) private var avisaAqui
    @Environment(\.isRootPageShown) private var paginaVisible
    @Environment(\.scenePhase) private var fase

    private var muelle: Animation { .spring(response: 0.36, dampingFraction: 0.74) }
    /// De derecha a izquierda, el «+» y la mascota van al otro lado. SwiftUI ya da la vuelta a los `offset`; al dedo, no.
    private var sentido: CGFloat { layoutDirection == .rightToLeft ? -1 : 1 }

    var body: some View {
        ZStack {
            if escondida {
                MascotaPestana(id: "\(opcion.id)_pestana", bordeLibre: bordeLibre, mostrar: { poner(false) },
                               mover: { subir in
                                   altura = MascotaAlturaLogic.paso(subir: subir, altura: altura, base: base, sitio: sitio)
                               })
                    .offset(x: arrastre)
                    .transition(.offset(x: MascotaEscondibleLogic.toque.width).combined(with: .opacity))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .offset(x: margen, y: subida)
                    // Con el dedo puesto lo sigue sin retraso; con VoiceOver, va con el muelle.
                    .animation(reduceMotion || arrastreVertical != nil ? nil : muelle, value: altura)
            } else {
                GotaVivaSobreElMas(opcion: opcion, tocar: abrirYalaIA)
                    .accessibilityAction(named: Text(MascotaEscondibleText.esconder)) { poner(true) }
                    .offset(x: arrastre)
                    .transition(.offset(x: MascotaEscondibleLogic.recorrido).combined(with: .opacity))
            }
        }
        .frame(width: BotonMas.ladoGesto, height: GotaVivaSobreElMasLogic.lado)
        .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .global).midY }) { base = $0 }
        .highPriorityGesture(arrastrar)
        .dsAnimation(muelle, value: escondida, reduceMotion: reduceMotion)
        // Con el dedo puesto lo sigue sin retraso; al soltar a medias, vuelve con el muelle.
        .animation(reduceMotion || arrastre != 0 ? nil : muelle, value: arrastre)
        // Un arrastre que el sistema corta (una llamada, un gesto suyo) no pasa por `onEnded`: se queda donde estaba el dedo.
        .onChange(of: conElDedo) { _, puesto in if !puesto { soltar() } }
        .overlay(alignment: .bottomTrailing) { burbuja }
        .task(id: puedeAvisar) { await avisarSiToca() }
    }

    // MARK: - El arrastre

    private var subida: CGFloat {
        MascotaAlturaLogic.centro(altura: altura, arrastre: arrastreVertical ?? 0, base: base, sitio: sitio) - base
    }

    private var arrastrar: some Gesture {
        DragGesture(minimumDistance: MascotaEscondibleLogic.distanciaMinima, coordinateSpace: .global)
            .updating($conElDedo) { _, puesto, _ in puesto = true }
            .updating($arrastre) { valor, estado, _ in
                guard !escondida || (eje ?? MascotaAlturaLogic.eje(valor.translation)) == .horizontal else { return }
                estado = MascotaEscondibleLogic.desplazamiento(escondida: escondida,
                                                               traslacion: valor.translation.width * sentido)
            }
            .onChanged { valor in
                let suEje = eje ?? MascotaAlturaLogic.eje(valor.translation)
                eje = suEje
                aviso = nil
                if escondida, suEje == .vertical { arrastreVertical = valor.translation.height }
            }
            .onEnded { valor in
                defer { soltar() }
                guard !escondida || eje != .vertical else { return }
                guard MascotaEscondibleLogic.cambia(escondida: escondida, traslacion: haciaElBorde(valor.translation),
                                                    prevista: haciaElBorde(valor.predictedEndTranslation)) else { return }
                poner(!escondida)
            }
    }

    private func haciaElBorde(_ traslacion: CGSize) -> CGSize {
        CGSize(width: traslacion.width * sentido, height: traslacion.height)
    }

    /// Fin del arrastre: la altura del dedo pasa a ser la suya.
    private func soltar() {
        if arrastreVertical != nil {
            altura = MascotaAlturaLogic.altura(centro: base + subida, base: base, sitio: sitio)
            arrastreVertical = nil
        }
        eje = nil
    }

    private func poner(_ valor: Bool) {
        DS.Haptic.selection()
        aviso = nil
        // También al devolverla: si estaba escondida desde antes de esta versión, ya sabe hacerlo.
        escondidaAlgunaVez = true
        escondida = valor
    }

    private func abrirYalaIA() {
        aviso = nil
        alTocar()
    }

    // MARK: - El aviso

    private var burbuja: some View {
        ZStack(alignment: .bottomTrailing) {
            if let aviso {
                MascotaBurbuja(aviso: aviso, sitio: sitio.ancho - margen - BotonMas.ladoGesto - DS.Spacing.lg) {
                    DS.Haptic.selection()
                    self.aviso = nil
                }
                .fixedSize()
                .transition(.opacity)
            }
        }
        .dsAnimation(DS.Animation.appear, value: aviso, reduceMotion: reduceMotion)
        // Al lado de la mascota, no encima.
        .offset(x: -BotonMas.ladoGesto)
    }

    private var puedeAvisar: Bool {
        MascotaBurbujaLogic.seVe(enElPanel: avisaAqui && MascotaBurbujaReloj.permitidos, paginaVisible: paginaVisible,
                                 fase: fase, tapada: tapada,
                                 primerosPasos: SetupChecklistManager.shared.isPrimerosPasosShown)
    }

    private var memoria: MascotaBurbujaMemoria {
        MascotaBurbujaMemoria(mostradas: burbujasMostradas, primeraVez: burbujaPrimeraVez,
                              escondidaAlgunaVez: escondidaAlgunaVez, escondida: escondida)
    }

    /// Espera a que el Panel lleve un momento a la vista, sin hojas ni guías encima, y lo cuenta al salir. Sin aviso
    /// pendiente no espera nada.
    private func avisarSiToca() async {
        while puedeAvisar, aviso == nil, MascotaBurbujaLogic.aviso(memoria, ahora: MascotaBurbujaReloj.ahora()) != nil {
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            guard !ModalPresentationProbe.isAnythingPresented, !PlaceGuideCenter.shared.isActive else { continue }
            let ahora = MascotaBurbujaReloj.ahora()
            guard puedeAvisar, let toca = MascotaBurbujaLogic.aviso(memoria, ahora: ahora) else { return }
            let nueva = MascotaBurbujaLogic.alMostrar(toca, memoria, ahora: ahora)
            burbujasMostradas = nueva.mostradas
            burbujaPrimeraVez = nueva.primeraVez
            aviso = toca
        }
    }
}

/// La Gota asomada: media cara dentro de una pestaña pegada al borde.
private struct MascotaPestana: View {
    let id: String
    let bordeLibre: Bool
    let mostrar: () -> Void
    /// Para VoiceOver: `true`, un paso hacia arriba.
    let mover: (Bool) -> Void

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        Button(action: mostrar) {
            // Quieta: escondida no pide atención.
            MascotaGota(estado: .reposo, lado: MascotaEscondibleLogic.ladoGota, paleta: MascotaPaleta(tema: theme),
                        sombra: false, creceConTexto: false)
                .frame(width: MascotaEscondibleLogic.pestana.width, height: MascotaEscondibleLogic.pestana.height,
                       alignment: .leading)
                .background { superficie }
                .clipShape(forma)
                .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
                .frame(width: MascotaEscondibleLogic.toque.width, height: MascotaEscondibleLogic.toque.height,
                       alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(BouncyButtonStyle())
        .accessibilityLabel(MascotaEscondibleText.mostrar)
        .accessibilityAction(named: Text(MascotaEscondibleText.subir)) { mover(true) }
        .accessibilityAction(named: Text(MascotaEscondibleText.bajar)) { mover(false) }
        .accessibilityIdentifier(id)
    }

    private var forma: UnevenRoundedRectangle {
        let derecha = bordeLibre ? DS.Radius.lg : 0
        return UnevenRoundedRectangle(topLeadingRadius: DS.Radius.lg, bottomLeadingRadius: DS.Radius.lg,
                                      bottomTrailingRadius: derecha, topTrailingRadius: derecha, style: .continuous)
    }

    private var superficie: some View {
        SuperficieDeLaGota(forma: forma, borde: 1)
            // Pegada al borde de la pantalla, su línea derecha queda fuera.
            .padding(.trailing, bordeLibre ? 0 : -2)
    }
}

/// Los textos: los de VoiceOver y los del globo. Tabla propia (`MascotaEscondible.strings`), leída con el idioma de la app como
/// `MascotaText`.
enum MascotaEscondibleText {
    static let table = "MascotaEscondible"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "mascotaEscondible.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    static var esconder: String { string("esconder") }
    static var mostrar: String { string("mostrar") }
    static var subir: String { string("subir") }
    static var bajar: String { string("bajar") }
    static var cerrar: String { string("cerrar") }
    static var burbujaPrimera: String { string("burbujaPrimera") }
    static var burbujaSegunda: String { string("burbujaSegunda") }
}
