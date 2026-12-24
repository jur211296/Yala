//
//  ConciliadorLecturaView.swift
//  Yala
//
//  Mientras se lee y se compara. Con la mascota, «Trabaja contigo» (maqueta B1 del 22-dic-2026, card YAL-725): la Gota
//  grande con un gesto por paso, el título y la cuenta centrados, y los cuatro pasos con el activo en negrita y un detalle
//  debajo. Con la mascota apagada, la lista de pasos de siempre.
//
//  Mientras se ve con la Gota, los tres últimos pasos y el gesto final duran lo justo para verse (`ConciliadorEspera`).
//

import SwiftUI

struct ConciliadorLecturaView: View {
    let modelo: ConciliadorModelo

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento

    var body: some View {
        if appPreferences.muestraMascota(en: .vaciosErroresCarga) {
            ConciliadorLecturaConGota(modelo: modelo)
                .onAppear { ConciliadorEspera.shared.entra(modelo.id, reducirMovimiento: reducirMovimiento) }
                .onDisappear { ConciliadorEspera.shared.sale(modelo.id) }
        } else {
            ConciliadorLecturaSinGota(modelo: modelo)
        }
    }
}

// MARK: - Con la Gota

/// Los pasos de «Conciliar con tu banco» y el gesto de cada uno, sin pantalla.
enum ConciliadorLecturaPasos {
    /// Un gesto por paso, en el orden de `ConciliadorModelo.paso`: leer, leído, comparar, otro nombre y hecho.
    static func gesto(paso: Int) -> MascotaEstado {
        switch paso {
        case ..<1: .pensando
        case 1: .propone
        case 2: .cuentaSinTomarPartido
        case 3: .ayuda
        default: .loHizo
        }
    }

    /// `todas`: si se leyeron todas las páginas del archivo. Si alguna falló o quedó fuera, no se dice que sí.
    static func pasos(paso: Int, pagina: Int?, paginas: Int, todas: Bool, leidos: Int,
                      mes: DateInterval) -> [PasoDeEspera] {
        func estado(_ indice: Int) -> PasoDeEspera.Estado {
            indice < paso ? .hecho : (indice == paso ? .activo : .falta)
        }
        func segun(_ indice: Int, falta: String, activo: String, hecho: String) -> String {
            switch estado(indice) {
            case .falta: falta
            case .activo, .aviso: activo
            case .hecho: hecho
            }
        }
        let leyendo = pagina.flatMap { paginas > 1 ? L10n.Importar24.readingPage($0, of: paginas) : nil }
            ?? ConciliadorTexto.pasoLeer
        let extremos = ConciliadorTexto.extremos(mes)
        return [
            PasoDeEspera(id: "leer", texto: segun(0, falta: leyendo, activo: leyendo,
                                                  hecho: todas ? MascotaEsperas1Texto.paginasLeidas(paginas) : leyendo),
                         detalle: paso == 0 ? (leidos > 0 ? MascotaEsperas1Texto.movimientosHastaAhora(leidos)
                                                          : MascotaEsperas1Texto.puedeTardar) : nil,
                         estado: estado(0)),
            PasoDeEspera(id: "leidos", texto: segun(1, falta: MascotaEsperas1Texto.contarMovimientos,
                                                    activo: ConciliadorTexto.pasoLeido(leidos),
                                                    hecho: ConciliadorTexto.pasoLeido(leidos)),
                         estado: estado(1)),
            PasoDeEspera(id: "comparar", texto: segun(2, falta: MascotaEsperas1Texto.compararFalta,
                                                      activo: MascotaEsperas1Texto.compararActivo,
                                                      hecho: MascotaEsperas1Texto.compararHecho),
                         detalle: paso == 2 ? MascotaEsperas1Texto.delAl(extremos.desde, extremos.hasta) : nil,
                         estado: estado(2)),
            PasoDeEspera(id: "nombres", texto: segun(3, falta: MascotaEsperas1Texto.nombresFalta,
                                                     activo: ConciliadorTexto.pasoNombres,
                                                     hecho: MascotaEsperas1Texto.nombresHecho),
                         detalle: paso == 3 ? MascotaEsperas1Texto.nombresEjemplo : nil,
                         estado: estado(3)),
        ]
    }
}

