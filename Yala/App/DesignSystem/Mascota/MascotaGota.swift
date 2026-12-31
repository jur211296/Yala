//
//  MascotaGota.swift
//  Yala
//
//  La vista de la mascota «Yala IA». Es lo que usan las otras diez piezas de la construcción:
//
//      MascotaGota(estado: .pensando, lado: MascotaLado.chico, paleta: MascotaPaleta(tema: theme), animada: true)
//
//  - `estado`: qué hace (`MascotaEstado`).
//  - `lado`: el lado del cuadro en puntos (`MascotaLado.chico/mediano/grande` o uno propio). En una pantalla de uso se
//    topa en 64 pt y con texto grande puede esconderse (`MascotaReglas.ladoVisible`): reserva el sitio con la vista,
//    no con un marco fijo, para que el texto se quede con el espacio cuando se esconde.
//  - `paleta`: los colores. En la app, `MascotaPaleta(tema: theme)`; en widgets, `MascotaPaleta(cuerpo:)`.
//  - `animada`: si se mueve. Por defecto quieta. Con «Reducir movimiento», o dentro de `.mascotaSinAnimar()`, se pinta
//    quieta con la cara del gesto aunque se pida animada.
//  - `sombra` y `encuadre`: la sombra del suelo y si se enseña el lienzo entero o solo el cuerpo (para 16–24 pt).
//  - `ritmo`: cómo se mueve cuando anima. Por defecto, el ciclo de su estado; la Gota del «+» y la Gota que habla
//    tienen el suyo (`MascotaRitmo`, card YAL-620).
//
//  Para VoiceOver es decoración (oculta): lo que diga la mascota lo lee el texto que la acompaña. Antes de pintarla,
//  la pieza pregunta `appPreferences.muestraMascota(en:)`.
//
//  COMPARTIBLE CON YalaWidgets: solo SwiftUI. En un widget se pinta quieta (los widgets no animan).
//

import SwiftUI

struct MascotaGota: View {
    let estado: MascotaEstado
    var lado: CGFloat = MascotaLado.chico
    var paleta: MascotaPaleta = .maqueta
    var animada: Bool = false
    var sombra: Bool = true
    var encuadre: MascotaEncuadre = .completo
    /// `false` en un sitio de tamaño fijo que no crece con el texto (el círculo del (i)).
    var creceConTexto: Bool = true
    /// Cómo se mueve cuando anima.
    var ritmo: MascotaRitmo = .delEstado
    /// Cuándo se duerme y cuándo despertó la Gota viva del «+». Sin ella no se duerme nunca.
    var vigilia: VigiliaDeLaGota = .init()

    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @Environment(\.dynamicTypeSize) private var tipoDeLetra
    @Environment(\.mascotaContexto) private var contexto
    @Environment(\.mascotaAnimacionPermitida) private var animacionPermitida

    var body: some View {
        if let visible = MascotaReglas.ladoVisible(base: lado, contexto: contexto, tipoDeLetra: tipoDeLetra, creceConTexto: creceConTexto) {
            Group {
                if MascotaGota.anima(pedida: animada, permitida: animacionPermitida, reducirMovimiento: reducirMovimiento) {
                    if ritmo == .vivaDelMas {
                        TimelineView(CompasDeLaGotaViva(vigilia: vigilia)) { linea in
                            lienzo(lado: visible, pose: vigilia.pose(en: linea.date))
                        }
                    } else {
                        TimelineView(.animation(minimumInterval: MascotaGota.intervalo)) { linea in
                            lienzo(lado: visible, pose: ritmo.pose(estado, en: linea.date))
                        }
                    }
                } else {
                    lienzo(lado: visible, pose: .quieta(estado))
                }
            }
            .frame(width: visible, height: visible)
            .accessibilityHidden(true)
        }
    }

    private func lienzo(lado: CGFloat, pose: MascotaPose) -> some View {
        Canvas { ctx, _ in
            MascotaDibujo.pintar(&ctx, lado: lado, estado: estado, pose: pose, paleta: paleta, sombra: sombra, encuadre: encuadre)
        }
    }

