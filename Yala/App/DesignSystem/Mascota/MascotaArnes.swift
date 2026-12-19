//
//  MascotaArnes.swift
//  Yala
//
//  Arnés de depuración de la mascota: SOLO en Debug (todo el fichero va dentro de `#if DEBUG`, así que no llega a
//  Release). Sirve para medir el prototipo en el iPhone 14 y para sacar las capturas del artifact de la pieza 1.
//
//  Se abre lanzando Yala Dev con `-mascota-arnes`, y el modo con `-mascota-arnes-modo <una|lista|lista-quieta|
//  estados|info|habla>`. Con `-mascota-60fps` las animadas repintan a 60 en vez de 30. Cada segundo escribe en la consola una
//  línea `MASCOTA-MEDIDA` con los cuadros por segundo, el peor cuadro y la CPU del proceso.
//

#if DEBUG
import SwiftUI
import QuartzCore

extension View {
    /// Con `-mascota-arnes`, el arnés SUSTITUYE a la pantalla raíz (no se presenta encima: la bienvenida o una hoja del
    /// arranque lo taparían, medido en el iPhone 14 con Yala Dev sin sesión). La app no se monta, así que el arnés no
    /// depende de su estado ni toca sus datos. Lo cuelga `YalaApp`.
    func mascotaArnesSiSePide() -> some View {
        modifier(MascotaArnesSustituto())
    }
}

private struct MascotaArnesSustituto: ViewModifier {
    private let activo = ProcessInfo.processInfo.arguments.contains("-mascota-arnes")

    func body(content: Content) -> some View {
        if activo {
            MascotaArnes()
        } else {
            content
        }
    }
}

enum MascotaArnesModo: String, CaseIterable, Identifiable {
    case una, lista, listaQuieta = "lista-quieta", estados, info, habla
    var id: String { rawValue }
    var titulo: String {
        switch self {
        case .una: return "1 animada"
        case .lista: return "10 animadas"
        case .listaQuieta: return "10, 1 animada"
        case .estados: return "Estados"
        case .info: return "(i)"
        case .habla: return "Habla"
        }
    }
}

