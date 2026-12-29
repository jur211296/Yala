//
//  BotonMas.swift
//  Yala
//
//  El «+» de Panel, Registros, Estadísticas y Compartido (encargo «Fluidez del panel y del scroll», diseño aprobado por
//  Jürgen el 2-dic-2026). Un toque abre una hoja con las cuatro opciones; mantenerlo pulsado convierte el «+» en una X
//  y abre un abanico: arrastrar resalta una opción y soltar la elige. Sustituye al menú que crecía hacia arriba y al
//  botón aparte de Yala IA.
//
//  Con la mascota encendida (card YAL-620, opción 6C de la revisión de la mascota), la opción de Yala IA
//  (`BotonMasOpcion.esYalaIA`) lleva la Gota en vez de la chispa, en la hoja y en el abanico, sobre un círculo
//  translúcido del color del tema (ni dorado, card YAL-678, ni blanco, card YAL-694), y la Gota viva flota encima del «+» (`GotaVivaSobreElMas`):
//  tocarla elige esa misma opción. Se puede esconder en el borde derecho (`MascotaEscondible`, card YAL-771).
//

import SwiftUI

/// Una opción del «+»: la misma en la hoja y en el abanico.
struct BotonMasOpcion: Identifiable {
    /// Identificador de accesibilidad del botón de la hoja; también la clave de la opción en el abanico.
    let id: String
    let icono: String
    let texto: String
    let relleno: Color
    var iconoColor: Color = .white
    /// Función de Pro sin Pro: el círculo sale al 50 % con el candado dorado. Elegirla sigue llamando a `elegir`, y
    /// quien monta el botón decide (el paywall).
    var conCandado = false
    /// La opción de Yala IA: con la mascota encendida lleva la Gota, y la Gota viva flota sobre el «+» para elegirla
    /// de un toque.
    var esYalaIA = false

    /// ¿Se dibuja con la Gota? Solo Yala IA y con la mascota encendida; si no, la chispa sobre su relleno.
    func llevaGota(_ conGota: Bool) -> Bool { conGota && esYalaIA }

    /// Los colores de su nombre en el abanico (card YAL-710): el fondo es el color del botón, un tono más oscuro para que
    /// el blanco se lea (sobre el turquesa del círculo daba 2:1). Yala IA con la Gota sigue al tema, como su círculo.
    /// Contraste ≥ 4,5:1 en todos los temas: `AbanicoMasDisenoTests`.
    func coloresDelNombre(conGota: Bool, theme: YalaTheme) -> (fondo: Color, texto: Color) {
        guard llevaGota(conGota) else { return (Self.tonoDelNombre(relleno), .white) }
        return theme.baseColorScheme == .light
            ? (theme.accent.mix(with: .white, by: 0.77, in: .device), theme.accentText.mix(with: .black, by: 0.25, in: .device))
            : (theme.accent.mix(with: .black, by: 0.42, in: .device), .white)
    }

    private static func tonoDelNombre(_ relleno: Color) -> Color {
        switch relleno {
        case .electricIndigo: Color(hex: "5053D9")
        case .hotPink: Color(hex: "DB006E")
        case .teal: Color(hex: "007F86")
        case .proGoldOnCard: Color(hex: "7A5600")
        default: relleno.mix(with: .black, by: 0.42, in: .device)
        }
    }
}

struct BotonMas: View {
    /// El título de la hoja («Nuevo registro», «Nuevo gasto del grupo»).
    let titulo: String
    let opciones: [BotonMasOpcion]
    /// Identificador de accesibilidad del «+».
    let idBoton: String
    /// Ancla de las guías que señalan el «+».
    let anclaGuia: String
    var etiqueta: String = L10n.Accessibility.newRecord
    /// Corre al abrir la hoja o el abanico (el aviso de «Guardado» se retira: empieza otro registro).
    var alAbrir: () -> Void = {}
    /// La opción elegida, por su `id`. En la hoja corre cuando la hoja ya se cerró, para que lo que se presente
    /// después no choque con ella.
    let elegir: (String) -> Void

    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(AppPreferences.self) private var appPreferences