    /// Cada cuánto se repinta una mascota que se mueve: 30 por segundo. Sus gestos son lentos (ciclos de 1–4,8 s) y a
    /// 60 se pagaba el doble sin verse distinto (medida en el ticket de la pieza 1).
    static let intervalo: TimeInterval = {
        #if DEBUG
        // Solo para medir en el arnés: `-mascota-60fps` repinta a 60.
        if ProcessInfo.processInfo.arguments.contains("-mascota-60fps") { return 1.0 / 60.0 }
        #endif
        return 1.0 / 30.0
    }()

    /// ¿Se mueve? Solo si se pidió, el contenedor lo permite y la persona no pidió «Reducir movimiento».
    static func anima(pedida: Bool, permitida: Bool, reducirMovimiento: Bool) -> Bool {
        pedida && permitida && !reducirMovimiento
    }
}

/// Cuándo se repinta la Gota viva del «+». Es la única que se mueve sin parar, y repintarla 30 veces por segundo tenía al
/// iPhone 14 ocupado con el Panel quieto: 8,4 % de CPU de Yala y ~20 % del sistema recomponiendo la pantalla (29-dic-2026).
/// Respirando se mueve menos de medio píxel cada octavo de segundo, así que ahí va a 8 por segundo; el parpadeo y el
/// saltito siguen a 30. El movimiento es el mismo (`MascotaPose.vivaDelMas`).
///
/// Con la hora de dormirse puesta, las entradas se acaban al cerrar los ojos: sin entradas no hay dibujos, y la pantalla
/// deja de recomponerse.
nonisolated struct CompasDeLaGotaViva: TimelineSchedule {
    var vigilia = VigiliaDeLaGota()

    static let respirando: TimeInterval = 1.0 / 8.0
    static let enUnGesto: TimeInterval = 1.0 / 30.0

    /// Los segundos que faltan para el gesto siguiente; 0 dentro de uno.
    static func hastaElGesto(segundo t: Double) -> Double {
        let parpadeo = t - (t / MascotaPose.parpadeoViva).rounded(.down) * MascotaPose.parpadeoViva
        let salto = t - (t / MascotaPose.saltoViva).rounded(.down) * MascotaPose.saltoViva
        let abre = MascotaPose.parpadeoViva * MascotaPose.inicioParpadeoViva
        if parpadeo >= abre || salto < MascotaPose.duracionSaltoViva { return 0 }
        return min(abre - parpadeo, MascotaPose.saltoViva - salto)
    }

    static func espera(segundo t: Double) -> TimeInterval {
        let falta = hastaElGesto(segundo: t)
        return falta <= enUnGesto ? enUnGesto : min(respirando, falta)
    }

    func entries(from inicio: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
        var siguiente: Date? = inicio
        return AnyIterator {
            guard let actual = siguiente else { return nil }
            siguiente = vigilia.siguiente(a: actual)
            return actual
        }
    }
}

