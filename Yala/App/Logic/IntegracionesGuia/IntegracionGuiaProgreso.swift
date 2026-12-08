//
//  IntegracionGuiaProgreso.swift
//  Yala
//
//  El avance de una guía de Integraciones (2.4, parte 2): en qué paso está la persona y hasta cuál llegó. Las rayitas de
//  arriba solo llevan a un paso ya visto; «Atrás» y «Siguiente» mueven de uno en uno; «Salir» guarda y «Seguir donde
//  quedaste» vuelve al mismo paso.
//
//  Se guarda con `StepGuideProgressStore` (el mismo de `YalaStepGuide`): el paso más lejano visto va como `completed`,
//  así que «tiene avance» sigue siendo «la clave guarda más de 0», que es lo que mira el detalle de cada integración. El
//  paso en el que estaba y lo elegido dentro (la app, el correo, la IA) van en dos claves propias al lado.
//

import Foundation

nonisolated struct IntegracionGuiaProgreso: Equatable, Sendable {
    let total: Int
    /// El paso que se ve, de 0 a `total - 1`.
    private(set) var actual: Int
    /// El paso más lejano que ya se vio. Las rayitas llevan hasta aquí.
    private(set) var maxVisto: Int

    /// `maxVisto` manda: un paso actual por encima es de un avance viejo (la clave del paso más lejano se borró y la del
    /// actual no) y se recorta a él.
    init(total: Int, actual: Int = 0, maxVisto: Int = 0) {
        self.total = max(1, total)
        self.maxVisto = min(max(0, maxVisto), self.total - 1)
        self.actual = min(max(0, actual), self.maxVisto)
    }

    var esPrimero: Bool { actual == 0 }
    var esUltimo: Bool { actual == total - 1 }
    /// El paso de antes del último: su «Siguiente» se llama «Listo, a probar».
    var esPenultimo: Bool { actual == total - 2 }
    /// «3 de 9»: el paso que se ve, contando desde 1.
    var numero: Int { actual + 1 }

    mutating func siguiente() {
        guard !esUltimo else { return }
        actual += 1
        maxVisto = max(maxVisto, actual)
    }

    mutating func atras() {
        guard !esPrimero else { return }
        actual -= 1
    }

    /// Las rayitas: solo a un paso ya visto. Uno sin ver no hace nada.
    func puedeSaltar(a paso: Int) -> Bool { paso >= 0 && paso <= maxVisto }

    mutating func saltar(a paso: Int) {
        guard puedeSaltar(a: paso) else { return }
        actual = paso
    }

    /// Lo elegido cambió el número de pasos (Gmail tiene más que Outlook): se conserva lo visto que sigue existiendo.
    func conTotal(_ nuevo: Int) -> IntegracionGuiaProgreso {
        IntegracionGuiaProgreso(total: nuevo, actual: actual, maxVisto: maxVisto)
    }
}

/// Dónde se guarda. Del dispositivo, como `StepGuideProgressStore`: los pasos se hacen en este iPhone.
nonisolated enum IntegracionGuiaProgresoStore {
    static func actualKey(_ progresoID: String) -> String { "integracionGuia.actual.\(progresoID)" }
    static func eleccionKey(_ progresoID: String) -> String { "integracionGuia.eleccion.\(progresoID)" }

    static func cargar(_ progresoID: String, total: Int, defaults: UserDefaults = .standard) -> IntegracionGuiaProgreso {
        limpiarTrasElResetDePruebas()
        let maxVisto = defaults.integer(forKey: StepGuideProgressStore.key(progresoID))
        let actual = defaults.object(forKey: actualKey(progresoID)) == nil ? maxVisto : defaults.integer(forKey: actualKey(progresoID))
        return IntegracionGuiaProgreso(total: total, actual: actual, maxVisto: maxVisto)
    }

    /// Guarda en qué paso está y hasta cuál llegó. En el primer paso sin haber pasado de él no guarda nada: abrir y salir
    /// no es «avance» y el detalle seguiría diciendo «Empezar».
    static func guardar(_ progreso: IntegracionGuiaProgreso, progresoID: String, defaults: UserDefaults = .standard) {
        guard progreso.maxVisto > 0 else {
            borrar(progresoID, defaults: defaults)
            return
        }
        defaults.set(progreso.maxVisto, forKey: StepGuideProgressStore.key(progresoID))
        defaults.set(progreso.actual, forKey: actualKey(progresoID))
    }

    /// Terminar la guía la deja para repasarla desde el principio, como `YalaStepGuide`. Lo elegido se queda.
    static func borrar(_ progresoID: String, defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: StepGuideProgressStore.key(progresoID))
        defaults.removeObject(forKey: actualKey(progresoID))
    }

    /// Lo elegido dentro de la guía, como texto: `app=yape;correo=gmail;ia=claude`.
    static func guardarEleccion(_ valor: String, progresoID: String, defaults: UserDefaults = .standard) {
        defaults.set(valor, forKey: eleccionKey(progresoID))
    }

    static func eleccion(_ progresoID: String, defaults: UserDefaults = .standard) -> String? {
        limpiarTrasElResetDePruebas()
        return defaults.string(forKey: eleccionKey(progresoID))
    }

    static func tieneAvance(_ progresoID: String, defaults: UserDefaults = .standard) -> Bool {
        limpiarTrasElResetDePruebas()
        return defaults.integer(forKey: StepGuideProgressStore.key(progresoID)) > 0
    }

    /// Las claves de avance de las cinco guías (`IntegracionGuiaID.progresoID`, escritas a mano: este tipo no está atado
    /// al actor principal).
    static let progresoIDs = ["integracionGuia.avisos", StepGuideProgressStore.applePay, StepGuideProgressStore.bankEmailGmail,
                              "integracionGuia.ia", "integracionGuia.siri"]

    /// SOLO DEBUG. `-uitest-reset` borra el paso más lejano de las guías de antes (`AppBootstrapper`), no las claves de
    /// estas: sin esto, una prueba abría la guía donde la dejó la anterior. Una vez por proceso, antes de la primera
    /// lectura, sin tocar `UITestHooks` ni el arranque (son de todos).
    static func limpiarTrasElResetDePruebas() {
        #if DEBUG
        _ = limpiezaDePruebas
        #endif
    }

    #if DEBUG
    private static let limpiezaDePruebas: Void = {
        guard ProcessInfo.processInfo.arguments.contains("-uitest-reset") else { return }
        let defaults = UserDefaults.standard
        for id in progresoIDs {
            defaults.removeObject(forKey: StepGuideProgressStore.key(id))
            defaults.removeObject(forKey: actualKey(id))
            defaults.removeObject(forKey: eleccionKey(id))
        }
    }()
    #endif
}

extension IntegracionGuiaEleccionHecha {
    var codificada: String { "app=\(app.rawValue);correo=\(correo.rawValue);ia=\(ia.rawValue)" }

    init(codificada: String?) {
        self.init()
        for parte in (codificada ?? "").split(separator: ";") {
            let par = parte.split(separator: "=", maxSplits: 1).map(String.init)
            guard par.count == 2 else { continue }
            switch par[0] {
            case "app": if let valor = BankNoticeBank(rawValue: par[1]) { app = valor }
            case "correo": if let valor = BankEmailProvider(rawValue: par[1]) { correo = valor }
            case "ia": if let valor = ConectaTuIALogic.Provider(rawValue: par[1]) { ia = valor }
            default: break
            }
        }
    }
}
