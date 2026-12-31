//
//  GotaQueHabla.swift
//  Yala
//
//  «La Gota te dice»: la Gota de 56 pt a la izquierda y, a su derecha, un globo del color de las tarjetas con una cola
//  que apunta a ella (opciones 1A y 2A de la revisión profunda de la mascota, aprobadas por Jürgen el 18-dic-2026;
//  maquetas en `docs/propuestas/2026-12-18-revision-profunda-mascota-fable-mobbin/`). Es la pieza base de la que cuelgan
//  los consejos, los datos destacados y las salidas de IA de las piezas siguientes (card YAL-620).
//
//      GotaQueHabla(sitio: .presupuestosHitos, dice: GotaDice(
//          id: "presupuesto-cerca",
//          partes: [.destacado("Comidas fuera va al 90 %."), .texto(" Te quedan "), .cifra(monto), .texto(".")],
//          acciones: [.init(id: "ver", texto: "Ver presupuesto", hacer: abrir)]))
//
//  Las reglas que cumple sola:
//  - **Mascota apagada** (`appPreferences.muestraMascota(en: sitio)` falso): lo de hoy, una tarjeta con el texto, sin
//    Gota ni globo.
//  - **Texto de accesibilidad**: si la Gota no cabe proporcionada (`MascotaReglas.ladoVisible` devuelve `nil`), se
//    esconde y el texto se queda con el sitio, también en tarjeta.
//  - **Ocultar montos**: las cifras van como `.cifra(…)` y salen enmascaradas con `AmountPrivacy` (VoiceOver dice
//    «Monto oculto»). Lo que no sea cifra no lleva números con montos: es cosa de quien escribe el texto.
//  - **VoiceOver**: lee «Yala IA: …» y la Gota es decoración. Las acciones son botones aparte.
//  - **Movimiento**: la Gota saluda una vez al aparecer (un saltito de ~1,4 s) y se queda quieta. Con «Reducir
//    movimiento», o dentro de `.mascotaSinAnimar()`, ni eso. La única Gota que se mueve sin parar es la del «+».
//
//  Solo en la app: usa el tema, `AppPreferences` y `AmountPrivacy`.
//

import SwiftUI

/// Lo que dice la Gota en un globo.
struct GotaDice: Identifiable {
    /// Un trozo del texto.
    enum Parte: Hashable, Sendable {
        case texto(String)
        /// En negrita, como «Comidas fuera va al 90 %.» de las maquetas.
        case destacado(String)
        /// Un monto ya formateado (`appPreferences.currency(…)`). Con «Ocultar montos» sale enmascarado.
        case cifra(String)
        /// Texto con formato que escribe la IA (su markdown ya leído: negritas, enlaces de Yala). Va tal cual: sus cifras
        /// no se pueden separar, así que solo vale donde «Ocultar montos» no rige (fuera del Panel; pieza 3, YAL-622).
        case rico(AttributedString)
    }

    /// Una acción dentro del globo.
    struct Accion: Identifiable {
        enum Estilo: Sendable {
            /// «Ver presupuesto ›»: texto del acento con su flecha.
            case enlace
            /// «Ajustar»: cápsula rellena del acento.
            case principal
            /// «Dejar así»: cápsula de la superficie del contenido.
            case secundaria
        }

        let id: String
        let texto: String
        var estilo: Estilo = .enlace
        /// El identificador de accesibilidad, si la pantalla ya tenía uno que leen sus pruebas («ai_insight_retry»).
        /// Sin él, `gota_dice_<globo>_<acción>`.
        var identificador: String?
        let hacer: () -> Void
    }

    let id: String
    /// «Yala IA» encima del texto, para las salidas de IA (maqueta 4A). `nil` en los consejos.
    var titulo: String?
    /// La cara de la Gota de este globo. En reposo por defecto.
    var estado: MascotaEstado = .reposo
    let partes: [Parte]
    var acciones: [Accion] = []
    /// El identificador de accesibilidad del texto, si la pantalla ya tenía uno que leen sus pruebas.
    var identificador: String?
}