/// Cuándo se duerme la Gota viva del «+» y cuándo despertó. Pura: la hora la pone `VigiaDeLaGota`, que oye los toques.
nonisolated struct VigiliaDeLaGota: Equatable, Sendable {
    /// Cuándo empieza a dormirse. `nil`: despierta.
    var duerme: Date?
    /// Cuándo la despertó un toque. Solo dura lo que tarda en abrir los ojos.
    var desperto: Date?

    /// Lo que tarda en cerrar los ojos al dormirse y en abrirlos al despertar.
    static let transicion: TimeInterval = 0.4

    /// Cuándo se duerme si a las `ahora` ya toca: al acabar la respiración en curso y sin cortar un saltito.
    static func horaDeDormir(desde ahora: Date) -> Date {
        let t = ahora.timeIntervalSinceReferenceDate
        let fin = (t / MascotaPose.respiracionViva).rounded(.up) * MascotaPose.respiracionViva
        let salto = fin - (fin / MascotaPose.saltoViva).rounded(.down) * MascotaPose.saltoViva
        let trasElSalto = salto < MascotaPose.duracionSaltoViva ? fin + MascotaPose.duracionSaltoViva - salto : fin
        return Date(timeIntervalSinceReferenceDate: trasElSalto)
    }

    /// Cuánto lleva cerrando los ojos, de 0 (despierta) a 1 (dormida).
    func sueno(en fecha: Date) -> Double {
        if let duerme, fecha >= duerme { return min(1, fecha.timeIntervalSince(duerme) / Self.transicion) }
        if let desperto, fecha >= desperto { return max(0, 1 - fecha.timeIntervalSince(desperto) / Self.transicion) }
        return 0
    }

    /// El dibujo que sigue al de `fecha`, o `nil` si ya duerme y no hay más que dibujar.
    func siguiente(a fecha: Date) -> Date? {
        if let duerme, fecha >= duerme {
            let fin = duerme.addingTimeInterval(Self.transicion)
            return fecha >= fin ? nil : min(fecha.addingTimeInterval(CompasDeLaGotaViva.enUnGesto), fin)
        }
        let espera = sueno(en: fecha) > 0
            ? CompasDeLaGotaViva.enUnGesto
            : CompasDeLaGotaViva.espera(segundo: fecha.timeIntervalSinceReferenceDate)
        let siguiente = fecha.addingTimeInterval(espera)
        return duerme.map { min($0, siguiente) } ?? siguiente
    }
}

extension VigiliaDeLaGota {
    /// La pose de la Gota viva a esa hora: su movimiento de siempre, quieta con los ojos cerrados si duerme, y de una a
    /// otra sin saltos. Al dormirse parte de la pose en que paró: un saltito que tocara justo entonces no empieza.
    @MainActor
    func pose(en fecha: Date) -> MascotaPose {
        let sueno = sueno(en: fecha)
        let viva = duerme.map { min($0, fecha) } ?? fecha
        let despierta = MascotaPose.vivaDelMas(segundo: viva.timeIntervalSinceReferenceDate)
        return sueno == 0 ? despierta : despierta.durmiendose(CGFloat(sueno))
    }
}

/// Cómo se mueve una Gota animada.
enum MascotaRitmo: Equatable, Sendable {
    /// El ciclo de su estado (`MascotaPose.en`): lo de siempre.
    case delEstado
    /// La Gota viva del «+»: respira, parpadea cada ~4 s y da un saltito cada ~12 s (`MascotaPose.vivaDelMas`).
    case vivaDelMas
    /// La Gota que habla: un saltito al aparecer, contado desde esa fecha, y quieta después (`MascotaPose.saludo`).
    case saludo(desde: Date)

    func pose(_ estado: MascotaEstado, en fecha: Date) -> MascotaPose {
        switch self {
        case .delEstado: return MascotaPose.en(estado, segundo: fecha.timeIntervalSinceReferenceDate)
        case .vivaDelMas: return MascotaPose.vivaDelMas(segundo: fecha.timeIntervalSinceReferenceDate)
        case .saludo(let desde): return MascotaPose.saludo(segundo: fecha.timeIntervalSince(desde))
        }
    }
}

// MARK: - Los ritmos propios (card YAL-620)

extension MascotaPose {
    /// Lo que dura el saludo de la Gota que habla; después, quieta.
    static let duracionSaludo: Double = 1.4
    /// La Gota viva del «+»: parpadea cada 4 s y da un saltito de 1,4 s cada 12 s (opción 6C).
    nonisolated static let parpadeoViva: Double = 4
    /// Lo que dura una respiración.
    nonisolated static let respiracionViva: Double = 3.6
    nonisolated static let saltoViva: Double = 12
    /// En qué punto de su ciclo de 4 s empieza a cerrar los ojos.
    nonisolated static let inicioParpadeoViva: Double = 0.93
    nonisolated static let duracionSaltoViva: Double = 1.4

