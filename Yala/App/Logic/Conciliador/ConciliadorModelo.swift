//
//  ConciliadorModelo.swift
//  Yala
//
//  El flujo del conciliador de una cuenta: elegir el mes, leer el estado de cuenta (`EstadoDeCuentaLector`, la misma
//  lectura de «Empieza con tu último mes»), comparar (`ConciliadorMotor`) y guardar lo que la persona decide. Lo guarda
//  quien presenta la hoja (`AccountDetailSheet`): la lectura cuesta IA y no puede perderse si SwiftUI recrea la vista.
//
//  Al guardar:
//  - lo que falta y está marcado se registra en la cuenta («Registrar») o queda en la Bandeja con origen
//    «Estado de cuenta» («A la Bandeja»); lo no marcado no se guarda;
//  - «Usar el del banco» cambia el monto del registro de Yala;
//  - lo que está solo en Yala y la persona mueve, pasa a la otra cuenta;
//  - las parejas con otro nombre enseñan a Yala el nombre del banco (`MerchantMemoryService`, sin aporte a «Comercios en
//    común»).
//

import Foundation
import SwiftData
import UIKit

@MainActor
@Observable
final class ConciliadorModelo: Identifiable {

    enum Fase: Equatable {
        case ajustes
        case leyendo
        case resultado
        case listo
    }

    /// Lo que se hizo al cerrar, para «Listo».
    struct Resumen: Equatable {
        let registrados: Int
        let aBandeja: Int
        let montosCambiados: Int
        let movidos: Int
        let saldoFinal: Double
        let saldoBanco: Double
        let destino: ConciliadorLogica.Destino
        let fueRegalo: Bool
        var ajustado = false

        var cuadra: Bool { ajustado || ConciliadorMotor.cuadra(saldoFinal, saldoBanco) }
        var ofreceAjuste: Bool {
            !ajustado && ConciliadorLogica.ofreceAjuste(saldoFinal: saldoFinal, saldoBanco: saldoBanco, destino: destino)
        }
    }

    let id = UUID()
    let cuenta: Account
    var mes: DateInterval
    let acceso: ConciliadorLogica.Acceso

    private(set) var fase: Fase = .ajustes
    /// El paso de «Comparando»: 0 leer, 1 leído, 2 comparar, 3 otro nombre, 4 hecho.
    private(set) var paso = 0
    private(set) var paginaEnCurso: Int?
    private(set) var resultado: ConciliadorMotor.Resultado?
    private(set) var pantalla: ConciliadorLogica.Pantalla?
    private(set) var resumen: Resumen?

    /// Lo que falta, marcado para guardar (por id de la fila del banco).
    var marcadas: Set<Int> = []
    /// Montos distintos en los que se usa el del banco.
    var corregidos: Set<Int> = []
    /// Registros solo en Yala que se mueven a otra cuenta.
    var movidos: [String: Account] = [:]
    var verCoinciden = false

    let lector: EstadoDeCuentaLector
    @ObservationIgnored private(set) var borradores: [Int: InboxDraft] = [:]
    @ObservationIgnored private var registros: [String: TransactionItem] = [:]
    @ObservationIgnored private var seguirConLoLeido = false
    @ObservationIgnored private var verLaLista = false
    @ObservationIgnored private var aceptaLaCuenta = false
    @ObservationIgnored private let calendar: Calendar

    init(cuenta: Account, mes: DateInterval, acceso: ConciliadorLogica.Acceso,
         lectura: @escaping EstadoDeCuentaLector.Lectura, calendar: Calendar = .current) {
        self.cuenta = cuenta
        self.mes = mes
        self.acceso = acceso
        self.lector = EstadoDeCuentaLector(leer: lectura)
        self.calendar = calendar
    }

    var monedaCuenta: String { cuenta.currencyCode }

    // MARK: - Abrir y leer

    func abrirPDF(_ datos: Data, clave: String? = nil) -> EstadoDeCuentaLector.Apertura {
        lector.abrir(datos, clave: clave)
    }

    func abrirImagenes(_ datos: [Data]) -> EstadoDeCuentaLector.Apertura {
        lector.abrirImagenes(datos)
    }

