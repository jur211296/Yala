//
//  PrediccionGastoVistas.swift
//  Yala
//
//  Las piezas que pintan la predicción del cierre del mes (lote 1 de «Presupuestos y avisos con IA» 2.4), iguales en la
//  fila y la hoja de una línea del Flujo de caja y en la fila y el detalle de un presupuesto: la barra (lo real sólido,
//  lo predicho rayado, el rango marcado y la marca de lo planeado), la frase («Cierras en ~S/ 1,160.00 · S/ 260.00 sobre
//  lo planeado»), la tarjeta de la hoja («De dónde sale») y el aviso de «Desde el 1 de enero…». Ámbar si pasa lo
//  planeado y verde si queda por debajo: nunca rojo, porque es una estimación, no algo que ya pasó.
//

import SwiftData
import SwiftUI

// MARK: - Colores

/// El ámbar y el verde de la predicción. Como TEXTO, tonos oscuros en claro (el naranja y el verde del sistema no llegan
/// al 4,5:1 sobre la tarjeta blanca) y los del sistema en oscuro; como relleno, los del sistema.
enum PrediccionGastoColor {
    // A11Y-DM: par claro/oscuro propio; #9A5800 da 5,6:1 y #1D7A3A 5,4:1 sobre blanco.
    static let ambarTexto = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor.systemOrange : UIColor(red: 0.604, green: 0.345, blue: 0, alpha: 1)
    })
    // A11Y-DM: ver arriba.
    static let verdeTexto = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor.systemGreen : UIColor(red: 0.114, green: 0.478, blue: 0.227, alpha: 1)
    })
    static let ambarRelleno = DS.Semantic.warningForeground
    static let verdeRelleno = DS.Semantic.successForeground

    static func texto(sePasa: Bool) -> Color { sePasa ? ambarTexto : verdeTexto }
    static func relleno(sePasa: Bool) -> Color { sePasa ? ambarRelleno : verdeRelleno }
}

// MARK: - Lógica de lo que se enseña

enum PrediccionGastoTexto {
    /// La cifra con la que se compara con lo planeado: el cierre (también con poca certeza, el centro del rango).
    static func cierre(_ resultado: PrediccionGasto.Resultado) -> Double? {
        switch resultado {
        case .prediccion(let prediccion): return prediccion.cierre
        case .pagosPlanificados(let cierre): return cierre
        case .sinHistoria: return nil
        }
    }

    /// La predicción pasa lo planeado (con medio céntimo de tolerancia).
    static func sePasa(cierre: Double, planeado: Double) -> Bool { cierre - planeado >= 0.005 }

    /// La diferencia lleva «≈»: lo aproximado de lo gastado y del límite pesa en ella (`ApproximateMarkThreshold`, contra
    /// su valor absoluto, que es lo que se enseña). Es una resta de dos cifras dudosas, como lo que queda de la fila.
    static func diferenciaEsAproximada(cierre: Double, planeado: Double, magnitudAproximada: Double) -> Bool {
        ApproximateMarkThreshold.marks(approximate: magnitudAproximada, total: abs(cierre - planeado))
    }

    /// «S/ 260.00 sobre lo planeado» / «S/ 140.00 por debajo» / «Justo en lo planeado»; `nil` sin nada planeado.
    static func diferencia(cierre: Double, planeado: Double, formato: (Double) -> String) -> String? {
        guard planeado > 0 else { return nil }
        let diferencia = cierre - planeado
        if abs(diferencia) < 0.005 { return L10n.PresupuestosIAPrediccion.justo }
        return diferencia > 0
            ? L10n.PresupuestosIAPrediccion.sobre(formato(diferencia))
            : L10n.PresupuestosIAPrediccion.debajo(formato(-diferencia))
    }

    /// «Cierras en ~S/ 1,160.00», o con poca certeza «Cierras entre S/ 950.00 y S/ 1,450.00».
    static func titulo(_ prediccion: PrediccionGasto.Prediccion, formato: (Double) -> String) -> String {
        prediccion.certeza == .poca
            ? L10n.PresupuestosIAPrediccion.entre(formato(prediccion.minimo), formato(prediccion.maximo))
            : L10n.PresupuestosIAPrediccion.cierras(formato(prediccion.cierre))
    }

