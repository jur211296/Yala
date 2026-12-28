//
//  CifraRodante.swift
//  Yala
//
//  Una cifra que rueda dígito a dígito al cambiar (YAL-29, opción C). En reposo pinta el mismo `Text` de siempre; las
//  ruedas solo existen mientras giran, encima de él, y al parar coinciden con lo que ya había.
//

import SwiftUI

extension EnvironmentValues {
    /// Las cifras de esta zona ruedan al cambiar, aunque no sean la de un hero (`AmountText.animatesValue`). Lo ponen los
    /// widgets del Panel y las páginas de Estadísticas. No se pone en una lista larga (Registros): cada cifra que rueda
    /// guarda estado.
    @Entry var cifrasRuedan: Bool = false
}

// MARK: - Qué rueda (lógica pura)

/// Cómo se pasa de una cifra a otra, puesto a puesto.
enum CifraEnRuedas {
    enum Contenido: Equatable {
        /// `nil` = ese puesto no existía antes, o deja de existir.
        case digito(de: Int?, a: Int?)
        case signo(de: Character?, a: Character?)
    }

    struct Pieza: Identifiable, Equatable {
        /// El puesto contado desde la derecha: al pasar de 999 a 1,000 las unidades siguen siendo las unidades.
        let id: Int
        /// El turno contado desde la izquierda: los millares arrancan antes que las unidades.
        let turno: Int
        let contenido: Contenido
    }

    /// De izquierda a derecha.
    static func piezas(de viejo: String, a nuevo: String) -> [Pieza] {
        let antes = Array(viejo)
        let despues = Array(nuevo)
        let largo = max(antes.count, despues.count)
        return (0..<largo).map { turno in
            let puesto = largo - turno
            let a = puesto <= antes.count ? antes[antes.count - puesto] : nil
            let b = puesto <= despues.count ? despues[despues.count - puesto] : nil
            return Pieza(id: puesto, turno: turno, contenido: contenido(de: a, a: b))
        }
    }

    /// Lo que tarda en pararse el último dígito.
    static func duracion(piezas: Int) -> Duration {
        .milliseconds(1200 + Int(Double(max(piezas - 1, 0)) * Movimiento.pasoEntreDigitos * 1000))
    }

    private static func contenido(de a: Character?, a b: Character?) -> Contenido {
        let antes = a.flatMap { valor($0) }
        let despues = b.flatMap { valor($0) }
        // Dígito en los dos lados, o en el único que existe. Si uno es signo y el otro dígito («-12» → «134»), no hay
        // rueda que los una: cambia como un signo.
        if (antes != nil || a == nil) && (despues != nil || b == nil) {
            return .digito(de: antes, a: despues)
        }
        return .signo(de: a, a: b)
    }

    /// Solo 0-9: la tira de la rueda está escrita con ellos.
    private static func valor(_ c: Character) -> Int? {
        c.isASCII ? c.wholeNumberValue : nil
    }
}

// MARK: - La cifra

struct CifraRodante: View {
    let texto: String
    let font: Font
    let estilo: AnyShapeStyle

    /// Lleva un rato a la vista: el primer cálculo de una página recién montada llega quieto (la espera de
    /// `AmountText.AmountRollModifier`).
    @State private var asentada = false
    @State private var giro: Giro?

    private struct Giro: Equatable {
        let desde: String
        let numero: Int
    }

    private static let esperaAntesDeRodar: Duration = .milliseconds(600)

    var body: some View {
        Text(texto)
            .font(font)
            .foregroundStyle(estilo)
            .contentTransition(.identity)
            .opacity(giro == nil ? 1 : 0)
            .animation(nil, value: giro)
            .overlay {
                if let giro {
                    ruedas(giro).id(giro.numero).transition(.identity)
                }
            }
            .onChange(of: texto) { viejo, _ in
                guard asentada else { return }
                giro = Giro(desde: viejo, numero: (giro?.numero ?? 0) + 1)
            }
            .task {
                do { try await Task.sleep(for: Self.esperaAntesDeRodar) } catch { return }
                asentada = true
            }
            .task(id: giro?.numero) {
                guard let giro else { return }
                let piezas = max(giro.desde.count, texto.count)
                do { try await Task.sleep(for: CifraEnRuedas.duracion(piezas: piezas)) } catch { return }
                self.giro = nil
            }
    }

    /// Pegadas a la derecha: las unidades quedan junto a los decimales. Una cifra larga puede estar encogida
    /// (`minimumScaleFactor`), y las ruedas se encogen con ella: su alto natural frente al que ocupa el texto.
    private func ruedas(_ giro: Giro) -> some View {
        GeometryReader { hueco in
            let alto = hueco.size.height
            RuedasDeCifra(piezas: CifraEnRuedas.piezas(de: giro.desde, a: texto), font: font)
                .foregroundStyle(estilo)
                .fixedSize()
                .visualEffect { contenido, medida in
                    contenido.scaleEffect(
                        medida.size.height > 0 ? min(1, alto / medida.size.height) : 1, anchor: .trailing)
                }
                .frame(width: hueco.size.width, height: alto, alignment: .trailing)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

// MARK: - Las ruedas

private struct RuedasDeCifra: View {
    let piezas: [CifraEnRuedas.Pieza]
    let font: Font

    @State private var girada = false

    var body: some View {
        HStack(spacing: 0) {
            ForEach(piezas) { pieza in
                let giro = Movimiento.rueda.delay(Double(pieza.turno) * Movimiento.pasoEntreDigitos)
                switch pieza.contenido {
                case let .digito(de, a):
                    RuedaDeDigito(valor: girada ? a : de, font: font)
                        .animation(giro, value: girada)
                case let .signo(de, a):
                    let signo = girada ? a : de
                    Text(verbatim: signo.map(String.init) ?? "")
                        .font(font)
                        .contentTransition(.identity)
                        .opacity(signo == nil ? 0 : 1)
                        .animation(giro, value: girada)
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(1)
        // Una cifra se lee de izquierda a derecha en todos los idiomas.
        .environment(\.layoutDirection, .leftToRight)
        .animation(Movimiento.rueda, value: girada)
        .onAppear { girada = true }
    }
}

/// Un dígito: ocupa lo que ocupa su cifra y enseña la tira 0-9 por esa ventana.
private struct RuedaDeDigito: View {
    /// `nil` = el puesto no existe: ventana sin ancho.
    let valor: Int?
    let font: Font

    /// Una línea por cifra, con una de más en cada punta: el rebote se pasa del 0 o del 9 y no puede enseñar un vacío.
    private static let tira = "9\n0\n1\n2\n3\n4\n5\n6\n7\n8\n9\n0"
    nonisolated private static let lineas: CGFloat = 12

    var body: some View {
        let linea = CGFloat((valor ?? 0) + 1)
        Text(verbatim: "\(valor ?? 0)")
            .font(font)
            .contentTransition(.identity)
            .hidden()
            .frame(width: valor == nil ? 0 : nil)
            .overlay(alignment: .top) {
                Text(verbatim: Self.tira)
                    .font(font)
                    .lineLimit(nil)
                    .multilineTextAlignment(.center)
                    .fixedSize()
                    .visualEffect { contenido, medida in
                        contenido.offset(y: -linea * medida.size.height / Self.lineas)
                    }
            }
            // Se recorta arriba y abajo; a los lados queda sitio para el trazo que sobresale de su ancho.
            .mask { Rectangle().padding(.horizontal, -DS.Spacing.xs) }
            .opacity(valor == nil ? 0 : 1)
    }
}
