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
//  - «Sí, es el mismo» (YAL-712) cambia el monto del registro si el banco cobró otro;
//  - si ese registro ya lo había compensado el ajuste del mes anterior, esa parte del ajuste se deshace (`AjusteDelCierre`);
//  - las parejas con otro nombre enseñan a Yala el nombre del banco (`MerchantMemoryService`, sin aporte a «Comercios en
//    común»).
//
//  En una tarjeta de crédito (card YAL-565) el conciliador trabaja con su grupo de líneas (la principal y sus líneas en
//  otra divisa): las filas leídas se reparten por moneda (`ConciliadorTarjeta`), cada línea tiene su resultado y su saldo,
//  y cada fila se guarda en su línea. `resultado` es el de la principal; `resultados`, todos. Una cuenta normal es un
//  grupo de una línea y se comporta como siempre.
//
//  Las cuotas (YAL-715): una cuota sin compra en Yala se registra como la compra completa (`comprasCompletas`) o sola; y si la
//  compra ya está como un solo gasto, ese gasto pasa a cuotas (`convertidos`) en vez de crear otro.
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
        /// Gastos que ya estaban y pasaron a cuotas.
        var pasadosACuotas = 0
        /// Qué cifras de la principal llevan «≈».
        var aproximado = Aproximado()
        /// Una entrada por línea de la tarjeta, la principal primero (una sola en una cuenta normal).
        var lineas: [ResumenLinea] = []

        var cuadra: Bool { ajustado || ConciliadorMotor.cuadra(saldoFinal, saldoBanco) }
        var ofreceAjuste: Bool {
            !ajustado && ConciliadorLogica.ofreceAjuste(saldoFinal: saldoFinal, saldoBanco: saldoBanco, destino: destino)
        }
    }

    /// Las cifras del cierre que salen de un total que Yala calculó (una compra en cuotas sin total): llevan «≈», como en
    /// la pantalla anterior (YAL-748).
    struct Aproximado: Equatable {
        var final = false
        var banco = false
        /// La diferencia entre los dos: lo calculado que se marcó está en ambos y se anula.
        var diferencia = false
    }

    /// El cierre de una línea: su saldo y si se ajustó.
    struct ResumenLinea: Equatable {
        let lineaID: UUID
        let moneda: String
        let saldoFinal: Double
        let saldoBanco: Double
        var aproximado = Aproximado()
        var ajustado = false

        var cuadra: Bool { ajustado || ConciliadorMotor.cuadra(saldoFinal, saldoBanco) }
        func ofreceAjuste(destino: ConciliadorLogica.Destino) -> Bool {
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
    /// El resultado de la principal (el de la cuenta, en una cuenta normal).
    var resultado: ConciliadorMotor.Resultado? { resultados.first?.resultado }
    /// Un resultado por línea de la tarjeta, la principal primero.
    private(set) var resultados: [ConciliadorTarjeta.ResultadoLinea] = []
    /// Lo que salió de comparar, antes de que la persona conteste «¿Son el mismo gasto?». `resultados` es esto con sus
    /// respuestas puestas, y por eso deshacer es quitar la última.
    @ObservationIgnored private var comparado: [ConciliadorTarjeta.ResultadoLinea] = []
    /// Lo contestado, por cobro y registro, y en qué orden.
    private(set) var respuestas: [ConciliadorMotor.Pregunta: ConciliadorMotor.Respuesta] = [:]
    private(set) var ordenDeRespuestas: [ConciliadorMotor.Pregunta] = []
    /// Las cuentas de cada línea, en el orden de `resultados`.
    private(set) var lineas: [Account] = []
    private(set) var pantalla: ConciliadorLogica.Pantalla?
    private(set) var resumen: Resumen?

    /// Lo que falta, marcado para guardar (por id de la fila del banco). Los ids son únicos entre líneas.
    var marcadas: Set<Int> = []
    /// Cuotas ya registradas que la persona marca igual: salen desmarcadas.
    var cuotasMarcadas: Set<Int> = []
    /// Lo que falta y se registra como su compra en cuotas completa, no solo la cuota del mes.
    private(set) var comprasCompletas: Set<Int> = []
    /// Gastos que ya están en Yala y pasan a cuotas al guardar (por la fila del banco).
    private(set) var convertidos: Set<Int> = []
    /// Las dudosas a las que la persona dijo «Sí, pasarla a cuotas».
    private(set) var reconocidas: Set<Int> = []
    /// Las filas que «no son» el gasto que la app creía, en orden.
    private(set) var separadas: [Int] = []
    /// Montos distintos en los que se usa el del banco.
    var corregidos: Set<Int> = []
    /// Registros solo en Yala que se mueven a otra cuenta.
    var movidos: [String: Account] = [:]
    var verCoinciden = false
    /// Enseña el permiso de IA del conciliador (solo con los datos en iCloud privado).
    var pidePermisoIA = false

    /// La gratis del mes ya se usó en otra conciliación: la hoja enseña la oferta.
    var pidePro = false

    let lector: EstadoDeCuentaLector
    @ObservationIgnored private(set) var borradores: [Int: InboxDraft] = [:]
    @ObservationIgnored private var registros: [String: TransactionItem] = [:]
    /// En qué línea va cada fila del banco (por su id), para guardarla ahí.
    @ObservationIgnored private var lineaDeLaFila: [Int: Account] = [:]
    /// Sube con cada comparación: una respuesta de la IA de otra vuelta no se aplica.
    @ObservationIgnored private var vuelta = 0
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

    /// La conciliación que gasta la gratis del mes: la cuenta (la principal de una tarjeta) y el primer día del período. `nil`
    /// si las cuentas no se pudieron leer: gastarla a nombre de una línea cerraría el mes para la tarjeta.
    private func claveDelCupo(context: ModelContext) -> String? {
        do {
            let principal = try Self.grupoDeLineas(de: cuenta, context: context).first ?? cuenta
            return CupoGratisLogica.clave(cuenta: principal.shortcutID, desde: mes.start)
        } catch {
            #if DEBUG
            print("ConciliadorModelo: Error: leyendo la cuenta del cupo: \(error)")
            #endif
            return nil
        }
    }

    var monedaCuenta: String { lineas.first?.currencyCode ?? cuenta.currencyCode }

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
        // Sin Pro, una al mes, contada en la cuenta: la web o el otro teléfono pueden haberla gastado ya.
        let usaRegalo = acceso == .regalo
        let clave = claveDelCupo(context: context)
        if usaRegalo, let clave {
            guard await CupoGratis.shared.permiteConciliar(clave) else {
                fase = .ajustes
                pidePro = true
                return
            }
        }
        if usaRegalo { FeatureGateService.shared.enableSetupTrial(for: .imageInput) }
        await lector.leer(paginas: paginas) { [weak self] numero in self?.paginaEnCurso = numero }
        if usaRegalo {
            FeatureGateService.shared.disableSetupTrial(for: .imageInput)
            if let clave, ConciliadorLogica.gastaElRegalo(lector.desenlace) {
                await CupoGratis.shared.gastarConciliacion(clave)
            }
        }
        paginaEnCurso = nil
        // Los tres últimos pasos duran lo justo para verse, solo con la Gota en pantalla y sin errores (card YAL-725).
        let espera = ConciliadorEspera.shared.pasos(de: id, desenlace: lector.desenlace)
        paso = 1
        await espera.completar()
        paso = 2
        comparar(context: context)
        await espera.completar()
        await segundaPasada(espera: espera)
    }

    /// Los pares de la IA llegan antes de enseñar la lista: después, moverían las filas bajo el dedo. Si hace falta el
    /// permiso, se para en «Buscando los que tienen otro nombre» hasta que la persona contesta (`contestarPermisoIA`).
    /// `espera` es el mínimo del paso para que se vea la Gota (card YAL-725): lo que tarde la IA ya cuenta.
    private func segundaPasada(espera: ConciliadorEspera.Pasos? = nil) async {
        fase = .leyendo
        paso = 3
        let estaVuelta = vuelta
        if !peticionesDeIA().isEmpty {
            switch ConciliadorIAServicio.permisoActual() {
            case .falta:
                pidePermisoIA = true
                return
            case .concedido:
                await proponerConIA()
            case .no:
                break
            }
        }
        if let espera { await espera.completar() }
        guard vuelta == estaVuelta else { return }
        paso = 4
        if let espera { await espera.gestoFinal() }
        fase = .resultado
    }

    /// «Usar la IA» o «Ahora no». Con «Ahora no» sigue con lo que vio la app, y la próxima conciliación vuelve a preguntar.
    func contestarPermisoIA(_ acepta: Bool) async {
        pidePermisoIA = false
        guard fase == .leyendo else { return }
        let estaVuelta = vuelta
        if acepta {
            ConciliadorIAServicio.aceptarPermiso()
            await proponerConIA()
        }
        guard vuelta == estaVuelta else { return }
        paso = 4
        // La espera de la lectura terminó al pedir el permiso: el «lo hizo» empieza a contar aquí.
        let espera = ConciliadorEspera.shared.pasos(de: id, desenlace: lector.desenlace)
        await espera.gestoFinal()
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
        guard !peticionesDeIA().isEmpty else { return }
        Task { @MainActor in await segundaPasada() }
    }

    /// «Cambiar el archivo»: vuelve al principio con el mismo mes.
    func volverAEmpezar() {
        descartarBorradores()
        vuelta += 1
        comparado = []
        olvidarRespuestas()
        resultados = []
        pantalla = nil
        seguirConLoLeido = false
        aceptaLaCuenta = false
        verLaLista = false
        fase = .ajustes
    }

    // MARK: - Comparar

    func comparar(context: ModelContext) {
        let filas = filasDelBanco(context: context)
        lineas = Self.lineas(de: cuenta, context: context)
        let principal = lineas.first ?? cuenta
        registros = [:]
        let entradas = lineas.enumerated().map { indice, linea in
            registrosDeYala(de: linea, prefijo: "l\(indice)-", context: context)
        }
        let pago = ConciliadorTarjeta.pagoDelPeriodo(mes, statementDay: principal.creditCardStatementDay,
                                                      paymentDay: principal.creditCardPaymentDay, calendar: calendar)
        vuelta += 1
        olvidarRespuestas()
        comparado = ConciliadorTarjeta.conciliar(banco: filas, entradas: entradas, periodo: mes, pagoDelPeriodo: pago,
                                                 calendar: calendar)
        resultados = comparado
        lineaDeLaFila = [:]
        for (linea, r) in zip(lineas, resultados.map(\.resultado)) {
            let ids = r.faltan.map(\.id) + r.cuotasRegistradas.map(\.banco.id) + r.posibles.map(\.banco.id)
                + r.convertibles.map(\.banco.id) + r.montoDistinto.map(\.banco.id)
            for id in ids { lineaDeLaFila[id] = linea }
        }
        marcadas = Set(resultados.flatMap { $0.resultado.faltan.map(\.id) })
        cuotasMarcadas = []
        corregidos = Set(resultados.flatMap { $0.resultado.montoDistinto.map(\.banco.id) })
        movidos = [:]
        comprasCompletas = []
        reconocidas = []
        separadas = []
        convertidos = Set(resultados.flatMap { $0.resultado.convertibles.filter(\.segura).map(\.banco.id) })
        elegirCompletas(entre: marcadas)
        quitarInteresesIncluidos()
        marcadas = faltanAhora
        recalcularPantalla()
    }

    private var faltanAhora: Set<Int> { Set(resultados.flatMap { $0.resultado.faltan.map(\.id) }) }

    // MARK: - Compras en cuotas

    /// El interés que el banco lista aparte de una compra que se guarda completa, o que ya está en cuotas, va con ella: no
    /// falta. Quien llama rehace `marcadas` después: una fila de intereses puede salir de lo que falta o entrar.
    private func quitarInteresesIncluidos() {
        resultados = resultados.map {
            .init(linea: $0.linea, resultado: ConciliadorMotor.sinInteresesIncluidos($0.resultado, comprasCompletas: completas))
        }
    }

    /// «Compra completa» viene elegida, salvo que contara algo dos veces (`CompraPropuesta.aviso`).
    private func elegirCompletas(entre filas: Set<Int>) {
        for r in resultados.map(\.resultado) {
            for fila in r.faltan where filas.contains(fila.id) {
                if let propuesta = r.propuestas[fila.id], propuesta.aviso == nil { comprasCompletas.insert(fila.id) }
            }
        }
    }

    /// «Compra completa» o «Solo esta cuota».
    func elegirCompra(_ fila: Int, completa: Bool) {
        if completa { comprasCompletas.insert(fila) } else { comprasCompletas.remove(fila) }
        aplicarRespuestas()
    }

    /// «Pasarla a cuotas» o «Dejarla como está». En una dudosa, elegir también la reconoce.
    func convertir(_ fila: Int, _ pasa: Bool) {
        reconocidas.insert(fila)
        if pasa { convertidos.insert(fila) } else { convertidos.remove(fila) }
        aplicarRespuestas()
    }

    /// «No es esta»: la cuota pasa a faltar, con su compra propuesta.
    func separar(_ fila: Int) {
        guard !separadas.contains(fila) else { return }
        separadas.append(fila)
        convertidos.remove(fila)
        aplicarRespuestas()
    }

    func deshacerSeparar(_ fila: Int) {
        separadas.removeAll { $0 == fila }
        comprasCompletas.remove(fila)
        aplicarRespuestas()
    }

    /// Las que la persona separó en esta línea, con el gasto que la app creía.
    func separadas(en linea: UUID?) -> [ConciliadorMotor.Convertible] {
        (comparado.first { $0.linea.id == linea }?.resultado.convertibles ?? []).filter { separadas.contains($0.banco.id) }
    }

    func propuesta(_ fila: Int) -> ConciliadorTarjeta.CompraPropuesta? {
        comparado.lazy.compactMap { $0.resultado.propuestas[fila] }.first
    }

    /// El total y la fecha que corrige la persona. La tasa sale de la cuota del banco con ese total.
    func corregirCompra(_ fila: Int, monto: Double, fecha: Date) {
        guard monto.isFinite, monto > 0, let indice = comparado.firstIndex(where: { $0.resultado.propuestas[fila] != nil }),
              let antes = comparado[indice].resultado.propuestas[fila], antes.monto != monto || antes.fecha != fecha
        else { return }
        var resultado = comparado[indice].resultado
        resultado.propuestas[fila] = antes.corregida(monto: monto, fecha: fecha)
        comparado[indice] = .init(linea: comparado[indice].linea, resultado: resultado)
        aplicarRespuestas()
    }

    /// Todo lo que se guarda como compra en cuotas completa, falte o ya esté.
    private var completas: Set<Int> { comprasCompletas.union(convertidos) }

    // MARK: - ¿Son el mismo gasto?

    /// Lo contestado en una línea y cuántas preguntas son: «2 de 3», y el resumen al terminar. Un «No» puede traer otra
    /// pregunta (otro registro del mismo monto), así que `aparte` cuenta los cobros que quedaron aparte, no los «No».
    struct Preguntas: Equatable {
        let total: Int
        let contestadas: Int
        let iguales: Int
        let aparte: Int
    }

    func preguntas(en linea: UUID?) -> Preguntas {
        let cobros = cobrosPreguntados(en: linea)
        let dichas = respuestas.filter { cobros.contains($0.key.banco) }
        let pendientes = resultados.first { $0.linea.id == linea }?.resultado.posibles.map(\.banco.id) ?? []
        let iguales = Set(dichas.filter { $0.value == .esElMismo }.map(\.key.banco))
        return Preguntas(total: dichas.count + pendientes.count, contestadas: dichas.count, iguales: iguales.count,
                         aparte: Set(dichas.keys.map(\.banco)).subtracting(iguales).subtracting(pendientes).count)
    }

    private func cobrosPreguntados(en linea: UUID?) -> Set<Int> {
        guard let r = comparado.first(where: { $0.linea.id == linea })?.resultado else { return [] }
        // También los que faltaban: un registro que se suelta puede traerles una pregunta.
        return Set(r.posibles.map(\.banco.id) + r.faltan.map(\.id))
    }

    /// Algún «Sí, es el mismo» por guardar: aprende el nombre o cambia el monto aunque no quede nada que registrar.
    var hayIgualesPorGuardar: Bool { respuestas.values.contains(.esElMismo) }

    /// La categoría de un registro de Yala, para la tarjeta de la pregunta.
    func categoria(de registro: ConciliadorMotor.RegistroYala) -> String? { registros[registro.id]?.subcategory?.name }

    /// «Sí, es el mismo» o «No, agregar aparte». Lo que va aparte queda marcado para registrar, como todo lo que falta.
    func responder(_ pregunta: ConciliadorMotor.Pregunta, _ respuesta: ConciliadorMotor.Respuesta) {
        guard resultados.contains(where: { $0.resultado.posibles.contains { $0.pregunta == pregunta } }) else { return }
        respuestas[pregunta] = respuesta
        ordenDeRespuestas.append(pregunta)
        aplicarRespuestas()
    }

    /// Vuelve a preguntar por la última contestada de esta línea.
    func deshacerRespuesta(en linea: UUID?) {
        let cobros = cobrosPreguntados(en: linea)
        guard let indice = ordenDeRespuestas.lastIndex(where: { cobros.contains($0.banco) }) else { return }
        let pregunta = ordenDeRespuestas.remove(at: indice)
        respuestas[pregunta] = nil
        aplicarRespuestas()
    }

    private func aplicarRespuestas() {
        let faltaban = faltanAhora
        resultados = comparado.map {
            .init(linea: $0.linea,
                  resultado: ConciliadorMotor.responder(
                    respuestas, en: ConciliadorMotor.separando(Set(separadas), en: $0.resultado), calendar: calendar))
        }
        // Lo que entra en «falta» llega marcado y lo que sale deja de estarlo: contestar un cobro puede mover otro.
        elegirCompletas(entre: faltanAhora.subtracting(faltaban))
        quitarInteresesIncluidos()
        let faltan = faltanAhora
        marcadas = marcadas.intersection(faltan).union(faltan.subtracting(faltaban))
        // Un registro que vuelve a la pregunta ya no está solo en Yala: si se iba a mover de cuenta, no se mueve.
        let solos = Set(resultados.flatMap { $0.resultado.soloEnYala.map(\.id) })
        movidos = movidos.filter { solos.contains($0.key) }
    }

    private func olvidarRespuestas() {
        respuestas = [:]
        ordenDeRespuestas = []
    }

    /// Lo que se le preguntaría a la IA, por índice de línea. Vacío si nada de lo que sobra se parece.
    private func peticionesDeIA() -> [(indice: Int, peticion: ConciliadorIA.Peticion)] {
        guard pantalla == .resultado || esParcial else { return [] }
        return comparado.enumerated().compactMap { indice, linea in
            ConciliadorIA.peticion(linea.resultado, moneda: linea.linea.moneda, detalle: { [registros] id in
                .init(categoria: registros[id]?.subcategory?.name, nota: registros[id]?.note)
            }, calendar: calendar).map { (indice, $0) }
        }
    }

    private var esParcial: Bool {
        if case .paginasFallidas = pantalla { return true }
        return false
    }

    /// La segunda pasada: la IA mira lo que sobró. Un fallo o una espera larga deja la comparación como estaba.
    private func proponerConIA() async {
        let estaVuelta = vuelta
        for (indice, peticion) in peticionesDeIA() {
            let respuesta = await ConciliadorIAServicio.pares(peticion)
            // Mientras contestaba, la persona pudo cambiar de archivo o cerrar.
            guard vuelta == estaVuelta, comparado.indices.contains(indice) else { return }
            guard let respuesta else { continue }
            let linea = comparado[indice]
            comparado[indice] = .init(linea: linea.linea,
                                      resultado: ConciliadorIA.aplicar(respuesta, a: linea.resultado, calendar: calendar))
        }
        resultados = comparado
        elegirCompletas(entre: faltanAhora)
        quitarInteresesIncluidos()
        marcadas = faltanAhora
        recalcularPantalla()
    }

    private func recalcularPantalla() {
        pantalla = ConciliadorLogica.pantalla(
            desenlace: lector.desenlace, monedaDocumento: lector.monedaDelDocumento,
            monedasCuenta: lineas.isEmpty ? [cuenta.currencyCode] : lineas.map(\.currencyCode),
            resultados: resultados.map(\.resultado), seguirConLoLeido: seguirConLoLeido,
            aceptaLaCuenta: aceptaLaCuenta, verLaLista: verLaLista)
    }

    /// El grupo de líneas de la tarjeta de `cuenta`, la principal primero y sus líneas en el orden de `AccountLineLogic`.
    /// Una cuenta normal (o una tarjeta sin líneas) es ella sola. Abierta desde una línea, el grupo es el mismo.
    static func lineas(de cuenta: Account, context: ModelContext) -> [Account] {
        do {
            return try grupoDeLineas(de: cuenta, context: context)
        } catch {
            #if DEBUG
            print("ConciliadorModelo: Error: leyendo las líneas de la tarjeta: \(error)")
            #endif
            return [cuenta]
        }
    }

    private static func grupoDeLineas(de cuenta: Account, context: ModelContext) throws -> [Account] {
        let todas = try context.fetch(FetchDescriptor<Account>())
        let roles = todas.lineRoles
        let porID = Dictionary(todas.map { ($0.shortcutID, $0) }, uniquingKeysWith: { a, _ in a })
        var principal = cuenta
        if case .line(let principalID)? = roles[cuenta.shortcutID], let cabeza = porID[principalID] {
            principal = cabeza
        }
        guard case .principal(let lineIDs)? = roles[principal.shortcutID] else { return [principal] }
        return [principal] + lineIDs.compactMap { porID[$0] }
    }

    /// Las filas leídas, con su borrador (sin insertar) para el nombre y la categoría que sugiere Yala.
    private func filasDelBanco(context: ModelContext) -> [ConciliadorMotor.FilaBanco] {
        descartarBorradores()
        var filas: [ConciliadorMotor.FilaBanco] = []
        let aprendidas = subcategoriasAprendidas(context: context)
        let respuestas = lector.respuestas
        func agregar(_ movimiento: VisionTransaction, confianza: VisionConfidence, fecha: Date? = nil,
                     cuota: ConciliadorTarjeta.CuotaDelBanco? = nil) {
            guard let monto = movimiento.amount else { return }
            let nombre = Self.nombre(movimiento)
            let crudo = Self.crudo(movimiento, nombre: nombre)
            let id = filas.count
            filas.append(ConciliadorMotor.FilaBanco(
                id: id, fecha: fecha ?? Self.fecha(movimiento.date, calendar: calendar) ?? .distantPast, monto: monto,
                nombre: nombre, crudo: crudo, moneda: aceptaLaCuenta ? nil : movimiento.currency,
                subcategoriaAprendida: aprendidas[MerchantCanonicalizer.canonicalize(crudo)], cuota: cuota))
            let sola = VisionResponse(imageType: "list", transactions: [movimiento], confidence: confianza)
            if let borrador = VisionDraftFactory.makeDrafts(from: sola, rawText: nil, context: context).first {
                // Sin nombre leído se queda el que puso la fábrica («Transferencia», card YAL-732).
                if !nombre.isEmpty { borrador.note = nombre }
                borrador.evidence = crudo
                borrador.sourceType = .bankStatement
                borrador.account = nil
                if let fecha { borrador.date = Calendar.current.date(byAdding: .hour, value: 12, to: fecha) ?? fecha }
                borradores[id] = borrador
            }
        }
        // La cuota que el banco lista en su tabla y entre los movimientos entra una vez (YAL-715).
        let movimientos = respuestas.flatMap { r in r.transactions.map { (movimiento: $0, confianza: r.confidence) } }
        let union = ConciliadorTarjeta.unir(lector.cuotas, con: movimientos.map(\.movimiento))
        let fechas = movimientos.compactMap { Self.fecha($0.movimiento.date, calendar: calendar) }
        let dia = ConciliadorTarjeta.diaDeLasCuotas(mes, movimientos: fechas, calendar: calendar)
        let esTarjeta = CompraEnCuotasService.esTarjeta(cuenta)
        for (indice, m) in movimientos.enumerated() where !union.repetidos.contains(indice) {
            let movimiento = m.movimiento
            if esTarjeta, let cuota = ConciliadorTarjeta.cuotaConFechaDeCompra(
                movimiento, fecha: Self.fecha(movimiento.date, calendar: calendar), periodo: mes, dia: dia, calendar: calendar) {
                agregar(movimiento, confianza: m.confianza, fecha: dia, cuota: cuota)
            } else {
                agregar(movimiento, confianza: m.confianza)
            }
        }
        guard let confianza = respuestas.first?.confidence else { return filas }
        for leida in union.cuotas {
            let origen = leida.origen
            let cuota = ConciliadorTarjeta.cuotaDelBanco(origen, fechaCompra: Self.fecha(origen.purchaseDate, calendar: calendar))
            agregar(VisionTransaction(amount: -leida.importe, date: Self.texto(dia, calendar: calendar), merchant: origen.merchant,
                                      note: nil, currency: origen.currency, merchantKind: origen.merchantKind),
                    confianza: confianza, fecha: dia, cuota: cuota)
        }
        return filas
    }

    /// Los textos del banco ya enlazados en otra conciliación, con su subcategoría: los que la persona confirmó y los que
    /// coincidieron solos con otro nombre. `MerchantMemoryService.suggest` no propone nada hasta la tercera vez; aquí basta
    /// una, porque además se pide el mismo monto, la misma subcategoría y que no haya otra pareja posible.
    private func subcategoriasAprendidas(context: ModelContext) -> [String: UUID] {
        do {
            return Dictionary(try context.fetch(FetchDescriptor<MerchantMemory>()).compactMap { memoria in
                memoria.subcategory.map { (memoria.merchantCanonical, $0.shortcutID) }
            }, uniquingKeysWith: { primera, _ in primera })
        } catch {
            #if DEBUG
            print("ConciliadorModelo: Error: leyendo la memoria de comercios: \(error)")
            #endif
            return [:]
        }
    }

    /// Lo que una línea pone en el motor: sus registros del período (con sus compras en cuotas), el saldo con el que
    /// empezó el período y sus compras en cuotas de antes (sus cuotas llegan en este estado de cuenta). `prefijo` hace
    /// únicas las claves entre líneas.
    private func registrosDeYala(de linea: Account, prefijo: String,
                                 context: ModelContext) -> ConciliadorTarjeta.EntradaLinea {
        let id = linea.persistentModelID
        let todos: [TransactionItem]
        do {
            todos = try context.fetch(FetchDescriptor<TransactionItem>()).filter { $0.account?.persistentModelID == id }
        } catch {
            #if DEBUG
            print("ConciliadorModelo: Error: leyendo los registros de la cuenta: \(error)")
            #endif
            todos = []
        }
        let esTarjeta = CompraEnCuotasService.esTarjeta(linea)
        var delPeriodo: [ConciliadorMotor.RegistroYala] = []
        var anteriores: [ConciliadorMotor.RegistroYala] = []
        var previos: [ConciliadorMotor.RegistroYala] = []
        let desdePrevios = calendar.date(byAdding: .day, value: -ConciliadorMotor.diasLiquidacion, to: mes.start) ?? mes.start
        var inicial = 0.0
        let saldos = todos.filter {
            ConciliadorLogica.esAjuste(tipo: $0.balanceAdjustmentType)
                && $0.balanceAdjustmentType != TransactionItem.adjustmentTypeReceivable && $0.date <= mes.end
        }
        var contexto = ConciliadorMotor.ContextoDeCuotas(
            cuentaDesde: todos.map(\.date).min(), ultimoAjuste: saldos.map(\.date).max(), propone: esTarjeta)
        let claveDe = { (indice: Int) in "\(prefijo)y\(indice)" }
        let ajustesDelCierre = todos.enumerated().filter {
            AjusteDelCierre.esDelPeriodoAnterior($0.element, a: mes, calendar: calendar)
        }
        let compras = esTarjeta ? todos.enumerated().filter { $0.element.installmentCount != nil } : []
        for (indice, tx) in todos.enumerated() {
            let cuotas = esTarjeta ? CreditCardReminderScheduler.installmentTerms(of: tx) : nil
            // El interés que Yala apuntó de una cuota va con su compra.
            let interes = InteresCuotasLogic.leer(tx.metaRef).flatMap { ref in
                compras.first { InteresCuotasLogic.esDeLaCompra(ref, creada: $0.element.createdAt) }
                    .map { ConciliadorMotor.InteresDeCuota(compra: claveDe($0.offset), numero: ref.cuota) }
            }
            let clave = claveDe(indice)
            var registro = ConciliadorMotor.RegistroYala(
                id: clave, fecha: tx.date, monto: tx.amount, nombre: Self.nombre(de: tx),
                esAjuste: ConciliadorLogica.esAjuste(tipo: tx.balanceAdjustmentType), cuotas: cuotas,
                subcategoria: tx.subcategory?.shortcutID, interesDe: interes)
            registro.admiteCuotas = tx.balanceAdjustmentType == nil && tx.splitExpenseID == nil && tx.splitSettlementID == nil
            if tx.date < mes.start {
                inicial += tx.amount
                if esTarjeta, cuotas == nil, interes == nil {
                    registros[clave] = tx
                    contexto.historial.append(registro)
                }
                if cuotas != nil {
                    anteriores.append(registro)
                } else if tx.date >= desdePrevios {
                    registros[clave] = tx
                    if !registro.esAjuste, let ajuste = AjusteDelCierre.elQueCompenso(tx, entre: ajustesDelCierre.map(\.element)) {
                        registro.ajusteQueLoCompensa = ajustesDelCierre.first { $0.element === ajuste }.map { claveDe($0.offset) }
                    }
                    previos.append(registro)
                }
            } else if mes.contains(tx.date) {
                registros[clave] = tx
                delPeriodo.append(registro)
            }
        }
        return ConciliadorTarjeta.EntradaLinea(
            linea: ConciliadorTarjeta.Linea(id: linea.shortcutID, moneda: linea.currencyCode),
            yala: delPeriodo, saldoInicial: inicial, cuotasAnteriores: anteriores, previos: previos,
            cuotas: contexto)
    }

    // MARK: - Lo que se ve

    /// El saldo final de la principal según lo marcado.
    var saldoFinal: Double {
        guard let resultado else { return 0 }
        return saldoFinal(resultado)
    }

    /// El saldo final de una línea según lo marcado (los ids son únicos entre líneas: marcar en una no mueve otra).
    func saldoFinal(_ resultado: ConciliadorMotor.Resultado) -> Double {
        ConciliadorMotor.saldoFinal(resultado, faltasMarcadas: marcadas, montosCorregidos: corregidos,
                                    soloMovidos: Set(movidos.keys), cuotasMarcadas: cuotasMarcadas,
                                    comprasCompletas: completas)
    }

    /// Si el saldo que se enseña lleva «≈»: lo que Yala calculó de compras sin total llega al umbral de siempre. El de Yala
    /// cuenta solo lo marcado; el del banco, todas las completas.
    func esAproximado(_ resultado: ConciliadorMotor.Resultado, delBanco: Bool) -> Bool {
        ApproximateMarkThreshold.marks(
            approximate: calculado(resultado) { delBanco || marcadas.contains($0) },
            total: abs(delBanco ? saldoBanco(resultado) : saldoFinal(resultado)))
    }

    /// Lo mismo, para lo que falta entre los dos: solo cuenta lo calculado que NO se marcó, que está en el del banco y no en
    /// el de Yala.
    private func diferenciaEsAproximada(_ resultado: ConciliadorMotor.Resultado) -> Bool {
        ApproximateMarkThreshold.marks(approximate: calculado(resultado) { !marcadas.contains($0) },
                                       total: abs(saldoBanco(resultado) - saldoFinal(resultado)))
    }

    /// Lo que Yala calculó de las compras completas que cumplen `cuenta`.
    private func calculado(_ resultado: ConciliadorMotor.Resultado, cuenta: (Int) -> Bool) -> Double {
        resultado.faltan.filter { comprasCompletas.contains($0.id) && cuenta($0.id) }
            .compactMap { resultado.propuestas[$0.id] }.filter(\.montoAproximado).map(\.monto).reduce(0, +)
    }

    private func aproximado(_ resultado: ConciliadorMotor.Resultado) -> Aproximado {
        Aproximado(final: esAproximado(resultado, delBanco: false), banco: esAproximado(resultado, delBanco: true),
                   diferencia: diferenciaEsAproximada(resultado))
    }

    /// Lo que dice el banco en una línea, con las compras en cuotas que se registran completas contadas enteras.
    func saldoBanco(_ resultado: ConciliadorMotor.Resultado) -> Double {
        ConciliadorMotor.saldoBanco(resultado, comprasCompletas: completas)
    }

    var saldoBanco: Double { resultado.map(saldoBanco) ?? 0 }

    var cuadraAhora: Bool { ConciliadorMotor.cuadra(saldoFinal, saldoBanco) }

    /// Los marcados sin categoría: no se pueden registrar hasta elegirla (sí pueden ir a la Bandeja).
    var marcadasSinCategoria: Int {
        marcadas.union(cuotasMarcadas).filter { borradores[$0]?.subcategory == nil }.count
    }

    /// Una fila de lo que falta, sea de la línea que sea.
    func filaQueFalta(_ id: Int) -> (fila: ConciliadorMotor.FilaBanco, moneda: String)? {
        for linea in resultados {
            if let fila = linea.resultado.faltan.first(where: { $0.id == id }) { return (fila, linea.linea.moneda) }
        }
        return nil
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

    /// Marca o desmarca todo lo que falta, en todas las líneas. Las cuotas ya registradas no entran: se marcan una a una.
    func alternarTodas() {
        guard !resultados.isEmpty else { return }
        marcadas = marcadas.isEmpty ? Set(resultados.flatMap { $0.resultado.faltan.map(\.id) }) : []
    }

    // MARK: - Guardar

    /// Guarda lo decidido y pasa a «Listo».
    func confirmar(_ destino: ConciliadorLogica.Destino, context: ModelContext, currencyConverter: CurrencyConverter) {
        guard let resultado else { return }
        let todos = resultados.map(\.resultado)
        let filasElegidas = todos.flatMap { r in
            r.faltan.filter { marcadas.contains($0.id) }
                + r.cuotasRegistradas.map(\.banco).filter { cuotasMarcadas.contains($0.id) }
        }
        var elegidos: [InboxDraft] = []
        var compras: [ObjectIdentifier: ConciliadorTarjeta.CompraPropuesta] = [:]
        for fila in filasElegidas {
            guard let borrador = borradores[fila.id] else { continue }
            if borrador.modelContext == nil { context.insert(borrador) }
            // Cada fila en su línea: la de su moneda en una tarjeta bimoneda.
            borrador.account = lineaDeLaFila[fila.id] ?? cuenta
            borrador.needsUserInput.removeAll { $0 == DraftInputRequirement.account }
            borrador.sourceType = .bankStatement
            // El de la fila: el interés que ya va con una compra completa se le restó.
            borrador.amount = fila.monto
            if comprasCompletas.contains(fila.id), let compra = propuesta(fila.id) {
                borrador.amount = -compra.monto
                borrador.date = compra.fecha
                // Si se queda en la Bandeja, al confirmarla entra con sus cuotas.
                borrador.evidence = CuotasDelBorrador.escribir(
                    .init(cuotas: compra.cuotas, tea: compra.tea, primerPago: compra.primerPago), en: borrador.evidence,
                    calendar: calendar)
                compras[ObjectIdentifier(borrador)] = compra
            }
            elegidos.append(borrador)
        }

        var montosCambiados = 0
        for pareja in todos.flatMap(\.montoDistinto) where corregidos.contains(pareja.banco.id) {
            guard let tx = registros[pareja.yala.id] else { continue }
            tx.amount = pareja.banco.monto
            tx.recalculatePreferredCurrency(context: context)
            montosCambiados += 1
        }
        // «Sí, es el mismo» con otro monto: el registro toma el del banco.
        for pareja in todos.flatMap(\.coinciden) where pareja.tomaMontoDelBanco {
            guard let tx = registros[pareja.yala.id] else { continue }
            tx.amount = pareja.banco.monto
            tx.recalculatePreferredCurrency(context: context)
            montosCambiados += 1
        }
        deshacerAjustes(todos.flatMap(\.coinciden).filter(\.deshaceAjuste).map(\.yala), context: context)
        var movidosHechos = 0
        for (clave, destinoCuenta) in movidos {
            guard let tx = registros[clave] else { continue }
            tx.account = destinoCuenta
            movidosHechos += 1
        }
        for r in todos { aprenderNombres(r, context: context) }

        var registrados = 0
        var pasadosACuotas = 0
        do {
            try context.save()
            for par in todos.flatMap(\.convertibles) where convertidos.contains(par.banco.id) {
                guard let tx = registros[par.yala.id] else { continue }
                if CompraEnCuotasService.aplicar(tx, cuotas: par.compra.cuotas, tea: par.compra.tea,
                                                 primerPago: par.compra.primerPago, context: context, calendar: calendar) {
                    pasadosACuotas += 1
                }
            }
            if destino == .registrar {
                DraftService.shared.setContext(context)
                for borrador in elegidos where borrador.isReadyToApprove {
                    // Antes de aprobar: aprobar borra el borrador.
                    let compra = compras[ObjectIdentifier(borrador)]
                    do {
                        let tx = try DraftService.shared.approveDraft(borrador, currencyConverter: currencyConverter)
                        registrados += 1
                        if let compra {
                            CompraEnCuotasService.aplicar(tx, cuotas: compra.cuotas, tea: compra.tea,
                                                          primerPago: compra.primerPago, context: context, calendar: calendar)
                        }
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
        let porLinea = zip(lineas, todos).map { linea, r in
            ResumenLinea(lineaID: linea.shortcutID, moneda: linea.currencyCode, saldoFinal: saldoFinal(r),
                         saldoBanco: saldoBanco(r), aproximado: aproximado(r))
        }
        resumen = Resumen(
            registrados: registrados, aBandeja: aBandeja, montosCambiados: montosCambiados, movidos: movidosHechos,
            saldoFinal: saldoFinal,
            saldoBanco: saldoBanco(resultado), destino: destino, fueRegalo: acceso == .regalo,
            pasadosACuotas: pasadosACuotas, aproximado: aproximado(resultado), lineas: porLinea)
        fase = .listo
    }

    /// Lo que el ajuste del período anterior sacó del saldo por no estar aún en el banco, y ya está. Un ajuste que se queda en
    /// cero se borra. Los demás del mismo cierre también lo apuntan: si no, la próxima vez se le descontaría a otro.
    private func deshacerAjustes(_ compensados: [ConciliadorMotor.RegistroYala], context: ModelContext) {
        var tocados: [TransactionItem] = []
        for registro in compensados {
            guard let tx = registros[registro.id], let ajuste = registro.ajusteQueLoCompensa.flatMap({ registros[$0] })
            else { continue }
            ajuste.amount += tx.amount
            let cuentaID = tx.account?.persistentModelID
            for otro in registros.values where otro.account?.persistentModelID == cuentaID
                && AjusteDelCierre.esDelPeriodoAnterior(otro, a: mes, calendar: calendar) {
                AjusteDelCierre.apuntar(tx, en: otro)
            }
            if !tocados.contains(where: { $0 === ajuste }) { tocados.append(ajuste) }
        }
        for ajuste in tocados {
            if abs(ajuste.amount) < ConciliadorMotor.toleranciaSaldo {
                registros = registros.filter { $0.value !== ajuste }
                context.delete(ajuste)
            } else {
                ajuste.recalculatePreferredCurrency(context: context)
            }
        }
    }

    /// «Ajustar X»: un ajuste de saldo en la principal por lo que queda, el último día del período (en una tarjeta con
    /// día de corte, el día de corte).
    func ajustar(context: ModelContext) {
        guard let principal = resumen?.lineas.first?.lineaID ?? lineas.first?.shortcutID else { return }
        ajustar(linea: principal, context: context)
    }

    /// El ajuste de UNA línea de la tarjeta (por su `shortcutID`), si no cuadra. Las demás no se tocan.
    func ajustar(linea lineaID: UUID, context: ModelContext) {
        guard var resumen, let indice = resumen.lineas.firstIndex(where: { $0.lineaID == lineaID }),
              resumen.lineas[indice].ofreceAjuste(destino: resumen.destino),
              let cuentaDeLaLinea = lineas.first(where: { $0.shortcutID == lineaID }),
              let subcategoria = InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists(context: context)
        else { return }
        let linea = resumen.lineas[indice]
        _ = InitialBalanceService.createAdjustment(
            targetBalance: linea.saldoBanco, currentBalance: linea.saldoFinal, for: cuentaDeLaLinea,
            subcategory: subcategoria, date: ConciliadorTarjeta.fechaDelAjuste(mes, calendar: calendar),
            context: context)
        do {
            try context.save()
        } catch {
            #if DEBUG
            print("ConciliadorModelo: Error: guardando el ajuste: \(error)")
            #endif
        }
        SessionState.shared.incrementDataVersion()
        resumen.lineas[indice].ajustado = true
        if indice == 0 { resumen.ajustado = true }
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

    /// `fecha` al revés, con el mismo calendario.
    static func texto(_ fecha: Date, calendar: Calendar) -> String {
        let partes = calendar.dateComponents([.year, .month, .day], from: fecha)
        return String(format: "%04d-%02d-%02d", partes.year ?? 0, partes.month ?? 0, partes.day ?? 0)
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