    /// Las frases de «De dónde sale»: el tramo, los días que pesan, lo aislado y la línea recta.
    static func deDonde(
        _ prediccion: PrediccionGasto.Prediccion, formato: (Double) -> String, fecha: (Date) -> String
    ) -> [String] {
        var frases = [L10n.PresupuestosIAPrediccion.deDondeBase(desde: prediccion.diaDesde, hasta: prediccion.diaHasta)]
        if let pesados = prediccion.diasPesados, pesados.dias.count == 2 {
            frases.append(L10n.PresupuestosIAPrediccion.deDondeDias(
                L10n.PresupuestosIAPrediccion.dia(pesados.dias[0]), L10n.PresupuestosIAPrediccion.dia(pesados.dias[1]),
                porcentaje: pesados.porcentaje
            ))
        }
        if prediccion.aislados.count == 1, let aislado = prediccion.aislados.first {
            frases.append(L10n.PresupuestosIAPrediccion.deDondeAislado(formato(aislado.importe), fecha: fecha(aislado.fecha)))
        } else if prediccion.aislados.count > 1 {
            frases.append(L10n.PresupuestosIAPrediccion.deDondeAislados(prediccion.aislados.count))
        }
        frases.append(L10n.PresupuestosIAPrediccion.deDondeRecta(formato(prediccion.lineaRecta)))
        return frases
    }

    /// «1 de enero», con el idioma de la app.
    static func fecha(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = AppLocale.current
        formatter.setLocalizedDateFormatFromTemplate("dMMMM")
        return formatter.string(from: date)
    }
}

extension PrediccionGasto.Aislado {
    /// El día del aislado (para nombrarlo).
    var fecha: Date {
        Calendar.current.date(byAdding: .day, value: dia - 1, to: mes) ?? mes
    }
}

// MARK: - Barra

/// Lo real sólido, lo predicho rayado hasta el cierre, el rango marcado encima y la marca de lo planeado.
struct PrediccionGastoBarra: View {
    let gastado: Double
    let planeado: Double
    let resultado: PrediccionGasto.Resultado
    let currencyCode: String
    var height: CGFloat = DS.Sizing.budgetProgressBarHeight

    @Environment(AppPreferences.self) private var appPreferences
    @State private var ancho: CGFloat = 0

    private var cierre: Double { PrediccionGastoTexto.cierre(resultado) ?? gastado }
    private var rango: (Double, Double)? {
        guard case .prediccion(let prediccion) = resultado else { return nil }
        return (prediccion.minimo, prediccion.maximo)
    }
    private var escala: Double {
        max(planeado, rango?.1 ?? 0, cierre, gastado, 0.01) * 1.08
    }
    private func x(_ valor: Double) -> CGFloat { ancho * CGFloat(max(0, valor) / escala) }
    private var sePasa: Bool { PrediccionGastoTexto.sePasa(cierre: cierre, planeado: planeado) }

    var body: some View {
        VStack(spacing: DS.Spacing.xxs) {
            // El rango: una línea fina con sus dos extremos, encima de la barra.
            ZStack(alignment: .leading) {
                Color.clear.frame(height: 6)
                if let (minimo, maximo) = rango, maximo - minimo > 0.005 {
                    Capsule()
                        .fill(PrediccionGastoColor.relleno(sePasa: sePasa).opacity(0.55))
                        .frame(width: max(2, x(maximo) - x(minimo)), height: 3)
                        .offset(x: x(minimo))
                }
            }
            Capsule()
                .fill(DS.Semantic.neutralBackground)
                .frame(height: height)
                .overlay(alignment: .leading) {
                    HStack(spacing: DS.Spacing.none) {
                        Rectangle()
                            .fill(Color.electricIndigo)
                            .frame(width: x(gastado))
                        PrediccionRayas(color: PrediccionGastoColor.relleno(sePasa: sePasa))
                            .frame(width: max(0, x(cierre) - x(gastado)))
                    }
                    .frame(height: height)
                    .clipShape(Capsule())
                }
                .overlay(alignment: .leading) {
                    if planeado > 0 {
                        Rectangle()
                            .fill(Color.primary.opacity(0.7))
                            .frame(width: 2, height: height + 6)
                            .offset(x: x(planeado) - 1)
                    }
                }
        }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { ancho = $0 }
        .accessibilityElement()
        .accessibilityLabel(L10n.PresupuestosIAPrediccion.barra(
            gastado: appPreferences.currency(gastado, currencyCode: currencyCode),
            cierre: appPreferences.currency(cierre, currencyCode: currencyCode),
            planeado: appPreferences.currency(planeado, currencyCode: currencyCode)
        ))
        .accessibilityIdentifier("prediccion_barra")
    }
}

