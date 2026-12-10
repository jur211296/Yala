//
//  ConciliadorLecturaView.swift
//  Yala
//
//  Mientras se lee y se compara: los pasos del maqueta, con la página en curso.
//

import SwiftUI

struct ConciliadorLecturaView: View {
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
