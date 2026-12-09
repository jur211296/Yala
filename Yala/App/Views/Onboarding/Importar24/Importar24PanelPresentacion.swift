//
//  Importar24PanelPresentacion.swift
//  Yala
//
//  Cómo llega «Empieza con tu último mes» (Tutoriales y guías 2.4, parte 2). La bienvenida de una persona nueva termina en
//  la conversación de alta, que presenta `ContentView` (fuera de este encargo), y lo primero que se ve después es el
//  Panel con Primeros pasos. Por eso el paso lo abre el Panel, a pantalla completa, una sola vez: con el mazo en el
//  paso 1, sin cuentas ni registros, con la bienvenida ya cerrada y nada más presentado. Después lo abre el aviso del
//  Panel vacío (I3).
//
//  La presentación espera a que la ventana esté libre (`ModalPresentationProbe`: la hoja de la bienvenida tarda en
//  bajar) y comprueba que llegó: si UIKit no la monta, baja la marca y lo intenta otra vez (`swiftui-ds.md`,
//  presentaciones).
//

import SwiftUI

@MainActor
@Observable
final class Importar24Apertura {
    static let shared = Importar24Apertura()

    var abierta = false
    /// «Recuérdamelo mañana»: desde cuándo sale el aviso del Panel vacío. Vive aquí (y en disco) para que el Panel lo
    /// observe: leído de `UserDefaults` en su `body`, el aviso no salía al volver del paso.
    private(set) var recordatorioDesde: Date?

    init() {
        Importar24SemillaUITest.rebobinarMarcasSiHaceFalta()
        recordatorioDesde = UserDefaults.standard.object(forKey: Importar24Logica.Clave.recordatorio) as? Date
    }

    func recordar(now: Date = .now) {
        recordatorioDesde = now
        UserDefaults.standard.set(now, forKey: Importar24Logica.Clave.recordatorio)
    }

    /// El contenido apareció: UIKit sí presentó.
    @ObservationIgnored private var aparecio = false

    /// El aviso del Panel vacío: «Subir estado de cuenta».
    func pedir() {
        guard !abierta else { return }
        aparecio = false
        abierta = true
    }

    func contenidoAparecio() {
        aparecio = true
    }

    /// Al llegar de la bienvenida. Mira en tramos cortos hasta que la bienvenida se haya cerrado y no haya nada encima
    /// (como mucho un par de minutos: el Panel puede montarse debajo de la bienvenida antes de que termine).
    func ofrecerAlLlegar(_ llegada: () -> Importar24Logica.Llegada) async {
        for _ in 0..<240 {
            guard Importar24Logica.ofreceAlLlegar(llegada()) else { return }
            if UserDefaults.standard.bool(forKey: AppPreferences.Keys.hasCompletedOnboarding),
               !ModalPresentationProbe.isAnythingPresented, !abierta {
                // Media vuelta más, por si la bienvenida acaba de soltar la ventana.
                do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
                guard Importar24Logica.ofreceAlLlegar(llegada()), !ModalPresentationProbe.isAnythingPresented else {
                    continue
                }
                UserDefaults.standard.set(true, forKey: Importar24Logica.Clave.ofrecido)
                await presentarConComprobacion()
                return
            }
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
        }
    }

    /// Enciende la presentación y comprueba que llegó; si no, lo reintenta dos veces más.
    private func presentarConComprobacion() async {
        for _ in 0..<3 {
            aparecio = false
            abierta = true
            do { try await Task.sleep(for: .milliseconds(1_500)) } catch { return }
            if aparecio { return }
            abierta = false
            do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
        }
    }

    func cerrar(_ salida: ImportarUltimoMesView.Salida) {
        // Con algo guardado, el aviso del Panel vacío ya no hace falta.
        if salida == .listo {
            recordatorioDesde = nil
            UserDefaults.standard.removeObject(forKey: Importar24Logica.Clave.recordatorio)
        }
        abierta = false
    }
}

struct Importar24PanelPresentacion: ViewModifier {
    /// Lo que el Panel sabe ahora (se vuelve a leer en cada vuelta de la espera).
    let llegada: () -> Importar24Logica.Llegada
    /// La clave que relanza la espera cuando cambia (mazo, cuentas, registros, carga).
    let clave: Importar24Logica.Llegada
    let alCerrar: () -> Void

    @State private var apertura = Importar24Apertura.shared

    func body(content: Content) -> some View {
        content
            .fullScreenCover(isPresented: $apertura.abierta, onDismiss: alCerrar) {
                ImportarUltimoMesView { salida in apertura.cerrar(salida) }
                    .onAppear { apertura.contenidoAparecio() }
            }
            .task(id: clave) { await apertura.ofrecerAlLlegar(llegada) }
    }
}

// MARK: - El aviso del Panel vacío (I3)

/// «¿Traes tu último estado de cuenta?», arriba del Panel mientras no haya registros. Sale tras «Recuérdamelo mañana» y
/// se va con el primer registro.
struct Importar24AvisoPanel: View {
    let desde: Date

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(alignment: .top, spacing: DS.Spacing.md) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(theme.onAccent)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(theme.accent))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(Importar24Logica.avisoEsRecordatorio(desde: desde, now: .now)
                         ? L10n.Importar24.noticeTitleReminder : L10n.Importar24.noticeTitleToday)
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(.thPrimaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(L10n.Importar24.noticeBody)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            YalaSecondaryButton(L10n.Importar24.noticeAction, icon: "doc.badge.plus") {
                Importar24Apertura.shared.pedir()
            }
            .accessibilityIdentifier("importar24_notice_action")
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("importar24_notice")
    }
}
