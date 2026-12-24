//
//  HiloDeLaNube.swift
//  Yala
//
//  La Gota chica que baja de paso en paso al activar la nube o volver a iCloud (maqueta C3, card YAL-728): ocupa el sitio de
//  la ruedita y un hilo une los pasos. Los pasos y sus cifras los pone `CloudProgressStepsView`.
//

import SwiftUI

enum HiloDeLaNubeLogica {
    /// Dónde está la Gota y con qué cara (la de `estado`: aquí solo se ve el cuerpo, sin objeto).
    struct Parada: Equatable {
        let indice: Int
        let estado: MascotaEstado
    }

    /// El lado del cuerpo solo: el mismo tamaño que la Gota de 60 pt de la maqueta, que lleva aire alrededor.
    static let lado: CGFloat = 48
    static let anchoDeColumna: CGFloat = 52
    static let altoDeFila: CGFloat = 76
    /// Lo que el hilo deja libre a cada lado de una marca, para no pasarle por detrás.
    static let aireDeMarca: CGFloat = 15

    /// `nil` si la Gota no sale: mientras se borra de iCloud lo de antes (sin mascota al borrar datos) o sin paso en marcha.
    static func parada(_ pasos: [CloudProgressStepsLogic.Step]) -> Parada? {
        if let indice = pasos.firstIndex(where: { $0.state == .active }) {
            guard let estado = cara(pasos[indice].kind) else { return nil }
            return Parada(indice: indice, estado: estado)
        }
        guard !pasos.isEmpty, pasos.allSatisfy({ $0.state == .done }) else { return nil }
        return Parada(indice: pasos.count - 1, estado: .bienvenida)
    }

    private static func cara(_ paso: CloudProgressStepsLogic.Kind) -> MascotaEstado? {
        switch paso {
        case .connect, .confirm, .bring: .ayuda
        case .prepare, .waitICloud, .review: .pensando
        case .upload, .uploadToICloud: .escucha
        case .wipePrior: nil
        }
    }
}

/// El centro de la marca de cada paso, para el hilo y la Gota.
struct CentroDePasoDeLaNube: PreferenceKey {
    static let defaultValue: [Int: Anchor<CGPoint>] = [:]
    static func reduce(value: inout [Int: Anchor<CGPoint>], nextValue: () -> [Int: Anchor<CGPoint>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Pinta el hilo entre las marcas y la Gota en el paso en marcha.
    func hiloDeLaNube(_ pasos: [CloudProgressStepsLogic.Step]) -> some View {
        overlayPreferenceValue(CentroDePasoDeLaNube.self) { centros in
            GeometryReader { proxy in
                HiloDeLaNube(pasos: pasos, centros: centros.mapValues { proxy[$0] })
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

private struct HiloDeLaNube: View {
    let pasos: [CloudProgressStepsLogic.Step]
    let centros: [Int: CGPoint]

    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @State private var desde = Date()

    private var parada: HiloDeLaNubeLogica.Parada? { HiloDeLaNubeLogica.parada(pasos) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(pasos.indices.dropLast()), id: \.self) { indice in
                if let arriba = centros[indice], let abajo = centros[indice + 1] {
                    tramo(desde: arriba, hasta: abajo, hecho: pasos[indice].state == .done)
                }
            }
            if let parada, let centro = centros[parada.indice] {
                MascotaGota(estado: parada.estado, lado: HiloDeLaNubeLogica.lado, paleta: MascotaPaleta(tema: theme),
                            animada: true, sombra: false, encuadre: .cuerpo, ritmo: .saludo(desde: desde))
                    .position(centro)
            }
        }
        // Baja al cambiar de paso; una fila que crece (su cifra, el texto) no la hace viajar.
        .dsAnimation(.easeInOut(duration: DS.Animation.slow), value: parada?.indice, reduceMotion: reducirMovimiento)
        .onChange(of: parada?.indice) { desde = Date() }
    }

    private func tramo(desde arriba: CGPoint, hasta abajo: CGPoint, hecho: Bool) -> some View {
        let alto = max(0, abajo.y - arriba.y - 2 * HiloDeLaNubeLogica.aireDeMarca)
        return Capsule()
            .fill(hecho ? AnyShapeStyle(DS.Semantic.successForeground) : AnyShapeStyle(theme.cardBorder))
            .frame(width: 2, height: alto)
            .position(x: arriba.x, y: (arriba.y + abajo.y) / 2)
    }
}