/// Rayas diagonales: lo que se espera, no lo que pasó (el mismo código que la barra real/estimado del Flujo de caja).
private struct PrediccionRayas: View {
    let color: Color

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(color.opacity(0.18)))
            let paso: CGFloat = 5
            var x: CGFloat = -size.height
            var rayas = Path()
            while x < size.width {
                rayas.move(to: CGPoint(x: x, y: size.height))
                rayas.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += paso
            }
            context.stroke(rayas, with: .color(color.opacity(0.85)), lineWidth: 1.5)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Frase

/// «Cierras en ~S/ 1,160.00 · S/ 260.00 sobre lo planeado» (la parte de la diferencia en ámbar o verde), con poca
/// certeza «Cierras entre … y …» y la línea «Poca certeza…»; en una línea de pagos, «Cierra en S/ 379.80: pagos
/// planificados». Sin historia no dice nada: lo dice el aviso de arriba.
struct PrediccionGastoFrase: View {
    let resultado: PrediccionGasto.Resultado
    let planeado: Double
    let currencyCode: String
    /// En un detalle, con 3 a 11 meses dice además el rango («Rango probable: … , con 3 meses de historia»).
    var conRango = false
    /// Cuánto de lo gastado y del límite salió de una tasa aproximada (suma de magnitudes): decide el «≈» de la
    /// diferencia con lo planeado (`PrediccionGastoTexto.diferenciaEsAproximada`).
    var magnitudAproximada: Double = 0

    @Environment(AppPreferences.self) private var appPreferences

    private func formato(_ valor: Double) -> String {
        formato(valor, isEstimate: false)
    }

    private func formato(_ valor: Double, isEstimate: Bool) -> String {
        appPreferences.currency(valor, currencyCode: currencyCode, isEstimate: isEstimate)
            .replacingOccurrences(of: " ", with: "\u{00A0}")
    }

    var body: some View {
        switch resultado {
        case .sinHistoria:
            EmptyView()
        case .pagosPlanificados(let cierre):
            Text(L10n.PresupuestosIAPrediccion.pagosFila(formato(cierre)))
                .font(DS.Typography.captionSmall)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("prediccion_pagos")
        case .prediccion(let prediccion):
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                principal(prediccion)
                if prediccion.certeza == .poca {
                    Text(L10n.PresupuestosIAPrediccion.pocaCerteza(meses: prediccion.meses))
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("prediccion_poca_certeza")
                } else if conRango {
                    Text(L10n.PresupuestosIAPrediccion.rango(
                        formato(prediccion.minimo), formato(prediccion.maximo), meses: prediccion.meses
                    ))
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("prediccion_rango")
                }
            }
            .font(DS.Typography.captionSmall)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("prediccion_frase")
        }
    }

    private func principal(_ prediccion: PrediccionGasto.Prediccion) -> Text {
        let titulo = Text(PrediccionGastoTexto.titulo(prediccion, formato: formato)).foregroundStyle(.primary)
        let aproximada = PrediccionGastoTexto.diferenciaEsAproximada(
            cierre: prediccion.cierre, planeado: planeado, magnitudAproximada: magnitudAproximada)
        guard let diferencia = PrediccionGastoTexto.diferencia(
            cierre: prediccion.cierre, planeado: planeado, formato: { formato($0, isEstimate: aproximada) }
        ) else { return titulo }
        let sePasa = PrediccionGastoTexto.sePasa(cierre: prediccion.cierre, planeado: planeado)
        return Text("\(titulo) · \(Text(diferencia).foregroundStyle(PrediccionGastoColor.texto(sePasa: sePasa)))")
    }
}

// MARK: - Tarjeta de la hoja