private struct ConciliadorLecturaConGota: View {
    let modelo: ConciliadorModelo

    /// La parte del alto que queda libre sobre la Gota.
    private static let aireDeArriba: CGFloat = 0.08

    var body: some View {
        GeometryReader { hueco in
            ScrollView {
                contenido
                    .padding(DS.Spacing.lg)
                    .readableColumn()
                    // Anclado arriba, no centrado: el detalle de un paso aparece y desaparece, y la Gota no se mueve de sitio.
                    .padding(.top, hueco.size.height * Self.aireDeArriba)
                    .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var contenido: some View {
        VStack(spacing: DS.Spacing.xl) {
            GotaDeEspera(estado: ConciliadorLecturaPasos.gesto(paso: modelo.paso), sigue: modelo.paso < 4)
                .mascotaContexto(.bienvenida)
            VStack(spacing: DS.Spacing.xs) {
                Text(ConciliadorTexto.comparando(modelo.mes))
                    .font(DS.Typography.title2)
                    .foregroundStyle(.thPrimaryText)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("conciliador_reading_title")
                Text(modelo.cuenta.name)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thSecondaryText)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            PasosDeEspera(pasos: ConciliadorLecturaPasos.pasos(
                paso: modelo.paso, pagina: modelo.paginaEnCurso, paginas: modelo.lector.paginas.count,
                todas: modelo.lector.paginasFuera == 0 && modelo.lector.paginasFallidas.isEmpty,
                leidos: modelo.lector.paginas.reduce(0) { $0 + ($1.respuesta?.transactions.count ?? 0) },
                mes: modelo.mes))
            Label(ConciliadorTexto.notaLectura, systemImage: "sparkles")
                .font(DS.Typography.caption)
                .foregroundStyle(.thSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Sin la Gota

/// La lista de pasos de siempre.
private struct ConciliadorLecturaSinGota: View {
    let modelo: ConciliadorModelo

    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Paso: Identifiable {
        let id: Int
        let texto: String
    }

    private var pasos: [Paso] {
        let leyendo: String
        if let pagina = modelo.paginaEnCurso, modelo.lector.paginas.count > 1 {
            leyendo = L10n.Importar24.readingPage(pagina, of: modelo.lector.paginas.count)
        } else {
            leyendo = ConciliadorTexto.pasoLeer
        }
        let leidos = modelo.lector.paginas.reduce(0) { $0 + ($1.respuesta?.transactions.count ?? 0) }
        return [
            Paso(id: 0, texto: leyendo),
            Paso(id: 1, texto: ConciliadorTexto.pasoLeido(leidos)),
            Paso(id: 2, texto: ConciliadorTexto.pasoComparar(modelo.mes)),
            Paso(id: 3, texto: ConciliadorTexto.pasoNombres),
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text(ConciliadorTexto.comparando(modelo.mes))
                        .font(DS.Typography.title2)
                        .foregroundStyle(.thPrimaryText)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("conciliador_reading_title")
                    Text(modelo.cuenta.name)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thSecondaryText)
                }
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    ForEach(pasos) { paso in
                        HStack(spacing: DS.Spacing.md) {
                            marca(paso.id)
                            Text(paso.texto)
                                .font(DS.Typography.body)
                                .foregroundStyle(paso.id <= modelo.paso ? AnyShapeStyle(ThemeColor.thPrimaryText)
                                                                        : AnyShapeStyle(ThemeColor.thSecondaryText))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(DS.Spacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
                Label(ConciliadorTexto.notaLectura, systemImage: "sparkles")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(DS.Spacing.lg)
            .readableColumn()
        }
    }

    @ViewBuilder
    private func marca(_ indice: Int) -> some View {
        if indice < modelo.paso || (indice == 0 && modelo.paso > 0) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color.incomeAmount)
                .accessibilityHidden(true)
        } else if indice == modelo.paso {
            ProgressView()
                .controlSize(.small)
                .accessibilityHidden(true)
        } else {
            Image(systemName: "circle")
                .foregroundStyle(.thSecondaryText)
                .accessibilityHidden(true)
        }
    }
}