struct MascotaArnes: View {
    @State private var modo: MascotaArnesModo = {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-mascota-arnes-modo"), i + 1 < args.count, let m = MascotaArnesModo(rawValue: args[i + 1]) {
            return m
        }
        return .una
    }()
    @State private var medidor = MascotaMedidor()
    @State private var estadosAnimados = false
    @Environment(\.yalaTheme) private var theme

    var body: some View {
        NavigationStack {
            VStack(spacing: DS.Spacing.sm) {
                Picker("Modo", selection: $modo) {
                    ForEach(MascotaArnesModo.allCases) { Text($0.titulo).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Modo")
                .padding(.horizontal)
                Text(medidor.resumen)
                    .font(.caption.monospacedDigit())
                    .accessibilityIdentifier("mascota_arnes_medida")
                contenido
            }
            .navigationTitle("Mascota · arnés")
            .navigationBarTitleDisplayMode(.inline)
            .yalaScreenBackground(.subtle)
        }
        .onAppear { medidor.empezar(modo: modo.rawValue) }
        .onChange(of: modo) { _, nuevo in medidor.empezar(modo: nuevo.rawValue) }
        .onDisappear { medidor.parar() }
    }

    private var paleta: MascotaPaleta { MascotaPaleta(tema: theme) }

    @ViewBuilder
    private var contenido: some View {
        switch modo {
        case .una:
            Spacer()
            MascotaGota(estado: .bienvenida, lado: MascotaLado.grande, paleta: paleta, animada: true)
                .mascotaContexto(.bienvenida)
            Spacer()
        case .lista, .listaQuieta:
            List(0..<40, id: \.self) { i in
                HStack(spacing: DS.Spacing.md) {
                    MascotaGota(estado: MascotaEstado.allCases[i % MascotaEstado.allCases.count], lado: MascotaLado.chico,
                                paleta: paleta, animada: modo == .lista || i == 0)
                    Text("Fila \(i + 1) · \(MascotaEstado.allCases[i % MascotaEstado.allCases.count].rawValue)")
                    Spacer()
                    Text("S/ 12.50").monospacedDigit()
                }
            }
            .scrollContentBackground(.hidden)
        case .estados:
            Toggle("Animados", isOn: $estadosAnimados).padding(.horizontal)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: DS.Spacing.sm)], spacing: DS.Spacing.md) {
                    ForEach(MascotaEstado.allCases, id: \.self) { estado in
                        VStack(spacing: DS.Spacing.xxs) {
                            MascotaGota(estado: estado, lado: 64, paleta: paleta, animada: estadosAnimados)
                            Text(estado.rawValue).font(.caption2).lineLimit(1).minimumScaleFactor(0.6)
                        }
                    }
                }
                .padding(.horizontal)
            }
        case .info:
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.lg) {
                    ForEach(Array(MascotaInfoCirculo.Variante.allCases.enumerated()), id: \.offset) { n, variante in
                        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                            Text(["A · círculo con la Gota (recomendada)", "B · la Gota sola", "C · «?» con la Gota en la esquina"][n])
                                .font(.subheadline.weight(.semibold))
                            HStack(spacing: DS.Spacing.lg) {
                                ForEach([CGFloat(16), 22, 24], id: \.self) { lado in
                                    VStack {
                                        HStack(alignment: .center, spacing: DS.Spacing.xs) {
                                            Text("Tendencias").font(DS.Typography.subheadlineEmphasized)
                                            MascotaInfoCirculo(lado: lado, variante: variante)
                                        }
                                        Text("\(Int(lado)) pt").font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        .padding()
                        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg))
                    }
                    VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                        Text("Hoy (mascota apagada)").font(.subheadline.weight(.semibold))
                        HStack(spacing: DS.Spacing.xs) {
                            Text("Tendencias").font(DS.Typography.subheadlineEmphasized)
                            WidgetHelpCircleLabel()
                        }
                    }
                    .padding()
                    .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg))
                    HStack(spacing: DS.Spacing.xs) {
                        ChispaYalaIA()
                        Text(MascotaText.chispa).font(.caption)
                    }
                }
                .padding()
            }
        case .habla:
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                    Text("Un consejo").font(.subheadline.weight(.semibold))
                    GotaQueHabla(sitio: .presupuestosHitos, dice: GotaDice(
                        id: "arnes-consejo",
                        partes: [.texto("Tu salud financiera está en 100. Vas bien: sigue registrando para mantenerla.")]))
                    Text("Dato con enlace y salida de IA (dos globos)").font(.subheadline.weight(.semibold))
                    GotaQueHabla(sitio: .ia, globos: [
                        GotaDice(id: "arnes-dato", estado: .propone,
                                 partes: [.destacado("Comidas fuera va al 90 %."), .texto(" Te quedan "),
                                          .cifra("S/ 179.00"), .texto(": unos "), .cifra("S/ 12.79"),
                                          .texto(" al día hasta el 31 dic.")],
                                 acciones: [.init(id: "ver", texto: "Ver presupuesto", hacer: {})]),
                        GotaDice(id: "arnes-ia", titulo: MascotaText.nombre, estado: .loHizo,
                                 partes: [.texto("Este mes llevas "), .cifra("S/ 120.00"),
                                          .texto(" en Transporte, un 20 % más que el mes pasado. La mayor parte es "),
                                          .destacado("Taxi"), .texto(".")])
                    ])
                    Text("Con dos acciones").font(.subheadline.weight(.semibold))
                    GotaQueHabla(sitio: .presupuestosHitos, dice: GotaDice(
                        id: "arnes-pasado", estado: .presupuestoPasado,
                        partes: [.texto("Movilidad pasó por "), .cifra("S/ 3,108.00"),
                                 .texto(". ¿Lo ajustamos o lo dejas así este mes?")],
                        acciones: [.init(id: "ajustar", texto: "Ajustar", estilo: .principal, hacer: {}),
                                   .init(id: "dejar", texto: "Dejar así", estilo: .secundaria, hacer: {})]))
                    Text("Montos ocultos").font(.subheadline.weight(.semibold))
                    GotaQueHabla(sitio: .presupuestosHitos, dice: GotaDice(
                        id: "arnes-oculto",
                        partes: [.texto("Te quedan "), .cifra("S/ 179.00"), .texto(" este mes.")]))
                        .environment(\.amountsHidden, true)
                    Text("Gota viva del «+»").font(.subheadline.weight(.semibold))
                    HStack {
                        Spacer()
                        GotaVivaSobreElMas(opcion: BotonMasOpcion(id: "arnes_chat", icono: "sparkles",
                                                                  texto: MascotaText.nombre, relleno: .proGoldOnCard,
                                                                  esYalaIA: true), tocar: {})
                    }
                }
                .padding()
            }
        }
    }
}

