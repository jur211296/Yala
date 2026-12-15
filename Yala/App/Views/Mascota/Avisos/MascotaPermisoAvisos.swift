//
//  MascotaPermisoAvisos.swift
//  Yala
//
//  Punto 3 de las maquetas de la mascota (pieza 4, card YAL-450): antes del diálogo de iOS, una hoja de Yala IA explica
//  para qué son los avisos. «¿Te aviso cuando importe?», dos botones uno al lado del otro y a todo el ancho («Ahora no» /
//  «Activar avisos», como «Registrar otro / Aceptar» tras guardar un gasto), y solo «Activar avisos» saca el diálogo de
//  iOS. Si dice «Ahora no», no insiste en lo que queda de sesión.
//
//  Dónde sale: en todo «Sí, recuérdame» con iOS sin preguntar (`TutorialPermissionMoments.remindMeChosen`: pasos 1 y 3
//  de Primeros pasos, los asistentes de cuenta y de presupuesto y el chat guiado) y en el paso 4 de Primeros pasos, al
//  elegir el aviso de un pago (`tutorialNotificationRetry`). Nunca antes de que haya un motivo: siempre lo pide una
//  elección de la persona.
//
//  Cómo llega desde una función `async`: `MascotaPermisoAvisosPedido` guarda el pedido y lo presenta el ancla que cuelga
//  del modificador `tutorialRemindMeDeniedAlert`, que ya llevan los seis llamadores. Sin ancla, o si la hoja no llega a
//  montarse (otra presentación en el mismo sitio), se cae al diálogo de iOS de siempre: el pedido nunca se queda colgado.
//

import SwiftUI
import UserNotifications

// MARK: - La regla

/// Qué pasa cuando una función necesita los avisos, sin efectos.
nonisolated enum MascotaPermisoAvisosLogica {

    enum Salida: Equatable {
        /// Nada: dijo «Ahora no» en esta sesión. No insiste.
        case callar
        /// La hoja de Yala IA y, si toca «Activar avisos», el diálogo de iOS.
        case hoja
        /// El diálogo de iOS directo (no hay dónde presentar la hoja).
        case sistema
    }

    /// Con iOS sin preguntar todavía (el llamador ya lo comprobó).
    static func salida(dijoAhoraNo: Bool, hayAncla: Bool) -> Salida {
        if dijoAhoraNo { return .callar }
        return hayAncla ? .hoja : .sistema
    }

    /// El paso 4 de Primeros pasos: lo que pedía la hoja de la app, salvo que ya dijera «Ahora no» en la sesión.
    static func pasoDePagos(
        _ pedido: TutorialPermissionLogic.NotificationAsk,
        dijoAhoraNo: Bool
    ) -> TutorialPermissionLogic.NotificationAsk {
        guard pedido == .appSheetThenSystem, dijoAhoraNo else { return pedido }
        return .nothing
    }

    /// Cuánto se espera a que la hoja aparezca antes de darla por no montada y caer al diálogo de iOS.
    static let esperaDeMontaje: Duration = .milliseconds(1_500)
}

// MARK: - El pedido

/// El pedido en curso y quién puede presentarlo. Uno por proceso.
@MainActor
@Observable
final class MascotaPermisoAvisosPedido {
    static let shared = MascotaPermisoAvisosPedido()

    /// Las anclas montadas, en orden de aparición. Presenta la última.
    private(set) var anclas: [UUID] = []
    /// El pedido que espera respuesta, si hay uno.
    private(set) var pendiente: UUID?
    /// Si en esta sesión de la app dijo «Ahora no». No se guarda en disco: en otra sesión, ante otra elección, vuelve.
    private(set) var dijoAhoraNo = false

    /// Dónde se gasta el aviso único de las otras hojas previas. Las pruebas ponen uno aislado.
    @ObservationIgnored var almacen: UserDefaults = .standard
    @ObservationIgnored private var espera: CheckedContinuation<Bool, Never>?
    @ObservationIgnored private var montada = false

    /// El ancla que presenta ahora.
    var anclaActiva: UUID? { anclas.last }