/// Las reglas puras de la pieza, para poder probarlas sin pantalla.
enum GotaQueHablaLogic {
    /// El lado base de la Gota que habla: el «mediano» (1A).
    static let lado: CGFloat = MascotaLado.mediano

    /// Cómo se pinta.
    enum Forma: Equatable {
        /// La Gota a la izquierda, de este lado, y el globo con cola.
        case conGota(lado: CGFloat)
        /// Solo el texto en una tarjeta: la mascota está apagada o el texto de accesibilidad no deja sitio a la Gota.
        case tarjeta
    }

    /// `base`: el lado pedido. El mediano casi siempre; la Bandeja vacía pide el grande con `.mascotaContexto(.bienvenida)`
    /// (pieza 4, YAL-623), y en una pantalla de uso el tope de 64 lo recorta igual.
    static func forma(muestraMascota: Bool, contexto: MascotaContexto, tipoDeLetra: DynamicTypeSize,
                      base: CGFloat = lado) -> Forma {
        guard muestraMascota,
              let visible = MascotaReglas.ladoVisible(base: base, contexto: contexto, tipoDeLetra: tipoDeLetra)
        else { return .tarjeta }
        return .conGota(lado: visible)
    }

    /// El texto tal como se ve: las cifras, enmascaradas si los montos están ocultos.
    static func texto(_ partes: [GotaDice.Parte], ocultarMontos: Bool) -> String {
        partes.map { parte in
            switch parte {
            case .texto(let s), .destacado(let s): return s
            case .cifra(let s): return AmountPrivacy.text(s, hidden: ocultarMontos)
            case .rico(let s): return String((ocultarMontos ? AmountPrivacy.masked(in: s) : s).characters)
            }
        }.joined()
    }

    /// Lo que lee VoiceOver: «Yala IA: …» con la mascota encendida; el texto solo si está apagada. Una cifra oculta se
    /// lee «Monto oculto», no viñeta a viñeta.
    @MainActor
    static func hablado(_ dice: GotaDice, conMascota: Bool, ocultarMontos: Bool) -> String {
        let cuerpo = dice.partes.map { parte in
            switch parte {
            case .texto(let s), .destacado(let s): return s
            case .cifra(let s): return AmountPrivacy.spoken(s, hidden: ocultarMontos)
            case .rico(let s): return String((ocultarMontos ? AmountPrivacy.masked(in: s) : s).characters)
            }
        }.joined()
        let quien = conMascota ? MascotaText.nombre : dice.titulo
        guard let quien, !quien.isEmpty else { return cuerpo }
        return MascotaText.dice(quien: quien, texto: cuerpo)
    }

    /// Cuánto dura el saludo al aparecer; después, quieta.
    static let duracionSaludo: TimeInterval = MascotaPose.duracionSaludo
}

/// La Gota que habla: uno o varios globos, cada uno con su Gota a la izquierda (maqueta 4A: «si hay dos, son dos
/// globos de la misma Gota, como en un chat»). Solo la primera saluda.
///
/// `lateral` va dentro del primer globo, a la derecha del texto: el anillo de la nota de salud del Panel (pieza 4,
/// YAL-623). Decoración o dato que ya lee su propia etiqueta; no se toca aparte.
struct GotaQueHabla<Lateral: View>: View {
    let sitio: MascotaSitio
    let globos: [GotaDice]
    let base: CGFloat
    let lateral: Lateral

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var tipoDeLetra
    @Environment(\.mascotaContexto) private var contexto

    init(sitio: MascotaSitio, globos: [GotaDice], lado: CGFloat = GotaQueHablaLogic.lado,
         @ViewBuilder lateral: () -> Lateral) {
        self.sitio = sitio
        self.globos = globos
        self.base = lado
        self.lateral = lateral()
    }