/// Mide cuadros por segundo, el peor cuadro y la CPU del proceso, una vez por segundo.
@Observable
@MainActor
final class MascotaMedidor {
    private(set) var resumen = "midiendo…"
    private var enlace: CADisplayLink?
    private var modo = ""
    private var cuadros = 0
    private var inicio: CFTimeInterval = 0
    private var anterior: CFTimeInterval = 0
    private var peor: CFTimeInterval = 0

    func empezar(modo: String) {
        parar()
        self.modo = modo
        cuadros = 0
        peor = 0
        inicio = CACurrentMediaTime()
        anterior = inicio
        let enlace = CADisplayLink(target: Paso(self), selector: #selector(Paso.tic(_:)))
        enlace.add(to: .main, forMode: .common)
        self.enlace = enlace
    }

    func parar() {
        enlace?.invalidate()
        enlace = nil
    }

    fileprivate func tic(_ link: CADisplayLink) {
        let ahora = link.timestamp
        peor = max(peor, ahora - anterior)
        anterior = ahora
        cuadros += 1
        let pasado = ahora - inicio
        guard pasado >= 1 else { return }
        let fps = Double(cuadros) / pasado
        let cpu = MascotaMedidor.cpuDelProceso()
        resumen = String(format: "%@ · %.0f cps · peor %.0f ms · CPU %.0f %%", modo, fps, peor * 1000, cpu)
        NSLog("MASCOTA-MEDIDA modo=%@ cps=%.1f peor_ms=%.1f cpu=%.1f", modo, fps, peor * 1000, cpu)
        cuadros = 0
        peor = 0
        inicio = ahora
    }

    /// La suma del uso de CPU de los hilos del proceso, en % de un núcleo.
    nonisolated static func cpuDelProceso() -> Double {
        var hilos: thread_act_array_t?
        var cuantos: mach_msg_type_number_t = 0
        guard task_threads(mach_task_self_, &hilos, &cuantos) == KERN_SUCCESS, let hilos else { return -1 }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: hilos)), vm_size_t(Int(cuantos) * MemoryLayout<thread_t>.stride))
        }
        var total = 0.0
        for i in 0..<Int(cuantos) {
            var info = thread_basic_info()
            var n = mach_msg_type_number_t(THREAD_INFO_MAX)
            let r = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { thread_info(hilos[i], thread_flavor_t(THREAD_BASIC_INFO), $0, &n) }
            }
            if r == KERN_SUCCESS, info.flags & TH_FLAGS_IDLE == 0 {
                total += Double(info.cpu_usage) / Double(TH_USAGE_SCALE) * 100
            }
        }
        return total
    }

    /// El destino del `CADisplayLink` (que retiene a su destino): un intermediario débil.
    private final class Paso: NSObject {
        weak var medidor: MascotaMedidor?
        init(_ medidor: MascotaMedidor) { self.medidor = medidor }
        @MainActor @objc func tic(_ link: CADisplayLink) { medidor?.tic(link) }
    }
}
#endif