    @State private var arcoAbierto = false
    @State private var resaltada: String?
    @State private var hojaAbierta = false
    /// Lo elegido en la hoja, a la espera de que termine de cerrarse.
    @State private var elegidaEnHoja: String?
    /// El sitio que tiene el abanico (el contenedor del «+»): decide su radio (`BotonMasAbanico.radio(para:)`).
    @State private var contenedor: CGSize = .zero
    /// A la derecha de la página queda pantalla (iPhone girado, barra vertical del Duo): ver `MascotaEscondible`.
    @State private var bordeLibre = false
    /// La página dentro de la ventana: hasta dónde sube la mascota escondida (`MascotaAlturaLogic`).
    @State private var sitio = MascotaPagina()
    /// El dedo sobre el «+»: el rebote de `BouncyButtonStyle` (0,9 con muelle), como el «+» de antes.
    @GestureState private var apretado = false

    /// El hueco del gesto, algo mayor que el círculo visible para que el dedo no se salga.
    static let ladoGesto: CGFloat = 62

    private var radio: CGFloat { BotonMasAbanico.radio(para: contenedor) }

    /// Si la mascota está encendida, Yala IA es la Gota (en la hoja, el abanico y sobre el «+»).
    private var conGota: Bool { appPreferences.muestraMascota(en: .ia) }