    /// Lee todo (o solo las páginas que fallaron) y compara.
    func leer(paginas: [Int]? = nil, context: ModelContext) async {
        fase = .leyendo
        paso = 0
        // P2: sin Pro, la primera va de regalo con el cupo de prueba de la foto, como «Empieza con tu último mes».
        let usaRegalo = acceso == .regalo
        if usaRegalo { FeatureGateService.shared.enableSetupTrial(for: .imageInput) }
        await lector.leer(paginas: paginas) { [weak self] numero in self?.paginaEnCurso = numero }
        if usaRegalo {
            FeatureGateService.shared.disableSetupTrial(for: .imageInput)
            if ConciliadorLogica.gastaElRegalo(lector.desenlace) {
                UserDefaults.standard.set(true, forKey: ConciliadorLogica.Clave.regaloUsado)
            }
        }
        paginaEnCurso = nil
        paso = 2
        comparar(context: context)
        paso = 4
        fase = .resultado
    }

    /// «Seguir con lo leído» tras una página que falló.
    func seguirSinLasFallidas() {
        seguirConLoLeido = true
        recalcularPantalla()
    }

    /// «Elegir categorías» en «vacío»: abre la lista, donde se elige la categoría de cada fila.
    func elegirCategorias() {
        verLaLista = true
        recalcularPantalla()
    }

    /// «Es esta cuenta, seguir»: lo leído se toma en la moneda de la cuenta.
    func aceptarEstaCuenta(context: ModelContext) {
        aceptaLaCuenta = true
        comparar(context: context)
    }

    /// «Cambiar el archivo»: vuelve al principio con el mismo mes.
    func volverAEmpezar() {
        descartarBorradores()
        resultado = nil
        pantalla = nil
        seguirConLoLeido = false
        aceptaLaCuenta = false
        verLaLista = false
        fase = .ajustes
    }

    // MARK: - Comparar

    func comparar(context: ModelContext) {
        let filas = filasDelBanco(context: context)
        let (deYala, saldoInicial) = registrosDeYala(context: context)
        let r = ConciliadorMotor.conciliar(banco: filas, yala: deYala, mes: mes, monedaCuenta: monedaCuenta,
                                           saldoInicial: saldoInicial, calendar: calendar)
        resultado = r
        marcadas = Set(r.faltan.map(\.id))
        corregidos = Set(r.montoDistinto.map(\.banco.id))
        movidos = [:]
        recalcularPantalla()
    }

    private func recalcularPantalla() {
        pantalla = ConciliadorLogica.pantalla(
            desenlace: lector.desenlace, monedaDocumento: lector.monedaDelDocumento, monedaCuenta: monedaCuenta,
            resultado: resultado, seguirConLoLeido: seguirConLoLeido, aceptaLaCuenta: aceptaLaCuenta,
            verLaLista: verLaLista)
    }

    /// Las filas leídas, con su borrador (sin insertar) para el nombre y la categoría que sugiere Yala.
    private func filasDelBanco(context: ModelContext) -> [ConciliadorMotor.FilaBanco] {
        descartarBorradores()
        var filas: [ConciliadorMotor.FilaBanco] = []
        var siguiente = 0
        for respuesta in lector.respuestas {
            for movimiento in respuesta.transactions {
                guard let monto = movimiento.amount else { continue }
                let fecha = Self.fecha(movimiento.date, calendar: calendar)
                let nombre = Self.nombre(movimiento)
                let crudo = Self.crudo(movimiento, nombre: nombre)
                let id = siguiente
                siguiente += 1
                filas.append(ConciliadorMotor.FilaBanco(
                    id: id, fecha: fecha ?? .distantPast, monto: monto, nombre: nombre, crudo: crudo,
                    moneda: aceptaLaCuenta ? nil : movimiento.currency))
                let sola = VisionResponse(imageType: "list", transactions: [movimiento], confidence: respuesta.confidence)
                if let borrador = VisionDraftFactory.makeDrafts(from: sola, rawText: nil, context: context).first {
                    borrador.note = nombre
                    borrador.evidence = crudo
                    borrador.sourceType = .bankStatement
                    borrador.account = nil
                    borradores[id] = borrador
                }
            }
        }
        return filas
    }