    init(sitio: MascotaSitio, dice: GotaDice, lado: CGFloat = GotaQueHablaLogic.lado,
         @ViewBuilder lateral: () -> Lateral) {
        self.init(sitio: sitio, globos: [dice], lado: lado, lateral: lateral)
    }

    var body: some View {
        let muestra = appPreferences.muestraMascota(en: sitio)
        let forma = GotaQueHablaLogic.forma(muestraMascota: muestra, contexto: contexto, tipoDeLetra: tipoDeLetra,
                                            base: base)
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            ForEach(Array(globos.enumerated()), id: \.element.id) { indice, dice in
                GotaQueHablaFila(dice: dice, forma: forma, conMascota: muestra, saluda: indice == 0) {
                    if indice == 0 { lateral }
                }
            }
        }
    }
}

extension GotaQueHabla where Lateral == EmptyView {
    init(sitio: MascotaSitio, globos: [GotaDice], lado: CGFloat = GotaQueHablaLogic.lado) {
        self.init(sitio: sitio, globos: globos, lado: lado) { EmptyView() }
    }

    init(sitio: MascotaSitio, dice: GotaDice, lado: CGFloat = GotaQueHablaLogic.lado) {
        self.init(sitio: sitio, globos: [dice], lado: lado)
    }
}

/// Un globo con su Gota.
private struct GotaQueHablaFila<Lateral: View>: View {
    let dice: GotaDice
    let forma: GotaQueHablaLogic.Forma
    let conMascota: Bool
    let saluda: Bool
    @ViewBuilder let lateral: () -> Lateral

    @Environment(\.yalaTheme) private var theme
    @Environment(\.amountsHidden) private var amountsHidden
    @State private var saludoDesde = Date()
    @State private var saludando = false

    var body: some View {
        switch forma {
        case .conGota(let lado):
            HStack(alignment: .top, spacing: DS.Spacing.xs) {
                MascotaGota(estado: dice.estado, lado: lado, paleta: MascotaPaleta(tema: theme), animada: saludando,
                            creceConTexto: false, ritmo: .saludo(desde: saludoDesde))
                contenido
                    .padding(.leading, GloboConCola.colaAncho)
                    .background(.thCard, in: GloboConCola(colaCentroY: lado / 2))
                    .overlay(GloboConCola(colaCentroY: lado / 2).stroke(theme.cardBorder, lineWidth: 1))
            }
            .onAppear(perform: empezarSaludo)
            .task(id: saludando) {
                guard saludando else { return }
                do {
                    try await Task.sleep(for: .seconds(GotaQueHablaLogic.duracionSaludo))
                } catch {
                    return
                }
                saludando = false
            }
        case .tarjeta:
            contenido
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.thCard, in: RoundedRectangle(cornerRadius: GloboConCola.radio, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: GloboConCola.radio, style: .continuous)
                    .stroke(theme.cardBorder, lineWidth: 1))
        }
    }

    private func empezarSaludo() {
        guard saluda else { return }
        saludoDesde = Date()
        saludando = true
    }

    private var contenido: some View {
        HStack(alignment: .center, spacing: DS.Spacing.md) {
            textoYAcciones
            lateral()
        }
        .padding(.horizontal, DS.Spacing.md)
        .padding(.vertical, DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var textoYAcciones: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                if let titulo = dice.titulo {
                    Text(titulo)
                        .font(DS.Typography.labelSmall.weight(.semibold))
                        .foregroundStyle(.thAccentText)
                }
                Text(textoConDestacados)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(GotaQueHablaLogic.hablado(dice, conMascota: conMascota, ocultarMontos: amountsHidden))
            .accessibilityIdentifier(dice.identificador ?? "gota_dice_\(dice.id)")
            if !dice.acciones.isEmpty {
                acciones
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var textoConDestacados: AttributedString {
        var total = AttributedString()
        for parte in dice.partes {
            switch parte {
            case .texto(let s):
                total += AttributedString(s)
            case .destacado(let s):
                var trozo = AttributedString(s)
                trozo.font = DS.Typography.subheadlineEmphasized
                total += trozo
            case .cifra(let s):
                total += AttributedString(AmountPrivacy.text(s, hidden: amountsHidden))
            case .rico(let s):
                total += amountsHidden ? AmountPrivacy.masked(in: s) : s
            }
        }
        return total
    }

    @ViewBuilder
    private var acciones: some View {
        let enlaces = dice.acciones.filter { $0.estilo == .enlace }
        let botones = dice.acciones.filter { $0.estilo != .enlace }
        ForEach(enlaces) { accion in
            Button {
                DS.Haptic.selection()
                accion.hacer()
            } label: {
                Text(accion.texto + " ›")
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.thAccentText)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accion.texto)
            .accessibilityIdentifier(accion.identificador ?? "gota_dice_\(dice.id)_\(accion.id)")
        }
        if !botones.isEmpty {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.Spacing.sm) { botonesDeAccion(botones) }
                VStack(alignment: .leading, spacing: DS.Spacing.sm) { botonesDeAccion(botones) }
            }
        }
    }

    private func botonesDeAccion(_ botones: [GotaDice.Accion]) -> some View {
        ForEach(botones) { accion in
            Button {
                DS.Haptic.selection()
                accion.hacer()
            } label: {
                Text(accion.texto)
                    .font(DS.Typography.label)
                    .foregroundStyle(accion.estilo == .principal ? theme.onAccent : Color.primary)
                    .padding(.horizontal, DS.Spacing.md)
                    .padding(.vertical, DS.Spacing.xs + DS.Spacing.xxs)
                    .background {
                        if accion.estilo == .principal {
                            Capsule().fill(theme.accent)
                        } else {
                            Color.clear.contentControlFill(Capsule())
                        }
                    }
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(accion.identificador ?? "gota_dice_\(dice.id)_\(accion.id)")
        }
    }
}

