//
//  PresupuestosParaTiView.swift
//  Yala
//
//  Presupuestos y avisos con IA 2.4, lote 3 (punto 7): Planificación › Presupuestos › «Presupuestos para ti». Ajustes de
//  límite y presupuestos nuevos que propone la IA, cada uno con su porqué y su casilla, y «Crear 2 y ajustar 1». Con un
//  mes de historia, solo presupuestos nuevos; con menos, el vacío explicado. Pro (P1): sin Pro no se llama al servidor.
//

import SwiftUI
import SwiftData

/// La entrada en la lista de presupuestos. Con Yala IA (punto 11 de la mascota, card YAL-453): a todo el ancho, con el
/// radio de las tarjetas de presupuesto y la Gota a la izquierda. Con Pro dice la primera propuesta («Te propongo S/ 900
/// al mes para Comidas.»); sin Pro o sin propuesta, el texto de siempre. Apagada la mascota, la chispa de siempre.
struct PresupuestosParaTiEntrada: View {
    let onTap: () -> Void
    /// Solo XCUITest: la semilla sembró algo y la lista tiene que recargar.
    var onSembrado: () -> Void = {}

    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SessionState.self) private var sessionState

    @State private var propuesta: CandidataPresupuesto?
    /// Ya se sabe si hay propuesta. Hasta entonces la burbuja guarda su sitio sin verse (YAL-912): salía con el texto
    /// genérico y ~0,2 s después lo cambiaba por la propuesta.
    @State private var decidida = false

    /// Lo que dice la burbuja se conoce sin calcular: no hay propuesta que buscar o ya se buscó con estos datos.
    private var textoDefinitivo: Bool {
        decidida || !FeatureGateService.shared.canAccess(.budgetSuggestionsAI)
            || MascotaParaTiPropuesta.guardada(dataVersion: sessionState.dataVersion) != nil
    }

    private var conMascota: Bool { appPreferences.muestraMascota(en: .presupuestosHitos) }

    private var subtitulo: String {
        guard conMascota, let vigente else { return PresupuestosIAAvisosText.ParaTi.entrada }
        return MascotaParaTiPropuesta.frase(vigente, montosOcultos: appPreferences.panelAmountsHidden)
    }

    /// La propuesta que se enseña: la buscada o, en el primer pintado, la guardada con estos datos.
    private var vigente: CandidataPresupuesto? {
        guard !decidida, FeatureGateService.shared.canAccess(.budgetSuggestionsAI) else { return propuesta }
        return MascotaParaTiPropuesta.guardada(dataVersion: sessionState.dataVersion)?.propuesta
    }

    var body: some View {
        Group {
            if conMascota {
                // Con su identidad: la Gota saluda al aparecer, y tiene que ser cuando se ve.
                conLaGota
                    .opacity(textoDefinitivo ? 1 : 0)
                    .allowsHitTesting(textoDefinitivo)
                    .accessibilityHidden(!textoDefinitivo)
                    .id(textoDefinitivo)
            } else {
                tarjeta
            }
        }
        .onAppear {
            #if DEBUG
            if PresupuestosIASiembra.escenarioActivo != nil {
                PresupuestosIASiembra.sembrarSiHaceFalta(context: modelContext)
                onSembrado()
            }
            #endif
        }
        .task(id: sessionState.dataVersion) { await buscarPropuesta() }
    }

    /// Pieza 4 de la revisión de la mascota (opción 7A, card YAL-623): Yala IA de 56 pt lo dice en su globo, «Presupuestos
    /// para ti» en negrita y la propuesta debajo, con el enlace que abre el asistente. El enlace lleva el id de la entrada
    /// de antes; el texto, el suyo.
    private var conLaGota: some View {
        GotaQueHabla(sitio: .presupuestosHitos, dice: GotaDice(
            id: "presupuestos-para-ti",
            estado: .propone,
            partes: [.destacado(PresupuestosIAAvisosText.ParaTi.titulo), .texto("\n" + subtitulo)],
            acciones: [.init(id: "abrir",
                             texto: vigente == nil ? MascotaBandejaText.Pestanas.verSugerencias
                                                     : MascotaBandejaText.Pestanas.verPropuesta,
                             identificador: "presupuestosIA_paraTi_entrada", hacer: onTap)],
            identificador: "presupuestosIA_paraTi_entrada_texto")) {
            // Aparta el texto de la ×, que va encima en la esquina con su zona de 44 pt.
            if vigente != nil { Color.clear.frame(width: DS.Spacing.lg, height: 1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) {
            if let vigente { botonDescartar(vigente) }
        }
    }

    /// La × de la esquina (Jürgen, build 7): solo con una propuesta a la vista. Hace lo mismo que «Ahora no» del detalle.
    private func botonDescartar(_ c: CandidataPresupuesto) -> some View {
        Button {
            DS.Haptic.selection()
            MascotaParaTiPropuesta.descartar(c)
            Task { await buscarPropuesta() }
        } label: {
            Image(systemName: "xmark")
                .font(DS.Typography.caption.weight(.semibold))
                .foregroundStyle(.thSecondaryText)
                // La × no crece más que su zona de toque: el texto ya le deja el sitio justo.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(PresupuestosIAAvisosText.ParaTi.descartar)
        .accessibilityIdentifier("presupuestosIA_paraTi_descartar")
    }

    /// Sin la mascota, la entrada de siempre con la chispa.
    private var tarjeta: some View {
        Button(action: onTap) {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "sparkles")
                    .font(DS.Typography.body)
                    .foregroundStyle(.thAccentText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(PresupuestosIAAvisosText.ParaTi.titulo)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.primary)
                    Text(subtitulo)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("presupuestosIA_paraTi_entrada_texto")
                }
                Spacer(minLength: DS.Spacing.sm)
                Image(systemName: "chevron.right")
                    .font(DS.Typography.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(DS.Spacing.lg)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .solidCard(radius: DS.Card.radius)
        .padding(.horizontal, DS.Spacing.lg)
        .accessibilityIdentifier("presupuestosIA_paraTi_entrada")
    }

    /// La primera propuesta local, solo con Pro y la mascota encendida (sin Pro el asistente pide Pro: no se le promete
    /// lo que no abre). Un cuadro después de pintar, por tramos y guardada por `dataVersion`: lee meses de movimientos,
    /// los mismos que la predicción de las filas (`MovimientosDePresupuestos`).
    private func buscarPropuesta() async {
        guard conMascota, FeatureGateService.shared.canAccess(.budgetSuggestionsAI) else {
            decidir(nil)
            return
        }
        let version = sessionState.dataVersion
        if let guardada = MascotaParaTiPropuesta.guardada(dataVersion: version) {
            decidir(guardada.propuesta)
            return
        }
        var atado = BoundStoreContext()
        atado.bind(modelContext)
        do {
            try await Task.sleep(for: RefrescoTrasPintar.espera)
            guard let context = atado.liveContext else { return }
            let cesion = CesionDelHilo { [atado] in !atado.isDetached && SessionState.shared.dataVersion == version }
            guard let lectura = try await PresupuestosIADatos.leerPorTramos(
                context: context, dataVersion: version, cesion: cesion) else {
                decidir(nil)
                return
            }
            let r = try await PresupuestosIADatos.paraTiPorTramos(
                lectura, moneda: appPreferences.defaultCurrencyCode.rawValue, enLaNube: false,
                incluirGrupos: appPreferences.includeGroupTransactionsInStats, cesion: cesion)
            let primera = MascotaParaTiPropuesta.primera(r.lista)
            MascotaParaTiPropuesta.guardar(primera, dataVersion: version)
            decidir(primera)
        } catch is CancellationError {
            // Cambiaron los datos o la página se fue: el `.task(id:)` vuelve a buscar con la versión nueva.
        } catch {
            #if DEBUG
            print("PresupuestosParaTiEntrada: Error: \(error)")
            #endif
            decidir(nil)
        }
    }

    private func decidir(_ nueva: CandidataPresupuesto?) {
        propuesta = nueva
        decidida = true
    }
}

/// La frase de la propuesta del banner y su memoria por versión de datos (punto 11).
enum MascotaParaTiPropuesta {
    struct Guardada { var dataVersion: Int; var propuesta: CandidataPresupuesto? }
    @MainActor private static var memoria: Guardada?

    /// La primera candidata: un presupuesto nuevo antes que un ajuste (la maqueta propone uno nuevo).
    static func primera(_ lista: Result<[CandidataPresupuesto], PresupuestosParaTiVacio>) -> CandidataPresupuesto? {
        guard case .success(let candidatas) = lista else { return nil }
        return candidatas.first { $0.clase == .nuevo } ?? candidatas.first
    }

    /// «Te propongo S/ 900.00 al mes para Comidas.»; con «Ocultar montos», «Tengo una propuesta para Comidas.».
    static func frase(_ c: CandidataPresupuesto, montosOcultos: Bool) -> String {
        montosOcultos
            ? MascotaPresupuestosText.ParaTi.propuestaSinMonto(nombre: c.nombre)
            : MascotaPresupuestosText.ParaTi.propuesta(monto: PresupuestosIAAvisosText.monto(c.monto, c.currencyCode),
                                                       nombre: c.nombre)
    }

    /// `nil` también si lo guardado se pospuso después (la × de la tarjeta o «Ahora no» del detalle): ninguna de las dos
    /// sube `dataVersion`, y la tarjeta seguiría proponiéndolo.
    @MainActor static func guardada(dataVersion: Int, pospuestas pospuestasPedidas: SugerenciasPospuestas? = nil,
                                    now: Date = .now) -> Guardada? {
        let pospuestas = pospuestasPedidas ?? SugerenciasPospuestas()
        guard let memoria, memoria.dataVersion == dataVersion else { return nil }
        if let id = memoria.propuesta?.id, pospuestas.estaPospuesta(id, now: now) { return nil }
        return memoria
    }

    /// La × de la tarjeta: no se vuelve a proponer hasta el mes siguiente, como «Ahora no».
    @MainActor static func descartar(_ c: CandidataPresupuesto,
                                     pospuestas pospuestasPedidas: SugerenciasPospuestas? = nil,
                                     now: Date = .now, calendar: Calendar? = nil) {
        let pospuestas = pospuestasPedidas ?? SugerenciasPospuestas()
        pospuestas.posponer(c.id, now: now, calendar: calendar)
    }

    @MainActor static func guardar(_ c: CandidataPresupuesto?, dataVersion: Int) {
        memoria = Guardada(dataVersion: dataVersion, propuesta: c)
    }
}

/// La hoja, colgada de la lista con su propio modificador (`swiftui-ds.md`: pocos modificadores por cadena).
struct PresupuestosParaTiPresentacion: ViewModifier {
    @Binding var isPresented: Bool
    let onCambio: () -> Void

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: onCambio) {
            PresupuestosParaTiView()
        }
    }
}

