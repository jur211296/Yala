//
//  CupoGratis.swift
//  Yala
//
//  Lo que el plan gratis ya usó (YAL-860, decisión de Jürgen del 29-dic-2026: la misma regla en el iPhone y en la web,
//  contada en la cuenta y no en cada aparato).
//
//  - **Voz y fotos:** 5 notas y 5 fotos, una sola vez. Las cuenta el gateway; aquí solo se guarda que ya dijo «se acabó»,
//    para enseñar el candado antes de grabar. Con la cuenta de Yala van a su cubo, y para eso la petición lleva su sesión.
//  - **Conciliar:** una al mes. Con la cuenta de Yala el conteo es suyo (`POST /account/conciliacion`) y aquí queda la copia;
//    sin cuenta (los datos en iCloud), o sin red, cuenta el teléfono.
//
//  Una sola entrada con su dueño dentro, como `AccountEntitlementStore`: la de otra cuenta no vale, y salir la borra.
//

import Foundation

/// Las reglas, sin red ni disco. Las mismas de `shared-core/src/logic/conciliacionGratis.ts`.
nonisolated enum CupoGratisLogica {
    /// La conciliación que gastó la gratis de un mes.
    struct Uso: Codable, Equatable, Sendable {
        /// `2027-01`.
        let mes: String
        /// `<cuenta principal>|<primer día del período>`.
        let clave: String
    }

    static func calendario(_ zona: TimeZone) -> Calendar {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = zona
        return calendario
    }

    static func dia(_ fecha: Date, zona: TimeZone = .current) -> String {
        let partes = calendario(zona).dateComponents([.year, .month, .day], from: fecha)
        return String(format: "%04d-%02d-%02d", partes.year ?? 0, partes.month ?? 0, partes.day ?? 0)
    }

    static func mes(_ fecha: Date, zona: TimeZone = .current) -> String {
        String(dia(fecha, zona: zona).prefix(7))
    }

    /// La misma clave que escribe la web: volver a la misma cuenta y período con otro PDF no gasta otra.
    static func clave(cuenta: UUID, desde: Date, zona: TimeZone = .current) -> String {
        "\(cuenta.uuidString.lowercased())|\(dia(desde, zona: zona))"
    }

    /// Si hoy cabe una conciliación gratis: nadie la gastó este mes, o la que la gastó es `esLaMisma`.
    static func cabe(_ uso: Uso?, hoy: Date, zona: TimeZone = .current, esLaMisma: (String) -> Bool) -> Bool {
        guard let uso, uso.mes == mes(hoy, zona: zona) else { return true }
        return esLaMisma(uso.clave)
    }

    /// El 1 del mes que viene: cuándo hay otra gratis.
    static func vuelve(_ hoy: Date, zona: TimeZone = .current) -> Date {
        let calendario = calendario(zona)
        let inicio = calendario.dateInterval(of: .month, for: hoy)?.start ?? hoy
        return calendario.date(byAdding: .month, value: 1, to: inicio) ?? hoy
    }
}

@MainActor @Observable
final class CupoGratis {
    static let shared = CupoGratis()

    /// Sin cuenta de Yala, lo usado es de este teléfono.
    static let esteTelefono = "device"
    static let claveGuardado = "freePlan.usage"
    #if DEBUG
    /// XCUITest: la prueba de voz y fotos ya se usó.
    static let argumentoPruebaUsada = "-uitest-free-trial-used"
    #endif

    private struct Guardado: Codable {
        var dueno: String
        var agotadas: Set<String> = []
        var conciliacion: CupoGratisLogica.Uso?
    }

    private var guardado: Guardado?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let cuenta: @MainActor () -> String?
    @ObservationIgnored private let sesion: @MainActor () async -> String?
    @ObservationIgnored private let cliente: CloudAccountClient
    @ObservationIgnored private let ahora: () -> Date

    /// `cuenta` es el dueño con los datos en la nube; `nil` si están en iCloud. Las dependencias van por parámetro para las pruebas.
    init(
        defaults: UserDefaults = .standard,
        cuenta: @escaping @MainActor () -> String? = {
            CloudSyncFlags.storageMode == .cloud ? CloudAuthService.shared.currentUserID : nil
        },
        sesion: @escaping @MainActor () async -> String? = { await CloudAuthService.shared.accessToken() },
        cliente: CloudAccountClient? = nil,
        ahora: @escaping () -> Date = { .now }
    ) {
        self.defaults = defaults
        self.cuenta = cuenta
        self.sesion = sesion
        // Sin `attestProvider`: `/account/conciliacion` va por `requireUser`, como el derecho Pro.
        self.cliente = cliente ?? CloudAccountClient()
        self.ahora = ahora
        guard let datos = defaults.data(forKey: Self.claveGuardado) else { return }
        do {
            guardado = try JSONDecoder().decode(Guardado.self, from: datos)
        } catch {
            #if DEBUG
            print("CupoGratis: Error: leyendo lo usado: \(error)")
            #endif
        }
    }