    func registrar(_ ancla: UUID) {
        anclas.removeAll { $0 == ancla }
        anclas.append(ancla)
    }

    func soltar(_ ancla: UUID) {
        anclas.removeAll { $0 == ancla }
    }

    /// Pide los avisos con la hoja delante. Devuelve si quedaron permitidos. Se llama con iOS sin preguntar.
    func pedir() async -> Bool {
        switch MascotaPermisoAvisosLogica.salida(dijoAhoraNo: dijoAhoraNo, hayAncla: anclaActiva != nil) {
        case .callar:
            return false
        case .sistema:
            return await MascotaPermisoAvisosPedido.activarEnElSistema()
        case .hoja:
            break
        }
        // Un pedido nuevo cierra el anterior como «sin permiso», sin dejarlo colgado.
        terminar(false)
        let id = UUID()
        montada = false
        // La hoja de Yala gasta el aviso único de las otras hojas previas: si dice «Ahora no», ninguna vuelve a preguntar.
        almacen.set(true, forKey: NotificationPrimerMoments.seenKey)
        return await withCheckedContinuation { continuacion in
            espera = continuacion
            pendiente = id
            Task { @MainActor [weak self] in
                do {
                    try await Task.sleep(for: MascotaPermisoAvisosLogica.esperaDeMontaje)
                } catch {
                    #if DEBUG
                    print("MascotaPermisoAvisos: Error: \(error)")
                    #endif
                }
                guard let self, self.pendiente == id, !self.montada else { return }
                #if DEBUG
                print("MascotaPermisoAvisos: la hoja no se montó; se pide a iOS directo")
                #endif
                self.pendiente = nil
                let permitido = await MascotaPermisoAvisosPedido.activarEnElSistema()
                self.terminar(permitido)
            }
        }
    }

    /// La hoja apareció: ya no se cae al diálogo de iOS.
    func hojaMontada() { montada = true }

    /// «Ahora no» o la hoja cerrada sin elegir.
    func ahoraNo() {
        dijoAhoraNo = true
        pendiente = nil
        terminar(false)
    }

    /// «Activar avisos» ya respondido por iOS.
    func activado(_ permitido: Bool) {
        pendiente = nil
        terminar(permitido)
    }

    private func terminar(_ permitido: Bool) {
        guard let continuacion = espera else { return }
        espera = nil
        continuacion.resume(returning: permitido)
    }

    /// El diálogo de iOS. Bajo XCUITest con `-uitest-mascota-permiso` no se pregunta a iOS: se da por permitido.
    static func activarEnElSistema() async -> Bool {
        #if DEBUG
        if MascotaPermisoAvisosPedido.seamDePrueba { return true }
        #endif
        return await NotificationService.shared.requestPermission()
    }

    #if DEBUG
    /// `-uitest-mascota-permiso`: bajo XCUITest, «Sí, recuérdame» saca la hoja (en vez de dar el permiso por concedido
    /// sin preguntar) y «Activar avisos» no llama a iOS. Para la prueba de interfaz y las capturas.
    nonisolated static var seamDePrueba: Bool { ProcessInfo.processInfo.arguments.contains("-uitest-mascota-permiso") }

    /// Solo para pruebas: vuelve al estado de fábrica.
    func _reiniciarParaPruebas() {
        terminar(false)
        anclas = []
        pendiente = nil
        dijoAhoraNo = false
        montada = false
        almacen = .standard
    }
    #endif
}

// MARK: - El ancla

extension View {
    /// Presenta la hoja de Yala IA cuando hay un pedido y esta es el ancla activa. La cuelga `tutorialRemindMeDeniedAlert`.
    func mascotaPermisoAvisosAncla() -> some View {
        modifier(MascotaPermisoAvisosAnclaModifier())
    }
}

