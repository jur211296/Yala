//
//  IntegracionGuiaView.swift
//  Yala
//
//  Integraciones 2.4, parte 2: el único componente de las siete guías. Un paso por pantalla, como en la ronda 2 elegida
//  por Jürgen (8-dic, t2318u): arriba «Salir» (guarda el avance), el nombre de la guía, «x de n» y unas rayitas que llevan
//  a un paso ya visto; en medio, en qué app se hace, un dibujo sin texto, el nombre exacto de lo que se toca y lo que
//  Yala deja listo; abajo, siempre, «‹ Atrás» y «Siguiente ›». El último paso espera el primer gasto y lo celebra.
//
//  Se monta sobre lo de `YalaStepGuide` sin tocar `DesignSystem/StepGuide.swift`: el avance se guarda con el mismo
//  `StepGuideProgressStore` (`IntegracionGuiaProgresoStore`), con la misma regla de «terminar la deja para repasarla desde
//  el principio». La lista con hilo de `YalaStepGuide` no se usa: aquí va un paso por pantalla.
//

import SwiftUI
import UserNotifications

struct IntegracionGuiaView: View {
    let guia: IntegracionGuiaID
    /// Quién cierra la guía. `nil`: `dismiss()` (empujada en Ajustes). En la hoja de la Bandeja, la hoja.
    var alCerrar: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.yalaTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var rayitaAlto: CGFloat = 6 // A11Y-DT: @ScaledMetric

    @State private var eleccion: IntegracionGuiaEleccionHecha
    @State private var progreso: IntegracionGuiaProgreso
    @State private var muestraProblemas = false
    @State private var correo = BankEmailModel()
    /// El aviso propio antes del permiso de notificaciones, al terminar los pasos de Correos (como la guía de 2.3).
    @State private var muestraPermiso = false
    private let sistema = BankNoticeGuideVersion.forSystem()

    /// - Parameters:
    ///   - paso: abrir en este paso (el enlace del QR de la web). Cuenta como visto.
    ///   - eleccion: lo que ya se sabe al abrir (la app de «Cuenta para Yape»). Gana a lo guardado.
    init(
        _ guia: IntegracionGuiaID,
        paso: Int? = nil,
        alCerrar: (() -> Void)? = nil,
        eleccion: ((inout IntegracionGuiaEleccionHecha) -> Void)? = nil
    ) {
        self.guia = guia
        self.alCerrar = alCerrar
        var elegida = IntegracionGuiaEleccionHecha(codificada: IntegracionGuiaProgresoStore.eleccion(guia.progresoID))
        eleccion?(&elegida)
        let total = IntegracionGuiaCatalogo.pasos(guia, eleccion: elegida).count
        var cargado = IntegracionGuiaProgresoStore.cargar(guia.progresoID, total: total)
        if let paso {
            cargado = IntegracionGuiaProgreso(total: total, actual: paso, maxVisto: max(paso, cargado.maxVisto))
        }
        _eleccion = State(initialValue: elegida)
        _progreso = State(initialValue: cargado)
    }

    private var pasos: [IntegracionGuiaPaso] { IntegracionGuiaCatalogo.pasos(guia, eleccion: eleccion, sistema: sistema) }

    private var paso: IntegracionGuiaPaso { pasos[min(progreso.actual, pasos.count - 1)] }

    var body: some View {
        contenido
            .safeAreaBar(edge: .top) { rayitas }
            .yalaScreenBackground(.subtle)
            .navigationTitle(L10n.IntegracionesGuias24.guideTitle(guia))
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar { barra }
            .sheet(isPresented: $muestraProblemas) {
                IntegracionProblemasSheet(kind: guia.kind(ia: eleccion.ia))
            }
            .alert(L10n.AvisoBanco.Permiso.titulo, isPresented: $muestraPermiso) {
                Button(L10n.AvisoBanco.Permiso.ahoraNo, role: .cancel) {}
                Button(L10n.AvisoBanco.Permiso.permitir) { Task { await pedirPermiso() } }
            } message: {
                Text(L10n.AvisoBanco.Permiso.mensaje)
            }
            .onChange(of: eleccion) { _, nueva in elegido(nueva) }
            .onChange(of: progreso) { _, nuevo in guardar(nuevo) }
    }