    /// Los registros de la cuenta en el mes y el saldo con el que empezó el mes.
    private func registrosDeYala(context: ModelContext) -> ([ConciliadorMotor.RegistroYala], Double) {
        let id = cuenta.persistentModelID
        let todos: [TransactionItem]
        do {
            todos = try context.fetch(FetchDescriptor<TransactionItem>()).filter { $0.account?.persistentModelID == id }
        } catch {
            #if DEBUG
            print("ConciliadorModelo: Error: leyendo los registros de la cuenta: \(error)")
            #endif
            todos = []
        }
        registros = [:]
        var delMes: [ConciliadorMotor.RegistroYala] = []
        var inicial = 0.0
        for (indice, tx) in todos.enumerated() {
            if tx.date < mes.start {
                inicial += tx.amount
            } else if mes.contains(tx.date) {
                let clave = "y\(indice)"
                registros[clave] = tx
                delMes.append(ConciliadorMotor.RegistroYala(
                    id: clave, fecha: tx.date, monto: tx.amount, nombre: Self.nombre(de: tx),
                    esAjuste: tx.balanceAdjustmentType != nil))
            }
        }
        return (delMes, inicial)
    }

    // MARK: - Lo que se ve

    var saldoFinal: Double {
        guard let resultado else { return 0 }
        return ConciliadorMotor.saldoFinal(resultado, faltasMarcadas: marcadas, montosCorregidos: corregidos,
                                           soloMovidos: Set(movidos.keys))
    }

    var saldoBanco: Double { resultado?.saldoBanco ?? 0 }

    var cuadraAhora: Bool { ConciliadorMotor.cuadra(saldoFinal, saldoBanco) }

    /// Los marcados sin categoría: no se pueden registrar hasta elegirla (sí pueden ir a la Bandeja).
    var marcadasSinCategoria: Int {
        marcadas.filter { borradores[$0]?.subcategory == nil }.count
    }

    func borrador(_ fila: ConciliadorMotor.FilaBanco) -> InboxDraft? { borradores[fila.id] }

    func registro(_ id: String) -> TransactionItem? { registros[id] }

    /// Las otras cuentas de la persona en la misma moneda: adónde se puede mover un «solo en Yala». Efectivo primero.
    func cuentasDestino(context: ModelContext) -> [Account] {
        let propia = cuenta.persistentModelID
        let todas: [Account]
        do {
            todas = try context.fetch(FetchDescriptor<Account>())
        } catch {
            #if DEBUG
            print("ConciliadorModelo: Error: leyendo las cuentas: \(error)")
            #endif
            return []
        }
        return todas
            .filter { $0.persistentModelID != propia && !$0.isArchived && !$0.isSystemAccount && $0.parentAccountID == nil }
            .filter { $0.currencyCode == cuenta.currencyCode }
            .sorted { a, b in
                let ea = AccountType(rawValue: a.type) == .cash, eb = AccountType(rawValue: b.type) == .cash
                if ea != eb { return ea }
                return a.name.localizedStandardCompare(b.name) == .orderedAscending
            }
    }

    func alternarTodas() {
        guard let resultado else { return }
        marcadas = marcadas.isEmpty ? Set(resultado.faltan.map(\.id)) : []
    }

    // MARK: - Guardar

    /// Guarda lo decidido y pasa a «Listo».
    func confirmar(_ destino: ConciliadorLogica.Destino, context: ModelContext, currencyConverter: CurrencyConverter) {
        guard let resultado else { return }
        let elegidos = resultado.faltan.filter { marcadas.contains($0.id) }.compactMap { borradores[$0.id] }
        for borrador in elegidos {
            if borrador.modelContext == nil { context.insert(borrador) }
            borrador.account = cuenta
            borrador.needsUserInput.removeAll { $0 == DraftInputRequirement.account }
            borrador.sourceType = .bankStatement
        }

        var montosCambiados = 0
        for pareja in resultado.montoDistinto where corregidos.contains(pareja.banco.id) {
            guard let tx = registros[pareja.yala.id] else { continue }
            tx.amount = pareja.banco.monto
            tx.recalculatePreferredCurrency(context: context)
            montosCambiados += 1
        }
        var movidosHechos = 0
        for (clave, destinoCuenta) in movidos {
            guard let tx = registros[clave] else { continue }
            tx.account = destinoCuenta
            movidosHechos += 1
        }
        aprenderNombres(resultado, context: context)

        var registrados = 0
        do {
            try context.save()
            if destino == .registrar {
                DraftService.shared.setContext(context)
                for borrador in elegidos where borrador.isReadyToApprove {
                    do {
                        _ = try DraftService.shared.approveDraft(borrador, currencyConverter: currencyConverter)
                        registrados += 1
                    } catch {
                        #if DEBUG
                        print("ConciliadorModelo: Error: registrando un movimiento del banco: \(error)")
                        #endif
                    }
                }
            }
        } catch {
            #if DEBUG
            print("ConciliadorModelo: Error: guardando la conciliación: \(error)")
            #endif
        }
        descartarBorradores(conservar: Set(elegidos.map(ObjectIdentifier.init)))
        SessionState.shared.incrementDataVersion()

        let aBandeja = destino == .bandeja ? elegidos.count : elegidos.count - registrados
        resumen = Resumen(
            registrados: registrados, aBandeja: aBandeja, montosCambiados: montosCambiados, movidos: movidosHechos,
            saldoFinal: saldoFinal,
            saldoBanco: resultado.saldoBanco, destino: destino, fueRegalo: acceso == .regalo)
        fase = .listo
    }