    var body: some View {
        let letra = letraDelAbanico
        return ZStack(alignment: .bottomTrailing) {
            if arcoAbierto {
                Color.black.opacity(0.35)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
            ZStack {
                ForEach(Array(opciones.enumerated()), id: \.element.id) { indice, opcion in
                    opcionDelAbanico(opcion, en: indice, letra: letra)
                }
                boton
            }
            .frame(width: Self.ladoGesto, height: Self.ladoGesto)
            .overlay(alignment: .top) { gotaFlotante }
            .padding(.trailing, DS.Spacing.xl)
            // El borde de abajo del círculo visible queda a `compactFabLift` de la barra de pestañas.
            .padding(.bottom, DS.Button.compactFabLift - (Self.ladoGesto - DS.Button.compactFabSize) / 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .onGeometryChange(for: CGSize.self, of: \.size) { contenedor = $0 }
        .onGeometryChange(for: Bool.self, of: { $0.safeAreaInsets.trailing > 0 }) { bordeLibre = $0 }
        .midePagina { sitio = $0 }
        .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.72), value: arcoAbierto)
        .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.7), value: resaltada)
        .sensoryFeedback(.selection, trigger: resaltada)
        .sensoryFeedback(.impact(weight: .medium), trigger: arcoAbierto)
        .sheet(isPresented: $hojaAbierta, onDismiss: soltarLoElegidoEnHoja) {
            BotonMasHoja(titulo: titulo, opciones: opciones, conGota: conGota) { id in
                elegidaEnHoja = id
                hojaAbierta = false
            }
        }
    }

    // MARK: - El «+»

    private var boton: some View {
        Image(systemName: "plus")
            .font(.system(size: 21, weight: .medium)) // A11Y-DT: glifo dentro de un círculo de tamaño fijo
            .rotationEffect(.degrees(arcoAbierto ? 45 : 0))
            .foregroundStyle(theme.onAccent)
            .frame(width: DS.Button.compactFabSize, height: DS.Button.compactFabSize)
            // La sombra va en el relleno del círculo, no en la vista: flota sobre el scroll y una sombra de vista se
            // recalcula fuera de pantalla en cada fotograma (lote 5 de eficiencia).
            .background(Circle().fill(theme.accent.shadow(.drop(color: theme.accent.opacity(0.28), radius: 6, y: 3))))
            .scaleEffect(apretado || arcoAbierto ? 0.9 : 1)
            .dsAnimation(.spring(response: 0.3, dampingFraction: 0.6), value: apretado, reduceMotion: reduceMotion)
            .frame(width: Self.ladoGesto, height: Self.ladoGesto)
            .contentShape(Circle())
            .onTapGesture { abrirHoja() }
            .gesture(mantenerYArrastrar)
            .accessibilityElement()
            .accessibilityLabel(etiqueta)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { abrirHoja() }
            .accessibilityIdentifier(idBoton)
            .coachMarkAnchor(anclaGuia)
    }

    /// La Gota viva que flota encima del «+», sin pisar su zona de toque (YAL-678). Se aparta mientras el abanico está abierto: ahí la opción de Yala IA ya
    /// es la Gota. Empujada a la derecha, se esconde en el borde (`MascotaEscondible`).
    @ViewBuilder
    private var gotaFlotante: some View {
        if let opcion = GotaVivaSobreElMasLogic.opcion(en: opciones, muestraMascota: conGota) {
            MascotaEscondible(opcion: opcion, margen: DS.Spacing.xl, bordeLibre: bordeLibre, sitio: sitio,
                              tapada: arcoAbierto) {
                alAbrir()
                elegir(opcion.id)
            }
            .offset(y: -GotaVivaSobreElMasLogic.subida)
            .opacity(arcoAbierto ? 0 : 1)
            .allowsHitTesting(!arcoAbierto)
            .accessibilityHidden(arcoAbierto)
        }
    }

    private func abrirHoja() {
        DS.Haptic.medium()
        alAbrir()
        hojaAbierta = true
    }

    private func soltarLoElegidoEnHoja() {
        guard let id = elegidaEnHoja else { return }
        elegidaEnHoja = nil
        elegir(id)
    }

    // MARK: - El abanico

    private func opcionDelAbanico(_ opcion: BotonMasOpcion, en indice: Int, letra: CGFloat) -> some View {
        let elegida = resaltada == opcion.id
        let apagada = resaltada != nil && !elegida
        let lugar = posicion(indice)
        let colores = opcion.coloresDelNombre(conGota: conGota, theme: theme)
        return BotonMasCirculo(opcion: opcion, lado: BotonMasAbanico.ladoOpcion, conGota: conGota)
            .shadow(color: (opcion.llevaGota(conGota) ? theme.accent : opcion.relleno).opacity(elegida ? 0.6 : 0.25), radius: elegida ? 14 : 5)
            .background(alignment: .trailing) {
                NombreDelAbanico(texto: opcion.texto, letra: letra, fondo: colores.fondo, color: colores.texto,
                                 subida: BotonMasAbanico.subidaEtiqueta(lugar, letra: letra))
            }
            // El círculo y su nombre son una pieza: crecen y se apagan juntos, desde el centro del círculo.
            .scaleEffect(elegida ? BotonMasAbanico.escalaResaltada : (apagada ? 0.9 : 1))
            .opacity(apagada ? 0.5 : 1)
            .offset(arcoAbierto ? lugar : .zero)
            .scaleEffect(arcoAbierto ? 1 : 0.3)
            .opacity(arcoAbierto ? 1 : 0)
            .zIndex(elegida ? 1 : 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// La letra de los nombres: crece con el texto del sistema hasta AX1 y se encoge, la misma para todos, si alguno no
    /// cabe hasta el borde de la pantalla.
    private var letraDelAbanico: CGFloat {
        let categoria = UIContentSizeCategory(min(dynamicTypeSize, .accessibility1))
        let base = UIFont.preferredFont(
            forTextStyle: .subheadline, compatibleWith: UITraitCollection(preferredContentSizeCategory: categoria)).pointSize
        return BotonMasAbanico.letra(opciones.map(\.texto), base: base, radio: radio, contenedor: contenedor)
    }

    /// Del arco: de la izquierda (180°) hasta arriba (90°), en el orden de la hoja.
    private func posicion(_ indice: Int) -> CGSize {
        BotonMasAbanico.posicion(indice, de: opciones.count, radio: radio)
    }

    private var mantenerYArrastrar: some Gesture {
        LongPressGesture(minimumDuration: 0.3)
            .sequenced(before: DragGesture(minimumDistance: 0))
            // Un gesto en paralelo para el rebote le quitaba el dedo a la pulsación larga (medido: el abanico no
            // abría). La propia pulsación avisa mientras el dedo está puesto, también en un toque corto.
            .updating($apretado) { _, estado, _ in estado = true }
            .onChanged { valor in
                // `.first(true)` llega al APOYAR el dedo, antes del tiempo: abrir ahí dejaba el abanico abierto detrás
                // de la hoja en un toque corto (medido). El abanico abre al pasar a `.second`, con la pulsación cumplida.
                switch valor {
                case .second(true, let arrastre):
                    abrirAbanico()
                    resaltada = arrastre.flatMap { BotonMasAbanico.cercana(a: $0.translation, de: opciones.map(\.id),
                                                                          posicion: posicion, radio: radio) }
                default:
                    break
                }
            }
            .onEnded { _ in
                let elegida = resaltada
                arcoAbierto = false
                resaltada = nil
                if let elegida { elegir(elegida) }
            }
    }

    private func abrirAbanico() {
        guard !arcoAbierto else { return }
        alAbrir()
        arcoAbierto = true
    }
}

/// La geometría del abanico y la opción más cercana al dedo. Lógica pura para poder probarla.
///
/// Refinamientos 2.4 (Jürgen, 7-dic-2026): los círculos eran de 48 pt a 104 pt del «+», con ~6 pt entre uno y otro, y el
/// dedo tapaba la opción. Ahora son de 64 pt a 168 pt (~23 pt de aire con cuatro opciones); el radio solo se encoge si
/// el contenedor no da (un iPhone chico girado), sin bajar de `radioMinimo`.
///
/// Diseño aprobado por Jürgen el 22-dic-2026 (card YAL-710, propuesta A de `docs/propuestas/2026-12-22-abanico-mas-diseno/`):
/// el nombre sale de detrás de su círculo, siempre a la izquierda y del color del botón. Para que el de arriba (Yala IA) no
/// pise al círculo de al lado, el arco pasa de 168 a 186 pt y los círculos no van a pasos iguales (`angulos`).
enum BotonMasAbanico {
    /// Diámetro de cada círculo. Apple pide 44 pt como mínimo; el de la hoja mide 62.
    static let ladoOpcion: CGFloat = 64
    /// Escala del círculo resaltado al arrastrar.
    static let escalaResaltada: CGFloat = 1.2
    static let radioMaximo: CGFloat = 186
    static let radioMinimo: CGFloat = 160
    /// Aire hasta el borde del contenedor.
    static let margen: CGFloat = DS.Spacing.sm

    /// El centro del «+» medido desde la esquina de abajo a la derecha del contenedor (como lo coloca `BotonMas`).
    static var centroDelMas: CGSize {
        CGSize(width: DS.Spacing.xl + BotonMas.ladoGesto / 2,
               height: DS.Button.compactFabLift - (BotonMas.ladoGesto - DS.Button.compactFabSize) / 2
                   + BotonMas.ladoGesto / 2)
    }

    /// El radio del arco para un contenedor: el máximo si cabe; si no, el que cabe, sin bajar del mínimo.
    static func radio(para contenedor: CGSize) -> CGFloat {
        guard contenedor.width > 0, contenedor.height > 0 else { return radioMaximo }
        let mitadResaltada = ladoOpcion * escalaResaltada / 2
        let aLaIzquierda = contenedor.width - centroDelMas.width - mitadResaltada - margen
        let arriba = contenedor.height - centroDelMas.height - mitadResaltada - margen
        return min(radioMaximo, max(radioMinimo, min(aLaIzquierda, arriba)))
    }

    /// Dónde va cada círculo del arco: de la izquierda (180°) hasta arriba (90°), en el orden de la hoja.
    static func angulos(_ cantidad: Int) -> [Double] {
        switch cantidad {
        case 4: [180, 155, 131, 90]
        case 3: [180, 140, 90]
        default: (0..<max(cantidad, 0)).map { 180 - 90 / Double(max(cantidad - 1, 1)) * Double($0) }
        }
    }

    static func posicion(_ indice: Int, de cantidad: Int, radio: CGFloat) -> CGSize {
        let radianes = angulos(cantidad)[indice] * .pi / 180
        return CGSize(width: cos(radianes) * radio, height: -sin(radianes) * radio)
    }

    // MARK: El nombre, que nace en el centro de su círculo y sale por la izquierda

    static let rellenoIzquierdo: CGFloat = 15
    /// La mitad que tapa el círculo más 6 pt de aire hasta la letra.
    static let rellenoDerecho: CGFloat = ladoOpcion / 2 + 6

    static func altoEtiqueta(letra: CGFloat) -> CGFloat { letra + 21 }

    /// Del centro de un círculo al borde izquierdo del contenedor: lo más que puede medir su etiqueta.
    static func anchoEtiqueta(_ posicion: CGSize, contenedor: CGSize) -> CGFloat {
        contenedor.width - centroDelMas.width + posicion.width - margen
    }

    /// La etiqueta de arriba del todo pasa por encima del círculo de al lado: con letra grande sube lo que crece, para no
    /// pisarlo. A tamaño normal no se mueve.
    static func subidaEtiqueta(_ posicion: CGSize, letra: CGFloat) -> CGFloat {
        guard posicion.width > -1 else { return 0 }
        return max(0, altoEtiqueta(letra: letra) - 36) * 1.2
    }

    /// La letra con la que caben todos los nombres, igual para los cuatro; como mucho se encoge a la mitad.
    static func letra(_ nombres: [String], base: CGFloat, radio: CGFloat, contenedor: CGSize) -> CGFloat {
        guard contenedor.width > 0 else { return base }
        let fuente = UIFont.systemFont(ofSize: base, weight: .semibold)
        let factor = nombres.indices.map { indice -> CGFloat in
            let sitio = anchoEtiqueta(posicion(indice, de: nombres.count, radio: radio), contenedor: contenedor)
                - rellenoIzquierdo - rellenoDerecho
            let texto = (nombres[indice] as NSString).size(withAttributes: [.font: fuente]).width
            // Un 4 % de holgura: la letra chica del sistema va un poco más abierta.
            return texto > sitio ? sitio / texto * 0.96 : 1
        }.min() ?? 1
        return base * max(0.5, factor)
    }

    /// `nil` si el dedo no se alejó del «+» lo bastante (menos de casi la mitad del radio): soltar ahí no elige nada.
    static func cercana(a dedo: CGSize, de ids: [String], posicion: (Int) -> CGSize,
                        radio: CGFloat = radioMaximo) -> String? {
        guard hypot(dedo.width, dedo.height) > radio * 0.45 else { return nil }
        let distancias = ids.indices.map { indice -> (String, CGFloat) in
            let punto = posicion(indice)
            return (ids[indice], hypot(punto.width - dedo.width, punto.height - dedo.height))
        }
        return distancias.min { $0.1 < $1.1 }?.0
    }
}

/// El nombre de una opción en el abanico: una etiqueta que nace detrás de su círculo y sale por la izquierda (card YAL-710).
/// Se pone de fondo del círculo, alineada a su derecha.
private struct NombreDelAbanico: View {
    let texto: String
    let letra: CGFloat
    let fondo: Color
    let color: Color
    let subida: CGFloat

    var body: some View {
        Text(texto)
            .font(.system(size: letra, weight: .semibold)) // A11Y-DT: sigue al texto del sistema en `letraDelAbanico`
            .lineLimit(1)
            .foregroundStyle(color)
            .padding(.leading, BotonMasAbanico.rellenoIzquierdo)
            .padding(.trailing, BotonMasAbanico.rellenoDerecho)
            .frame(height: BotonMasAbanico.altoEtiqueta(letra: letra))
            .background(FormaDelNombre(subida: subida)
                .fill(fondo.shadow(.drop(color: .black.opacity(0.18), radius: 4, y: 2))))
            .fixedSize()
            .offset(x: -BotonMasAbanico.ladoOpcion / 2, y: -subida)
    }
}

/// La cápsula del nombre sin el trozo que queda bajo el círculo: el de Yala IA y los de Pro con candado son translúcidos y
/// se vería a través.
private struct FormaDelNombre: Shape {
    let subida: CGFloat

    func path(in rect: CGRect) -> Path {
        let radio = BotonMasAbanico.ladoOpcion / 2 - 0.5
        let circulo = Path(ellipseIn: CGRect(x: rect.maxX - radio, y: rect.midY + subida - radio,
                                             width: radio * 2, height: radio * 2))
        return Capsule().path(in: rect).subtracting(circulo)
    }
}

/// El círculo de color de una opción, con el candado dorado si es de Pro. La de Yala IA, con la mascota encendida,
/// lleva la Gota en vez de la chispa (6A, quieta: la que se mueve es la del «+») sobre un círculo
/// translúcido (`FondoDeYalaIA`): el dorado chocaba con su color y el blanco resaltaba demasiado (Jürgen, 21 y 22-dic-2026).
struct BotonMasCirculo: View {
    let opcion: BotonMasOpcion
    let lado: CGFloat
    var conGota = false

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        icono
            .frame(width: lado, height: lado)
            .background { fondo }
            .overlay(alignment: .topTrailing) {
                if opcion.conCandado {
                    BotonMasCandado(lado: lado * 0.32)
                }
            }
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var fondo: some View {
        if opcion.llevaGota(conGota) {
            FondoDeYalaIA()
        } else {
            Circle().fill(opcion.relleno.opacity(opcion.conCandado ? 0.5 : 1))
        }
    }

    @ViewBuilder
    private var icono: some View {
        if opcion.llevaGota(conGota) {
            MascotaGota(estado: .reposo, lado: lado * 0.72, paleta: MascotaPaleta(tema: theme), animada: false,
                        sombra: false, encuadre: .cuerpo, creceConTexto: false)
                .opacity(opcion.conCandado ? 0.6 : 1)
        } else {
            Image(systemName: opcion.icono)
                .font(.system(size: lado * 0.38, weight: .semibold)) // A11Y-DT: icono dentro de un círculo de tamaño fijo
                .foregroundStyle(opcion.iconoColor)
        }
    }
}

/// El fondo de Yala IA con la Gota: translúcido, teñido con el acento del tema (card YAL-694). El círculo del color de las
/// tarjetas era blanco sólido en claro y resaltaba más que las otras tres opciones. El material desenfoca lo de detrás para
/// que no se lea a través.
private struct FondoDeYalaIA: View {
    @Environment(\.yalaTheme) private var theme

    var body: some View {
        Circle()
            .fill(.ultraThinMaterial)
            .overlay(Circle().fill(theme.accent.opacity(0.25)))
    }
}

/// El candado dorado de una función Pro sin Pro, de `lado` puntos.
struct BotonMasCandado: View {
    let lado: CGFloat

    var body: some View {
        Image(systemName: "lock.fill")
            .font(.system(size: lado * 0.53, weight: .bold)) // A11Y-DT: insignia decorativa
            .foregroundStyle(.black.opacity(0.8))
            .frame(width: lado, height: lado)
            .background(Circle().fill(Color.proGoldOnCard))
            .accessibilityHidden(true)
    }
}

/// La hoja del toque: las cuatro opciones iguales, con su nombre, y la pista de mantener pulsado.
struct BotonMasHoja: View {
    let titulo: String
    let opciones: [BotonMasOpcion]
    var conGota = false
    let elegir: (String) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                Text(titulo)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
                opcionesLayout {
                    ForEach(Array(opciones.enumerated()), id: \.element.id) { puesto, opcion in
                        Button {
                            DS.Haptic.selection()
                            elegir(opcion.id)
                        } label: {
                            opcionLabel(opcion)
                        }
                        .buttonStyle(BouncyButtonStyle())
                        .accessibilityLabel(opcion.texto)
                        .accessibilityValue(opcion.conCandado ? L10n.Accessibility.proFeature : "")
                        .accessibilityIdentifier(opcion.id)
                        .saltoDeOpcion(puesto: puesto)
                    }
                }
                Text(BotonMasText.holdHint)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, DS.Spacing.xl)
            .padding(.top, DS.Spacing.xxl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .yalaSheetDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(250)])
        .presentationDragIndicator(.visible)
        .yalaScreenBackground(.partialSheet)
    }

    /// Las cuatro en fila; con el texto de accesibilidad, una debajo de otra con el nombre al lado.
    private var opcionesLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.md))
            : AnyLayout(HStackLayout(alignment: .top, spacing: DS.Spacing.sm))
    }

    @ViewBuilder
    private func opcionLabel(_ opcion: BotonMasOpcion) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            HStack(spacing: DS.Spacing.md) {
                BotonMasCirculo(opcion: opcion, lado: 62, conGota: conGota)
                Text(opcion.texto)
                    .font(DS.Typography.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        } else {
            VStack(spacing: DS.Spacing.sm) {
                BotonMasCirculo(opcion: opcion, lado: 62, conGota: conGota)
                Text(opcion.texto)
                    .font(DS.Typography.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
    }
}

// MARK: - Textos

/// Los textos del «+», en su tabla propia (`BotonMas.strings`). Se leen con la misma cadena que `ls()` de
/// `L10n.swift`: el idioma elegido dentro de Yala, su variante y su idioma padre.
enum BotonMasText {
    static let table = "BotonMas"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "botonMas.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// «Nuevo gasto del grupo», título de la hoja en Compartido.
    static var groupTitle: String { string("groupTitle") }
    /// «Mantén pulsado el + para elegir sin abrir esta hoja.»
    static var holdHint: String { string("holdHint") }
}