    @ViewBuilder
    private var contenido: some View {
        if paso.esEscucha {
            IntegracionGuiaEscuchaView(
                guia: guia, eleccion: eleccion,
                alVolver: { mover { $0.atras() } },
                alDejarParaDespues: salir,
                alTerminar: terminar,
                alTenerProblemas: { muestraProblemas = true })
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    // La cabecera de Yala IA (pieza 4 de la mascota): una vez, arriba del primer paso.
                    if progreso.esPrimero {
                        MascotaCabeceraTutorial(tema: MascotaCabeceraTema.de(guia: guia))
                    }
                    IntegracionGuiaPasoView(
                        guia: guia, paso: paso, eleccion: $eleccion, sistema: sistema, correo: correo,
                        alTenerProblemas: { muestraProblemas = true })
                        .id(paso.id)
                }
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.lg)
                    .frame(maxWidth: DS.Adaptive.readableWidth)
                    .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaBar(edge: .bottom) { botonesDeAbajo }
            .scrollEdgeEffectStyle(.hard, for: .bottom)
        }
    }

    @ToolbarContentBuilder
    private var barra: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            YalaToolbarTextButton(L10n.IntegracionesGuias24.exit, action: salir)
                .accessibilityHint(L10n.IntegracionesGuias24.exitHint)
                .accessibilityIdentifier("integracion_guia_exit")
        }
        ToolbarItem(placement: .principal) {
            VStack(spacing: 0) {
                Text(L10n.IntegracionesGuias24.guideTitle(guia))
                    .font(DS.Typography.bodyBold)
                    .foregroundStyle(.thPrimaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier(guia.rootID)
                Text(L10n.IntegracionesGuias24.stepOf(progreso.numero, pasos.count))
                    .font(DS.Typography.labelSmall)
                    .foregroundStyle(.thSecondaryText)
                    .monospacedDigit()
                    .accessibilityIdentifier("integracion_guia_step_of")
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }
    }

    // MARK: - Arriba

    /// Las rayitas: una por paso. La de ahora, en el acento; las vistas, más suaves y se tocan; las que faltan, grises.
    private var rayitas: some View {
        HStack(spacing: DS.Spacing.xs) {
            ForEach(Array(pasos.indices), id: \.self) { indice in
                Button {
                    mover { $0.saltar(a: indice) }
                } label: {
                    Capsule()
                        .fill(colorRayita(indice))
                        .frame(height: rayitaAlto)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!progreso.puedeSaltar(a: indice))
                .accessibilityLabel(progreso.puedeSaltar(a: indice)
                                    ? L10n.IntegracionesGuias24.dotSeen(indice + 1)
                                    : L10n.IntegracionesGuias24.dotNotYet(indice + 1))
                .accessibilityAddTraits(indice == progreso.actual ? .isSelected : [])
                .accessibilityIdentifier("integracion_guia_dot_\(indice)")
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .frame(maxWidth: DS.Adaptive.readableWidth)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.IntegracionesGuias24.dots)
    }

    private func colorRayita(_ indice: Int) -> AnyShapeStyle {
        if indice == progreso.actual { return AnyShapeStyle(theme.accent) }
        if indice <= progreso.maxVisto { return AnyShapeStyle(theme.accent.opacity(0.4)) }
        return AnyShapeStyle(.quaternary)
    }

    // MARK: - Abajo

    private var botonesDeAbajo: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DS.Spacing.md) { atras; siguiente }
            VStack(spacing: DS.Spacing.sm) { siguiente; atras }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
        .frame(maxWidth: DS.Adaptive.readableWidth)
        .frame(maxWidth: .infinity)
    }

    private var atras: some View {
        YalaSecondaryButton(L10n.IntegracionesGuias24.back, icon: "chevron.left", isDisabled: progreso.esPrimero) {
            mover { $0.atras() }
        }
        .accessibilityIdentifier("integracion_guia_back")
    }

    private var siguiente: some View {
        YalaPrimaryButton(progreso.esPenultimo ? L10n.IntegracionesGuias24.readyToTest : L10n.IntegracionesGuias24.next,
                          icon: progreso.esPenultimo ? "checkmark" : nil) {
            let aProbar = progreso.esPenultimo
            mover { $0.siguiente() }
            if aProbar { alTerminarLosPasos() }
        }
        .accessibilityIdentifier("integracion_guia_next")
    }

    // MARK: - Avance

    private func mover(_ cambio: (inout IntegracionGuiaProgreso) -> Void) {
        var nuevo = progreso
        cambio(&nuevo)
        guard nuevo != progreso else { return }
        DS.Haptic.selection()
        dsWithAnimation(reduceMotion, .easeOut(duration: DS.Animation.normal)) {
            progreso = nuevo
        }
    }

    /// Lo elegido cambia los pasos que siguen (Gmail tiene más que Outlook): el avance se ajusta y lo elegido se guarda.
    private func elegido(_ nueva: IntegracionGuiaEleccionHecha) {
        IntegracionGuiaProgresoStore.guardarEleccion(nueva.codificada, progresoID: guia.progresoID)
        let total = IntegracionGuiaCatalogo.pasos(guia, eleccion: nueva, sistema: sistema).count
        if total != progreso.total { progreso = progreso.conTotal(total) }
    }

    private func guardar(_ nuevo: IntegracionGuiaProgreso) {
        IntegracionGuiaProgresoStore.guardar(nuevo, progresoID: guia.progresoID)
    }

    // MARK: - «Listo, a probar»

    /// Lo que la guía de antes hacía al terminar: en Avisos, la app elegida queda configurada («Ya lo configuré»: el
    /// detalle la enseña esperando el primer aviso); en Correos, se explica y se pide el permiso de notificaciones.
    private func alTerminarLosPasos() {
        switch guia {
        case .avisos:
            let almacen = IntegracionesSemillaUITest.appGroup ?? BankNoticeActivityStore.appGroupDefaults
            let ajustes = BankNoticeActivityStore.settings(for: eleccion.app, defaults: almacen)
            BankNoticeActivityStore.save(BankNoticeChoiceLogic.confirmingSetup(ajustes), for: eleccion.app, defaults: almacen)
        case .correos:
            Task { @MainActor in
                if AvisoBancoPush.pidePermiso(estado: await estadoDelPermiso()) { muestraPermiso = true }
            }
        case .applePay, .ia, .siri:
            break
        }
    }

    private func estadoDelPermiso() async -> AvisoBancoPush.EstadoPermiso {
        #if DEBUG
        if let fake = UITestHooks.bankEmailNotifyPermission { return fake }
        #endif
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .notDetermined: return .sinPreguntar
        case .denied: return .denegado
        default: return .concedido
        }
    }

    /// El aviso del sistema y, si dice que sí, el token para que el servidor pueda avisar cuando llega un correo.
    private func pedirPermiso() async {
        #if DEBUG
        if UITestHooks.bankEmailNotifyPermission != nil { return }
        #endif
        guard await NotificationService.shared.requestPermission() else { return }
        UIApplication.shared.registerForRemoteNotifications()
        PushTokenRegistrar.shared.attemptUpload()
    }

    private func cerrar() {
        if let alCerrar { alCerrar() } else { dismiss() }
    }

    /// «Salir» y «Lo pruebo después»: el avance queda guardado; se vuelve a donde se abrió la guía.
    private func salir() {
        guardar(progreso)
        cerrar()
    }

    /// El primer gasto llegó: la guía queda para repasarla desde el principio.
    private func terminar() {
        IntegracionGuiaProgresoStore.borrar(guia.progresoID)
        if guia == .applePay { UserDefaults.standard.set(true, forKey: Tutorial.applePay.completionKey) }
        cerrar()
    }
}