struct PresupuestosParaTiView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences

    @State private var servicio = PresupuestosIAServicio()
    @State private var mesesCompletos = 0
    @State private var lista: Result<[CandidataPresupuesto], PresupuestosParaTiVacio>?
    @State private var marcadas: Set<String> = []
    @State private var listo = false
    @State private var showUpgrade = false

    private var esPro: Bool { FeatureGateService.shared.canAccess(.budgetSuggestionsAI) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    contenido
                }
                .padding(DS.Spacing.lg)
                .frame(maxWidth: DS.Adaptive.readableWidth)
                .frame(maxWidth: .infinity)
            }
            .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) { barraAplicar }
            .navigationTitle(PresupuestosIAAvisosText.ParaTi.titulo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: PresupuestosIAAvisosText.ParaTi.cerrar) { dismiss() }
                        .accessibilityIdentifier("presupuestosIA_paraTi_cerrar")
                }
            }
            .yalaScreenBackground(.subtle)
        }
        .task { await cargar() }
        .sheet(isPresented: $showUpgrade) {
            UpgradePromptSheet(feature: .budgetSuggestionsAI, context: .proFeature)
        }
        .accessibilityIdentifier("presupuestosIA_paraTi")
    }

    // MARK: - Contenido

    @ViewBuilder
    private var contenido: some View {
        if listo {
            aviso(PresupuestosIAAvisosText.ParaTi.listo, cuerpo: nil, icono: "checkmark.circle.fill",
                  id: "presupuestosIA_paraTi_listo")
        } else {
            switch lista {
            case nil:
                ProgressView().frame(maxWidth: .infinity)
            case .failure(.pocaHistoria):
                aviso(PresupuestosIAAvisosText.ParaTi.pocaHistoriaTitulo,
                      cuerpo: PresupuestosIAAvisosText.ParaTi.pocaHistoriaCuerpo(mes: PresupuestosIAAvisosText.mesSiguiente()),
                      icono: "calendar", id: "presupuestosIA_paraTi_vacio")
            case .failure(.nadaQueProponer):
                aviso(PresupuestosIAAvisosText.ParaTi.nadaTitulo, cuerpo: PresupuestosIAAvisosText.ParaTi.nadaCuerpo,
                      icono: "checkmark.seal", id: "presupuestosIA_paraTi_nada")
            case .success:
                if esPro { listaIA } else { lineaPro }
            }
        }
    }

    @ViewBuilder
    private var listaIA: some View {
        switch servicio.estado {
        case .listo(let sugerencias, let consejo):
            if mesesCompletos == 1 {
                Text(PresupuestosIAAvisosText.ParaTi.unMes)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("presupuestosIA_paraTi_unMes")
            }
            if let consejo {
                Text(consejo).font(DS.Typography.subheadline).foregroundStyle(.secondary)
            }
            if sugerencias.isEmpty {
                aviso(PresupuestosIAAvisosText.ParaTi.nadaTitulo, cuerpo: PresupuestosIAAvisosText.ParaTi.nadaCuerpo,
                      icono: "checkmark.seal", id: "presupuestosIA_paraTi_nada")
            }
            ForEach(sugerencias) { s in fila(s) }
        case .cargando:
            aviso(PresupuestosIAAvisosText.Tarjeta.cargando, cuerpo: nil, icono: "sparkles", id: "presupuestosIA_cargando")
        case .noDisponible:
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                aviso(PresupuestosIAAvisosText.Tarjeta.noDisponible, cuerpo: nil, icono: "sparkles",
                      id: "presupuestosIA_noDisponible")
                YalaSecondaryButton(PresupuestosIAAvisosText.Tarjeta.reintentar) { Task { await cargar() } }
                    .accessibilityIdentifier("presupuestosIA_reintentar")
            }
        case .sinPermiso:
            aviso(PresupuestosIAAvisosText.Tarjeta.sinPermiso, cuerpo: nil, icono: "lock", id: "presupuestosIA_sinPermiso")
        case .sinPro:
            lineaPro
        }
    }

    private func fila(_ s: SugerenciaIA) -> some View {
        let c = s.candidata
        let marcada = marcadas.contains(c.id)
        let etiqueta = c.clase == .ajuste
            ? PresupuestosIAAvisosText.ParaTi.ajuste(hoy: PresupuestosIAAvisosText.monto(c.limiteActual ?? 0, c.currencyCode))
            : PresupuestosIAAvisosText.ParaTi.nuevo
        return Button {
            if marcada { marcadas.remove(c.id) } else { marcadas.insert(c.id) }
            DS.Haptic.selection()
        } label: {
            HStack(alignment: .top, spacing: DS.Spacing.md) {
                Image(systemName: marcada ? "checkmark.circle.fill" : "circle")
                    .font(DS.Typography.title3)
                    .foregroundStyle(marcada ? AnyShapeStyle(.thAccent) : AnyShapeStyle(.tertiary))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    AdaptiveRowStack {
                        Text(c.nombre).font(DS.Typography.subheadlineEmphasized).foregroundStyle(.primary)
                    } trailing: {
                        Text(PresupuestosIAAvisosText.monto(c.monto, c.currencyCode))
                            .font(DS.Typography.subheadlineEmphasized)
                            .foregroundStyle(.primary)
                    }
                    Text(etiqueta).font(DS.Typography.caption).foregroundStyle(.secondary)
                    Text(s.porque).font(DS.Typography.caption).foregroundStyle(.secondary)
                }
            }
            .padding(DS.Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .solidCard()
        .accessibilityAddTraits(marcada ? [.isSelected] : [])
        .accessibilityIdentifier("presupuestosIA_paraTi_fila_\(c.clase.rawValue)")
    }

    private var lineaPro: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Label(PresupuestosIAAvisosText.Tarjeta.proLinea, systemImage: "sparkles")
                .font(DS.Typography.subheadline)
                .foregroundStyle(.primary)
            YalaSecondaryButton(PresupuestosIAAvisosText.Tarjeta.proBoton) { showUpgrade = true }
                .accessibilityIdentifier("presupuestosIA_pro")
        }
        .padding(DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .solidCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("presupuestosIA_paraTi_pro")
    }

    private func aviso(_ titulo: String, cuerpo: String?, icono: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Label(titulo, systemImage: icono)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.primary)
            if let cuerpo {
                Text(cuerpo).font(DS.Typography.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .solidCard()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    // MARK: - Aplicar

    private var sugeridas: [SugerenciaIA] {
        if case .listo(let s, _) = servicio.estado { return s }
        return []
    }

    @ViewBuilder
    private var barraAplicar: some View {
        if esPro, !listo, !sugeridas.isEmpty {
            let elegidas = sugeridas.map(\.candidata).filter { marcadas.contains($0.id) }
            let cuenta = PresupuestosIACandidatas.cuenta(elegidas)
            YalaPrimaryButton(PresupuestosIAAvisosText.ParaTi.boton(crear: cuenta.crear, ajustar: cuenta.ajustar),
                              isDisabled: elegidas.isEmpty, keepsDisabledToneInBar: true) {
                aplicar(elegidas)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .accessibilityIdentifier("presupuestosIA_paraTi_aplicar")
        }
    }

    private func aplicar(_ elegidas: [CandidataPresupuesto]) {
        let r = AplicarSugerencia.aplicar(elegidas, context: modelContext)
        guard r.creados + r.ajustados > 0 else { return }
        DS.Haptic.success()
        listo = true
    }

    // MARK: - Carga

    private func cargar() async {
        #if DEBUG
        PresupuestosIASiembra.sembrarSiHaceFalta(context: modelContext)
        #endif
        guard let lectura = PresupuestosIADatos.leer(context: modelContext) else {
            lista = .failure(.nadaQueProponer)
            return
        }
        let enLaNube = CloudSyncFlags.storageMode == .cloud && appPreferences.hasCurrentAIInsightsConsent
        let r = PresupuestosIADatos.paraTi(lectura, moneda: appPreferences.defaultCurrencyCode.rawValue, enLaNube: enLaNube,
                                          incluirGrupos: appPreferences.includeGroupTransactionsInStats)
        mesesCompletos = r.mesesCompletos
        lista = r.lista
        guard case .success(let candidatas) = r.lista, esPro else { return }
        await servicio.cargar(candidatas: candidatas, esPro: true,
                              conPermiso: appPreferences.aiInsightsConsentAccepted, enLaNube: enLaNube)
        if case .listo(let s, _) = servicio.estado { marcadas = Set(s.map(\.id)) }
    }
}