/// El globo: un rectángulo redondeado con una cola a la izquierda que apunta a la Gota. Un solo contorno, así el borde
/// sigue por la cola (como el globo de Duolingo de las referencias).
struct GloboConCola: Shape {
    /// Cuánto sobresale la cola por la izquierda.
    static let colaAncho: CGFloat = 7
    /// Alto de la base de la cola.
    static let colaAlto: CGFloat = 14
    static let radio: CGFloat = DS.Radius.lg

    /// A qué altura, desde arriba, apunta la cola: el centro de la Gota.
    var colaCentroY: CGFloat

    func path(in rect: CGRect) -> Path {
        let cuerpo = CGRect(x: rect.minX + Self.colaAncho, y: rect.minY,
                            width: max(rect.width - Self.colaAncho, 0), height: rect.height)
        var globo = Path(roundedRect: cuerpo, cornerRadius: Self.radio, style: .continuous)
        // La cola no puede pisar las esquinas redondeadas: se queda en el tramo recto del lado izquierdo.
        let minimo = rect.minY + Self.radio + Self.colaAlto / 2
        let maximo = rect.maxY - Self.radio - Self.colaAlto / 2
        guard maximo >= minimo else { return globo }
        let y = min(max(rect.minY + colaCentroY, minimo), maximo)
        var cola = Path()
        cola.move(to: CGPoint(x: cuerpo.minX + 1, y: y - Self.colaAlto / 2))
        cola.addQuadCurve(to: CGPoint(x: rect.minX, y: y), control: CGPoint(x: cuerpo.minX - 2, y: y - 2))
        cola.addQuadCurve(to: CGPoint(x: cuerpo.minX + 1, y: y + Self.colaAlto / 2),
                          control: CGPoint(x: cuerpo.minX - 2, y: y + 2))
        cola.closeSubpath()
        globo = globo.union(cola)
        return globo
    }
}