    /// «Ajustar X»: un ajuste de saldo el último día del mes por lo que queda.
    func ajustar(context: ModelContext) {
        guard var resumen, resumen.ofreceAjuste,
              let subcategoria = InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: context)
        else { return }
        _ = InitialBalanceService.createAdjustment(
            targetBalance: resumen.saldoBanco, currentBalance: resumen.saldoFinal, for: cuenta,
            subcategory: subcategoria, date: ConciliadorLogica.fechaDelAjuste(mes, calendar: calendar),
            context: context)
        do {
            try context.save()
        } catch {
            #if DEBUG
            print("ConciliadorModelo: Error: guardando el ajuste: \(error)")
            #endif
        }
        SessionState.shared.incrementDataVersion()
        resumen.ajustado = true
        self.resumen = resumen
    }

    /// Lo no guardado se retira: un borrador que nadie eligió no llega a la Bandeja aunque SwiftData lo haya metido en el
    /// contexto al ponerle la categoría.
    func descartarBorradores(conservar: Set<ObjectIdentifier> = []) {
        for borrador in borradores.values where !conservar.contains(ObjectIdentifier(borrador)) {
            guard let contexto = borrador.modelContext, !borrador.isDeleted, borrador.status == .pending else { continue }
            contexto.delete(borrador)
        }
        borradores = [:]
    }

    private func aprenderNombres(_ resultado: ConciliadorMotor.Resultado, context: ModelContext) {
        let memoria = MerchantMemoryService(modelContext: context)
        for pareja in resultado.coinciden where pareja.otroNombre {
            guard let tx = registros[pareja.yala.id], let subcategoria = tx.subcategory else { continue }
            let crudo = pareja.banco.crudo.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !crudo.isEmpty else { continue }
            memoria.updateMemory(merchantRaw: crudo, subcategory: subcategoria, wasCorrection: false)
        }
    }

    // MARK: - Piezas

    static func fecha(_ texto: String?, calendar: Calendar) -> Date? {
        guard let texto else { return nil }
        let formato = DateFormatter()
        formato.calendar = calendar
        formato.timeZone = calendar.timeZone
        formato.locale = Locale(identifier: "en_US_POSIX")
        formato.dateFormat = "yyyy-MM-dd"
        return formato.date(from: texto)
    }

    /// El nombre que sugiere la lectura: el comercio limpio, o el detalle si no hay comercio.
    static func nombre(_ movimiento: VisionTransaction) -> String {
        for texto in [movimiento.merchant, movimiento.note] {
            guard let texto, !texto.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
            let limpio = VisionNoteCleaner.clean(texto)
            return limpio.isEmpty ? texto : limpio
        }
        return ""
    }

    /// Lo que escribe el banco: el detalle leído si lo hay, o el comercio tal cual.
    static func crudo(_ movimiento: VisionTransaction, nombre: String) -> String {
        for texto in [movimiento.note, movimiento.merchant] {
            if let texto, !texto.trimmingCharacters(in: .whitespaces).isEmpty { return texto }
        }
        return nombre
    }

    static func nombre(de tx: TransactionItem) -> String {
        if let nota = tx.note?.trimmingCharacters(in: .whitespaces), !nota.isEmpty { return nota }
        return tx.subcategory?.name ?? ""
    }
}