private struct MascotaPermisoAvisosAnclaModifier: ViewModifier {
    @State private var id = UUID()
    @State private var presentada = false
    private var pedido: MascotaPermisoAvisosPedido { .shared }

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $presentada, onDismiss: cerrada) {
                MascotaPermisoAvisosSheet(
                    alAparecer: { pedido.hojaMontada() },
                    activar: MascotaPermisoAvisosPedido.activarEnElSistema,
                    alTerminar: terminar)
            }
            .onAppear { pedido.registrar(id) }
            .onDisappear { pedido.soltar(id) }
            .onChange(of: pedido.pendiente) { _, nuevo in presentar(nuevo) }
    }

    private func presentar(_ nuevo: UUID?) {
        guard nuevo != nil, pedido.anclaActiva == id else { return }
        presentada = true
    }

    private func terminar(_ resultado: MascotaPermisoAvisosSheet.Resultado) {
        switch resultado {
        case .ahoraNo: pedido.ahoraNo()
        case .activado(let permitido): pedido.activado(permitido)
        }
        presentada = false
    }

    /// Cerrada deslizando: cuenta como «Ahora no». Si ya contestó, no hace nada.
    private func cerrada() {
        guard pedido.pendiente != nil else { return }
        pedido.ahoraNo()
    }
}

// MARK: - La hoja

struct MascotaPermisoAvisosSheet: View {
    enum Resultado: Equatable {
        case ahoraNo
        case activado(Bool)
    }

    var alAparecer: () -> Void = {}
    let activar: () async -> Bool
    let alTerminar: (Resultado) -> Void

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme
    @ScaledMetric(relativeTo: .largeTitle) private var campana: CGFloat = 44 // A11Y-DT: @ScaledMetric
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var pidiendo = false

    /// Con texto de accesibilidad la hoja abre grande y los botones se apilan: a media altura no cabían y se cortaban.
    private var textoGrande: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        VStack(spacing: DS.Spacing.lg) {
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: DS.Spacing.md) {
                        figura
                        Text(MascotaAvisosText.Permiso.titulo)
                            .font(DS.Typography.title2)
                            .foregroundStyle(.thPrimaryText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("mascota_permiso_titulo")
                        Text(MascotaAvisosText.Permiso.cuerpo)
                            .font(DS.Typography.body)
                            .foregroundStyle(.thSecondaryText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.top, DS.Spacing.xl)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            botones
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.bottom, DS.Spacing.lg)
        }
        .yalaScreenBackground(textoGrande ? .subtle : .partialSheet)
        .yalaSheetDetents(textoGrande ? [.large] : [.medium])
        .interactiveDismissDisabled(pidiendo)
        .onAppear(perform: alAparecer)
    }

    /// La Gota pidiendo permiso, o la campana si la mascota está apagada: la hoja sigue explicando el permiso igual.
    @ViewBuilder
    private var figura: some View {
        if appPreferences.muestraMascota(en: .avisosTutoriales) {
            MascotaGota(estado: .pidePermiso, lado: MascotaLado.mediano, paleta: MascotaPaleta(tema: theme), animada: true)
        } else {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: campana))
                .foregroundStyle(.thAccentText)
                .accessibilityHidden(true)
        }
    }

    /// Uno al lado del otro y a todo el ancho, como «Registrar otro / Aceptar» de la pantalla de éxito. Con texto de
    /// accesibilidad, uno debajo del otro (los mismos hijos: `AnyLayout`).
    private var botones: some View {
        let disposicion = textoGrande
            ? AnyLayout(VStackLayout(spacing: DS.Spacing.sm))
            : AnyLayout(HStackLayout(spacing: DS.Spacing.sm))
        return disposicion {
            Button {
                alTerminar(.ahoraNo)
            } label: {
                Text(MascotaAvisosText.Permiso.ahoraNo)
                    .lineLimit(textoGrande ? nil : 1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(pidiendo)
            .accessibilityIdentifier("mascota_permiso_ahora_no")

            YalaPrimaryButton(MascotaAvisosText.Permiso.activar, isLoading: pidiendo) {
                Task { await activarAvisos() }
            }
            .accessibilityIdentifier("mascota_permiso_activar")
        }
    }

    private func activarAvisos() async {
        guard !pidiendo else { return }
        pidiendo = true
        let permitido = await activar()
        pidiendo = false
        if permitido { DS.Haptic.success() }
        alTerminar(.activado(permitido))
    }
}
