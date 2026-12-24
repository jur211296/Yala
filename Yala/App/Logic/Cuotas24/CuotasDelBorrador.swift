//
//  CuotasDelBorrador.swift
//  Yala
//
//  Las cuotas de una compra que la conciliación manda a la Bandeja (YAL-742): sin esto, al confirmarla quedaba como un gasto de
//  una sola vez.
//
//  Van en `InboxDraft.evidence`, detrás de lo que escribe el banco: «ELECTRO ANDINA⏎cuotas:12:0.349:2026-10-10». Una columna propia
//  exigiría desplegar el esquema de iCloud y el del servidor antes de publicar; `evidence` ya viaja por los dos. La app no lo enseña
//  en un borrador de «Estado de cuenta»; Yala web y el conector quitan esta línea (`loQueLlego`). `rawText` no sirve: es parte del ancla de sincronización del borrador y no puede cambiar.
//  Solo se escribe en borradores de `.bankStatement`: en los demás, `evidence` dice de dónde vienen.
//

import Foundation

struct CuotasDelBorrador: Equatable {
    static let prefijo = "cuotas:"

    let cuotas: Int
    /// TEA en tanto por uno; 0 sin intereses.
    let tea: Double
    /// El día de pago de la primera cuota, que sale de la cuota que cobró el banco.
    let primerPago: Date

    // MARK: - En el texto

    @MainActor
    static func leer(_ evidence: String?, calendar: Calendar = .current) -> CuotasDelBorrador? {
        guard let linea = evidence?.split(separator: "\n").last, linea.hasPrefix(prefijo) else { return nil }
        let partes = linea.dropFirst(prefijo.count).split(separator: ":")
        guard partes.count == 3, let cuotas = Int(partes[0]), CuotasCalculo.cuotasRange.contains(cuotas), cuotas >= 2,
              let tea = Double(partes[1]), tea.isFinite, tea >= 0,
              let pago = ConciliadorModelo.fecha(String(partes[2]), calendar: calendar) else { return nil }
        return CuotasDelBorrador(cuotas: cuotas, tea: tea, primerPago: pago)
    }

    /// `evidence` con estas cuotas, o sin ninguna con `nil`. Lo que escribe el banco se queda.
    @MainActor
    static func escribir(_ cuotas: CuotasDelBorrador?, en evidence: String?, calendar: Calendar = .current) -> String? {
        let lineas = (evidence ?? "").split(separator: "\n", omittingEmptySubsequences: false).filter { !$0.hasPrefix(prefijo) }
        let banco = lineas.joined(separator: "\n")
        guard let cuotas else { return banco.isEmpty ? nil : banco }
        let dia = ConciliadorModelo.texto(cuotas.primerPago, calendar: calendar)
        return "\(banco)\n\(prefijo)\(cuotas.cuotas):\(cuotas.tea):\(dia)"
    }

    // MARK: - En el borrador

    /// Las cuotas con las que se guarda este borrador, si su cuenta es una tarjeta de crédito y es un gasto.
    @MainActor
    static func de(_ borrador: InboxDraft, calendar: Calendar = .current) -> CuotasDelBorrador? {
        guard borrador.sourceType == .bankStatement, (borrador.amount ?? 0) < 0,
              CompraEnCuotasService.esTarjeta(borrador.account) else { return nil }
        return leer(borrador.evidence, calendar: calendar)
    }

    /// Como las enseña y las edita el chip del editor: los meses de gracia que faltan entre la primera cuota de una compra de
    /// esa fecha y la del banco.
    @MainActor
    func elegidas(fechaCompra: Date, tarjeta: Account?, calendar: Calendar = .current) -> CuotasElegidas {
        let sinGracia = CompraEnCuotasService.primerPago(fechaCompra: fechaCompra, tarjeta: tarjeta, mesesDeGracia: 0,
                                                         yaGuardada: false, calendar: calendar)
        return CuotasElegidas(cuotas: cuotas, tea: tea,
                              mesesDeGracia: max(0, CuotasCalculo.meses(desde: sinGracia, hasta: primerPago, calendar: calendar)))
    }

    /// Al cambiar de cuenta en el editor. Las que trajo la conciliación no se pierden con una cuenta que no es de crédito: esperan
    /// a que vuelva una que sí lo sea. Sin `guardadas`, lo de siempre (`CuotasChipLogic.alCambiarCuenta`).
    static func alCambiarCuenta(elegidas: CuotasElegidas?, enPausa: CuotasElegidas?, guardadas: CuotasDelBorrador?,
                                nuevaEsTarjeta: Bool) -> (elegidas: CuotasElegidas?, enPausa: CuotasElegidas?, avisa: Bool) {
        if nuevaEsTarjeta, let enPausa { return (enPausa, nil, false) }
        let r = CuotasChipLogic.alCambiarCuenta(elegidas, nuevaEsTarjeta: nuevaEsTarjeta)
        return (r.elegidas, r.avisa && guardadas != nil ? elegidas : enPausa, r.avisa)
    }

    /// Las cuotas que deja el chip. Si la persona no las tocó son las del banco, con su primer pago exacto.
    @MainActor
    static func alCerrar(_ elegidas: CuotasElegidas?, iniciales: CuotasElegidas?, guardadas: CuotasDelBorrador?,
                         fechaCompra: Date, tarjeta: Account?, calendar: Calendar = .current) -> CuotasDelBorrador? {
        guard let elegidas else { return nil }
        if let guardadas, elegidas == iniciales { return guardadas }
        let pago = CompraEnCuotasService.primerPago(fechaCompra: fechaCompra, tarjeta: tarjeta,
                                                    mesesDeGracia: elegidas.mesesDeGracia, yaGuardada: false, calendar: calendar)
        return CuotasDelBorrador(cuotas: elegidas.cuotas, tea: elegidas.tea, primerPago: pago)
    }
}