/// La hoja de una línea del Flujo de caja: «Cierras en ~S/ X», el rango o «tómalo como una pista», la diferencia con lo
/// planeado y «De dónde sale». En una línea de pagos, «Cierra en S/ X» y por qué; sin historia, desde cuándo.
struct PrediccionGastoTarjeta: View {
    let resultado: PrediccionGasto.Resultado
    let planeado: Double
    let currencyCode: String

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    private func formato(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: currencyCode).replacingOccurrences(of: " ", with: "\u{00A0}")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            switch resultado {
            case .sinHistoria(let desde):
                Text(L10n.PresupuestosIAPrediccion.sinHistoriaTitulo)
                    .font(DS.Typography.label.weight(.semibold))
                Text(L10n.PresupuestosIAPrediccion.sinHistoriaDetalle(PrediccionGastoTexto.fecha(desde)))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
            case .pagosPlanificados(let cierre):
                Text(L10n.PresupuestosIAPrediccion.pagosTitulo(formato(cierre)))
                    .font(DS.Typography.label.weight(.semibold))
                Text(L10n.PresupuestosIAPrediccion.pagosDetalle)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
            case .prediccion(let prediccion):
                Text(PrediccionGastoTexto.titulo(prediccion, formato: formato))
                    .font(DS.Typography.label.weight(.semibold))
                Text(prediccion.certeza == .poca
                     ? L10n.PresupuestosIAPrediccion.pista(meses: prediccion.meses)
                     : L10n.PresupuestosIAPrediccion.rango(
                        formato(prediccion.minimo), formato(prediccion.maximo), meses: prediccion.meses))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                if prediccion.certeza == .poca {
                    Text(L10n.PresupuestosIAPrediccion.pocaCerteza(meses: prediccion.meses))
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                }
                if let diferencia = PrediccionGastoTexto.diferencia(
                    cierre: prediccion.cierre, planeado: planeado, formato: formato
                ) {
                    Text(diferencia)
                        .font(DS.Typography.captionSmall.weight(.semibold))
                        .foregroundStyle(PrediccionGastoColor.texto(
                            sePasa: PrediccionGastoTexto.sePasa(cierre: prediccion.cierre, planeado: planeado)))
                        .accessibilityIdentifier("prediccion_tarjeta_diferencia")
                }
                deDonde(prediccion)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Spacing.md)
        .background(DS.Semantic.neutralBackground.opacity(0.5), in: RoundedRectangle(cornerRadius: DS.Radius.sm))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("prediccion_tarjeta")
    }

    private func deDonde(_ prediccion: PrediccionGasto.Prediccion) -> some View {
        let frases = PrediccionGastoTexto.deDonde(prediccion, formato: formato, fecha: { PrediccionGastoTexto.fecha($0) })
        return Text("\(Text(L10n.PresupuestosIAPrediccion.deDondeTitulo).bold()) \(frases.joined(separator: " "))")
            .font(DS.Typography.captionSmall)
            .foregroundStyle(.secondary)
            .padding(.top, DS.Spacing.xxs)
            .accessibilityIdentifier("prediccion_de_donde")
    }
}

// MARK: - Aviso sin historia

/// «Desde el 1 de enero, con un mes completo de registros, cada línea te dice cómo cierra el mes.»
struct PrediccionGastoAvisoSinHistoria: View {
    let desde: Date
    var presupuesto = false

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        HStack(alignment: .top, spacing: DS.Spacing.sm) {
            Image(systemName: "sparkles")
                .font(DS.Typography.label)
                .foregroundStyle(theme.accentText)
                .accessibilityHidden(true)
            Text(presupuesto
                 ? L10n.PresupuestosIAPrediccion.sinHistoriaPresupuesto(PrediccionGastoTexto.fecha(desde))
                 : L10n.PresupuestosIAPrediccion.sinHistoriaAviso(PrediccionGastoTexto.fecha(desde)))
                .font(DS.Typography.captionSmall)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(DS.Spacing.md)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.md))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("prediccion_sin_historia")
    }
}

// MARK: - Presupuestos