    /// El saludo de la Gota que habla, `t` segundos después de aparecer: un saltito corto y quieta después.
    static func saludo(segundo t: Double) -> MascotaPose {
        var p = MascotaPose()
        guard t >= 0, t < duracionSaludo else { return p }
        saltito(&p, t / duracionSaludo, altura: 18)
        return p
    }

    /// La Gota viva del «+» en el segundo `t`: respira (3,6 s, como `reposo`), parpadea cada 4 s y da un saltito cada
    /// 12 s. Cara de reposo. El saltito sube 16 de 200 (≈4 pt a 48 pt): se nota sin distraer y no sale del cuadro.
    static func vivaDelMas(segundo t: Double) -> MascotaPose {
        var p = MascotaPose()
        let r = suave(fraccion(t, respiracionViva))
        p.cuerpoEscalaX = 1 + 0.025 * r
        p.cuerpoEscalaY = 1 - 0.035 * r
        p.ojosEscalaY = interpola(fraccion(t, parpadeoViva), [(0, 1), (inicioParpadeoViva, 1), (0.96, ojosCerrados), (1, 1)])
        let enElSalto = fraccion(t, saltoViva) * saltoViva
        if enElSalto < duracionSaltoViva {
            saltito(&p, enElSalto / duracionSaltoViva, altura: 16)
        }
        return p
    }

    /// Los ojos cerrados de la Gota viva: los del parpadeo.
    static let ojosCerrados: CGFloat = 0.1

    /// Esta pose de la Gota viva camino de dormirse: con `sueno` 1, quieta, asentada y con los ojos cerrados.
    func durmiendose(_ sueno: CGFloat) -> MascotaPose {
        func hacia(_ desde: CGFloat, _ hasta: CGFloat) -> CGFloat { desde + (hasta - desde) * sueno }
        var p = self
        p.desplazamientoY = hacia(desplazamientoY, 0)
        p.escalaX = hacia(escalaX, 1)
        p.escalaY = hacia(escalaY, 1)
        p.cuerpoEscalaX = hacia(cuerpoEscalaX, 1)
        p.cuerpoEscalaY = hacia(cuerpoEscalaY, 1)
        p.ojosEscalaY = hacia(ojosEscalaY, min(ojosEscalaY, Self.ojosCerrados))
        return p
    }

    /// Un salto corto, de 0 a 1: se agacha, sube `altura` (unidades del lienzo de 200), cae y se asienta. Más corto
    /// que el `hop` de los estados: es un gesto de presencia, no una celebración.
    static func saltito(_ p: inout MascotaPose, _ u: Double, altura: CGFloat) {
        p.desplazamientoY = interpola(u, [(0, 0), (0.15, 0), (0.35, -altura), (0.55, 0), (1, 0)])
        p.escalaX = interpola(u, [(0, 1), (0.15, 1.08), (0.35, 0.95), (0.55, 1.06), (0.7, 1), (1, 1)])
        p.escalaY = interpola(u, [(0, 1), (0.15, 0.9), (0.35, 1.06), (0.55, 0.93), (0.7, 1), (1, 1)])
    }
}

extension EnvironmentValues {
    /// `false` dentro de `.mascotaSinAnimar()`: las mascotas de dentro se pintan quietas.
    @Entry var mascotaAnimacionPermitida: Bool = true
}

extension View {
    /// Las mascotas de dentro no se mueven aunque se pidan animadas. Para listas que se desplazan y para cualquier
    /// pantalla que ya tenga otra mascota animada (`MascotaReglas.animadasALaVez`).
    func mascotaSinAnimar() -> some View {
        environment(\.mascotaAnimacionPermitida, false)
    }
}

#if DEBUG
#Preview("Estados") {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))]) {
            ForEach(MascotaEstado.allCases, id: \.self) { estado in
                VStack {
                    MascotaGota(estado: estado, lado: 64, animada: true)
                    Text(estado.rawValue).font(.caption2)
                }
            }
        }
        .padding()
    }
}
#endif