    private var actual: Guardado {
        let dueno = cuenta() ?? Self.esteTelefono
        if let guardado, guardado.dueno == dueno { return guardado }
        return Guardado(dueno: dueno)
    }

    private func guardar(_ nuevo: Guardado) {
        guardado = nuevo
        do {
            defaults.set(try JSONEncoder().encode(nuevo), forKey: Self.claveGuardado)
        } catch {
            #if DEBUG
            print("CupoGratis: Error: guardando lo usado: \(error)")
            #endif
        }
    }

    /// Al salir de la cuenta: su conteo sigue en el servidor y no le toca a quien entre después.
    func olvidarLaCuenta() {
        guard let guardado, guardado.dueno != Self.esteTelefono else { return }
        self.guardado = nil
        defaults.removeObject(forKey: Self.claveGuardado)
    }

    // MARK: - Voz y fotos

    /// Si el gateway ya dijo que no quedan notas o fotos de prueba.
    func agotada(_ funcion: ProFeature) -> Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains(Self.argumentoPruebaUsada) { return true }
        #endif
        return actual.agotadas.contains(funcion.rawValue)
    }

    /// Lo llaman los tres servicios que leen voz y fotos cuando una petición falla. Con cuenta, solo vale si lo agotado es la
    /// prueba de la cuenta: si su sesión no se pudo leer, el gateway contó en el teléfono, y guardarlo le quitaría la suya.
    func anotarSiSeAgoto(_ error: Error, _ funcion: ProFeature) {
        guard ProxyErrorMapper.isTrialExhausted(error), cuenta() == nil || ProxyErrorMapper.isAccountTrial(error) else { return }
        var nuevo = actual
        guard nuevo.agotadas.insert(funcion.rawValue).inserted else { return }
        guardar(nuevo)
    }

    /// La sesión de la cuenta, para que el gateway cuente la prueba en ella (`gateway/src/ai/cuotaDeCuenta.ts`). Solo en lo que
    /// tiene prueba, y nada con los datos en iCloud.
    func cabeceras(_ tarea: ProxyTask) async -> [String: String] {
        guard [.photoRead, .voiceTranscribe, .textParse].contains(tarea), cuenta() != nil, let token = await sesion() else { return [:] }
        return [YalaIAExploreHeader.userToken: token]
    }

    // MARK: - Conciliar

    /// Si hoy cabe una conciliación gratis, con lo que se sabe aquí.
    func cabeConciliar(_ esLaMisma: (String) -> Bool) -> Bool {
        CupoGratisLogica.cabe(actual.conciliacion, hoy: ahora(), esLaMisma: esLaMisma)
    }

    /// Antes de leer: pregunta a la cuenta y decide. Sin respuesta, vale lo que sabe el teléfono.
    func permiteConciliar(_ clave: String) async -> Bool {
        await sincronizar()
        return cabeConciliar { $0 == clave }
    }

    /// Se gastó en `clave`. Queda aquí al instante y después en la cuenta; si no hay red, sube en la próxima consulta.
    func gastarConciliacion(_ clave: String) async {
        var nuevo = actual
        let mes = CupoGratisLogica.mes(ahora())
        guard nuevo.conciliacion?.mes != mes else { return }
        nuevo.conciliacion = CupoGratisLogica.Uso(mes: mes, clave: clave)
        guardar(nuevo)
        await sincronizar()
    }

    /// Trae el conteo de la cuenta, y de paso le lleva lo que este teléfono gastó este mes. Repetirlo no gasta otra.
    func sincronizar() async {
        guard let dueno = cuenta(), let token = await sesion() else { return }
        let mes = CupoGratisLogica.mes(ahora())
        let pendiente = actual.conciliacion.flatMap { $0.mes == mes ? $0 : nil }
        let respuesta = await cliente.conciliacionGratis(jwt: token, zona: TimeZone.current.identifier, gastar: pendiente?.clave)
        guard cuenta() == dueno else { return }
        var nuevo = actual
        switch respuesta {
        case .usada(let uso):
            nuevo.conciliacion = uso
        case .libre:
            // Lo que se gastó mientras la respuesta venía de camino se queda.
            guard nuevo.conciliacion?.mes != mes || nuevo.conciliacion == pendiente else { return }
            nuevo.conciliacion = nil
        case .sinRespuesta:
            return
        }
        guardar(nuevo)
    }

    #if DEBUG
    /// Capturas y XCUITest: deja el mes con la conciliación gastada en otra cuenta, o sin gastar.
    func ponerConciliacion(gastada: Bool) {
        var nuevo = actual
        nuevo.conciliacion = gastada
            ? CupoGratisLogica.Uso(mes: CupoGratisLogica.mes(ahora()), clave: CupoGratisLogica.clave(cuenta: UUID(), desde: ahora()))
            : nil
        guardar(nuevo)
    }
    #endif
}