/// La predicción en la fila de un presupuesto (una línea bajo la barra). La lista se pinta sin esperarla (YAL-912): mientras
/// `PrediccionPresupuestoMemoria` la calcula por tramos, la fila guarda su sitio con la misma frase invisible, así que al
/// llegar nada se mueve. El `.task` cuelga de esa frase, que siempre pinta algo cuando falta calcular: colgado de una vista
/// vacía no correría nunca (`swiftui-ds.md`).
struct PrediccionPresupuestoFila: View {
    let summary: BudgetSummary
    let currencyCode: String
    /// En el detalle: la barra, el rango y «Para llegar…».
    var detalle = false
    /// Cuánto de lo gastado salió de una tasa aproximada (`BudgetsViewModel.spentApproximateMagnitudes`). Con la parte
    /// aproximada del límite decide el «≈» de la diferencia.
    var gastadoAproximado: Double = 0

    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        if let estado = estado() {
            contenido(estado.resultado)
                .opacity(estado.lista ? 1 : 0)
                .accessibilityHidden(!estado.lista)
                .task(id: estado.falta) { pedir(estado.falta) }
        }
        #if DEBUG
        // Solo XCUITest con `-uitest-prediccion`: un marcador que existe hasta sembrar.
        if PrediccionGastoSiembra.pendiente {
            Color.clear.frame(width: 1, height: 1)
                .onAppear { PrediccionGastoSiembra.sembrarSiHaceFalta(context: modelContext) }
        }
        // Solo XCUITest con `-uitest-limite-aproximado` (lote 4): el mismo marcador para el límite con «≈».
        if LimiteAproximadoSiembra.pendiente {
            Color.clear.frame(width: 1, height: 1)
                .onAppear { LimiteAproximadoSiembra.sembrarSiHaceFalta(context: modelContext) }
        }
        #endif
    }

    @ViewBuilder
    private func contenido(_ resultado: PrediccionGasto.Resultado) -> some View {
        let limite = PrediccionGastoEntrada.limiteParaPrediccion(summary)
        switch resultado {
        case .sinHistoria(let desde):
            if detalle { PrediccionGastoAvisoSinHistoria(desde: desde, presupuesto: true) }
        case .pagosPlanificados:
            EmptyView()
        case .prediccion(let prediccion):
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                if detalle {
                    PrediccionGastoBarra(
                        gastado: summary.spent, planeado: limite, resultado: resultado, currencyCode: currencyCode
                    )
                }
                PrediccionGastoFrase(
                    resultado: resultado, planeado: limite, currencyCode: currencyCode, conRango: detalle,
                    magnitudAproximada: gastadoAproximado + (summary.limitResult?.magnitudAproximada ?? 0))
                if detalle, prediccion.certeza != .poca,
                   PrediccionGastoTexto.sePasa(cierre: prediccion.cierre, planeado: limite),
                   let porDia = PrediccionGasto.porDiaParaLlegar(
                    limite: limite, gastado: summary.spent, gastadoHoy: summary.spentToday,
                    diasQueQuedan: summary.daysRemaining) {
                    Text(L10n.PresupuestosIAPrediccion.paraLlegar(
                        appPreferences.currency(porDia, currencyCode: currencyCode),
                        ultimoDia: PrediccionGasto.ultimoDia(de: .now, calendar: .current)
                    ))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("prediccion_para_llegar")
                }
            }
        }
    }

    /// Mira antes de leer: la fila puede repintarse con el presupuesto ya borrado (card f8rj).
    private func estado() -> PrediccionPresupuestoMemoria.Estado? {
        guard !summary.budget.isDeleted, summary.budget.modelContext != nil else { return nil }
        return PrediccionPresupuestoMemoria.shared.estado(
            budget: summary.budget, gastado: summary.spent, daysRemaining: summary.daysRemaining,
            dataVersion: SessionState.shared.dataVersion, context: modelContext
        )
    }

    private func pedir(_ pedido: PrediccionPresupuestoMemoria.Pedido?) {
        guard let pedido, !summary.budget.isDeleted, summary.budget.modelContext != nil else { return }
        PrediccionPresupuestoMemoria.shared.pedir(
            pedido, budget: summary.budget, gastado: summary.spent, context: modelContext)
    }
}

// MARK: - Carga en el detalle del mes

/// Calcula la predicción del mes cuando cambia su clave. En un modificador propio: el `body` del detalle del mes ya va
/// largo, y el compilador del CI tipa peor (regla de `swiftui-ds.md`).
struct PrediccionGastoCargaDelMes: ViewModifier {
    let clave: String
    let cargar: () -> Void

    func body(content: Content) -> some View {
        content.task(id: clave) { cargar() }
    }
}
