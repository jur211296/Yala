//
//  Avisos24AprobarApp.swift
//  Yala
//
//  La mitad de la app de «aprobar desde el aviso» (2.4, parte 2): arma la ficha que viaja con el aviso del pago
//  automático, aplica lo que la vista ampliada dejó en la cola del App Group y enseña la vista en la vitrina de pruebas.
//  La mitad compartida con la extensión vive en `Avisos24Aprobar.swift` y `Avisos24AprobarVista.swift`.
//

import Foundation
import SwiftData
import SwiftUI
import UIKit

// MARK: - Textos

/// Tabla propia (`AvisosAprobar24.strings`), leída con el idioma de la app como `Avisos24Text`.
enum AvisosAprobar24Text {
    static let table = "AvisosAprobar24"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "avisosAprobar24.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    static func format(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    static var encabezado: String { string("encabezado") }
    /// «Netflix · hoy, miércoles 9».
    static func comercioYFecha(_ comercio: String, _ dia: String) -> String { format("comercioYFecha", comercio, dia) }
    static var cuenta: String { string("cuenta") }
    static var subcategoria: String { string("subcategoria") }
    static var otra: String { string("otra") }
    static var voOtraCuenta: String { string("vo.otraCuenta") }
    static var voOtraSubcategoria: String { string("vo.otraSubcategoria") }
    static func voCuenta(_ nombre: String) -> String { format("vo.cuenta", nombre) }
    static func voSubcategoria(_ nombre: String) -> String { format("vo.subcategoria", nombre) }
    static var voSeleccionada: String { string("vo.seleccionada") }
    /// «Aprobar S/ 44.90».
    static func aprobar(_ monto: String) -> String { format("aprobar", monto) }
    static var abrirParaTerminar: String { string("abrirParaTerminar") }
    static var abrirYala: String { string("abrirYala") }
    static var faltaCuenta: String { string("motivo.faltaCuenta") }
    static var faltaSubcategoria: String { string("motivo.faltaSubcategoria") }
    static var faltanAmbas: String { string("motivo.faltanAmbas") }
    static var montoVariable: String { string("motivo.montoVariable") }
    static var seCompletaEnYala: String { string("motivo.enYala") }
    static var noGuardadoTitulo: String { string("noGuardado.titulo") }
    static func noGuardadoDetalle(_ comercio: String) -> String { format("noGuardado.detalle", comercio) }
    /// El cuerpo del aviso que llega cuando «Aprobar» no pudo guardar.
    static var noGuardadoAviso: String { string("noGuardado.aviso") }
    static var resueltoTitulo: String { string("resuelto.titulo") }
    static func resueltoDetalle(_ comercio: String) -> String { format("resuelto.detalle", comercio) }
    static var parecidoRepetido: String { string("espera.repetido") }
    static func cuentaArchivada(_ cuenta: String) -> String { format("espera.archivada", cuenta) }
}

// MARK: - La ficha

@MainActor
enum Avisos24AprobarFichas {

    /// Por qué un borrador no se aprueba desde el aviso, en palabras de la persona. «» si se puede.
    static func motivo(tieneCuenta: Bool, tieneSubcategoria: Bool, pideFormulario: Bool, esImporteVariable: Bool)
        -> String
    {
        if pideFormulario { return AvisosAprobar24Text.seCompletaEnYala }
        if !tieneCuenta && !tieneSubcategoria { return AvisosAprobar24Text.faltanAmbas }
        if !tieneCuenta { return AvisosAprobar24Text.faltaCuenta }
        if !tieneSubcategoria { return AvisosAprobar24Text.faltaSubcategoria }
        if esImporteVariable { return AvisosAprobar24Text.montoVariable }
        return ""
    }

    /// La ficha del aviso de un borrador. Con el borrador listo, las cuentas (de la moneda del pago) y las subcategorías
    /// más usadas en los registros recientes, con lo sugerido siempre dentro.
    static func ficha(draft: InboxDraft, comercio: String, monto: String, moneda: String?, estado: Avisos24AprobarEstado,
                      motivo: String, context: ModelContext, ahora: Date = .now) -> Avisos24AprobarFicha {
        var cuentas: [Avisos24AprobarOpcion] = []
        var subcategorias: [Avisos24AprobarOpcion] = []
        if estado == .listo {
            let recientes = registrosRecientes(context: context)
            cuentas = opcionesDeCuenta(recientes: recientes, sugerida: draft.account, moneda: moneda, context: context)
            subcategorias = opcionesDeSubcategoria(recientes: recientes, sugerida: draft.subcategory,
                                                   esGasto: (draft.amount ?? -1) < 0, context: context)
        }
        return Avisos24AprobarFicha(
            clave: ClaveBorrador.de(draft.createdAt), estado: estado, monto: monto, cuentas: cuentas,
            subcategorias: subcategorias, cuentaSugerida: draft.account?.shortcutID.uuidString,
            subcategoriaSugerida: draft.subcategory?.shortcutID.uuidString,
            textos: textos(comercio: comercio, monto: monto, motivo: motivo, ahora: ahora))
    }

    static func textos(comercio: String, monto: String, motivo: String, ahora: Date) -> Avisos24AprobarTextos {
        Avisos24AprobarTextos(
            encabezado: AvisosAprobar24Text.encabezado,
            comercioYFecha: AvisosAprobar24Text.comercioYFecha(comercio, dia(ahora)),
            cuenta: AvisosAprobar24Text.cuenta, subcategoria: AvisosAprobar24Text.subcategoria,
            otra: AvisosAprobar24Text.otra, voOtraCuenta: AvisosAprobar24Text.voOtraCuenta,
            voOtraSubcategoria: AvisosAprobar24Text.voOtraSubcategoria,
            voSeleccionada: AvisosAprobar24Text.voSeleccionada, aprobar: AvisosAprobar24Text.aprobar(monto),
            recordar: Avisos24Text.PagoAutomatico.recordarEnUnaHora,
            cambiarEnYala: Avisos24Text.PagoAutomatico.cambiarEnYala,
            completarEnYala: Avisos24Text.PagoAutomatico.completarEnYala,
            abrirParaTerminar: AvisosAprobar24Text.abrirParaTerminar, abrirYala: AvisosAprobar24Text.abrirYala,
            motivo: motivo, noGuardadoTitulo: AvisosAprobar24Text.noGuardadoTitulo,
            noGuardadoDetalle: AvisosAprobar24Text.noGuardadoDetalle(comercio),
            resueltoTitulo: AvisosAprobar24Text.resueltoTitulo,
            resueltoDetalle: AvisosAprobar24Text.resueltoDetalle(comercio))
    }

    /// «miércoles 9»: el día concreto, en el idioma de la app.
    static func dia(_ fecha: Date) -> String {
        let formato = DateFormatter()
        formato.locale = LanguageManager.resolved.locale
        formato.setLocalizedDateFormatFromTemplate("EEEEd")
        return formato.string(from: fecha)
    }

    /// El relleno de elegido de un color, en hex (molde `Color.selectedFill(hex:)`).
    static func rellenoHex(_ hex: String) -> String {
        guard let rgb = SelectedFillContrast.rgb(fromHex: hex) else { return hex }
        let relleno = SelectedFillContrast.fill(for: rgb)
        func canal(_ valor: Double) -> String {
            String(format: "%02X", Int((min(max(valor, 0), 1) * 255).rounded()))
        }
        return "#" + canal(relleno.red) + canal(relleno.green) + canal(relleno.blue)
    }

    private static let registrosLeidos = 300

    private static func registrosRecientes(context: ModelContext) -> [TransactionItem] {
        var descriptor = FetchDescriptor<TransactionItem>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        descriptor.fetchLimit = registrosLeidos
        do {
            return try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("Avisos24AprobarFichas: Error leyendo registros: \(error)")
            #endif
            return []
        }
    }

    /// Solo cuentas de la moneda del pago: elegir una en otra moneda cambiaría lo que el monto significa.
    private static func opcionesDeCuenta(recientes: [TransactionItem], sugerida: Account?, moneda: String?,
                                         context: ModelContext) -> [Avisos24AprobarOpcion] {
        let elegibles = DraftBuilder.fetchActiveAccounts(context: context)
            .filter { !$0.isSystemAccount && (moneda == nil || $0.currencyCode == moneda) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        var porID = Dictionary(elegibles.map { ($0.shortcutID, $0) }, uniquingKeysWith: { primera, _ in primera })
        if let sugerida { porID[sugerida.shortcutID] = sugerida }
        let usadas = recientes.compactMap { $0.account?.shortcutID }.filter { porID[$0] != nil }
        let masUsadas = CategoryQuickPickLogic.pick(usedNewestFirst: usadas, starters: elegibles.map(\.shortcutID),
                                                    limit: Avisos24AprobarLogica.limite)
        return Avisos24AprobarLogica.chips(masUsadas: masUsadas, sugerida: sugerida?.shortcutID)
            .compactMap { porID[$0] }
            .map(opcion(de:))
    }

    private static func opcionesDeSubcategoria(recientes: [TransactionItem], sugerida: Subcategory?, esGasto: Bool,
                                               context: ModelContext) -> [Avisos24AprobarOpcion] {
        let tipo: TransactionType = esGasto ? .expense : .income
        let todas: [Subcategory]
        do {
            todas = try context.fetch(FetchDescriptor<Subcategory>())
        } catch {
            #if DEBUG
            print("Avisos24AprobarFichas: Error leyendo subcategorías: \(error)")
            #endif
            todas = []
        }
        let elegibles = todas.filter { ManualSubcategoryPickerLogic.isPickable($0, for: tipo) }
        var porID = Dictionary(elegibles.map { ($0.shortcutID, $0) }, uniquingKeysWith: { primera, _ in primera })
        if let sugerida { porID[sugerida.shortcutID] = sugerida }
        let usadas = recientes.filter { ($0.amount < 0) == esGasto }
            .compactMap { $0.subcategory?.shortcutID }.filter { porID[$0] != nil }
        let arranque: [UUID] = esGasto
            ? CategoryQuickPickLogic.expenseStarterSeeds.compactMap { semilla in
                elegibles.first { CategoryEverydayWords.seed(forName: $0.name) == semilla }?.shortcutID
            }
            : []
        let masUsadas = CategoryQuickPickLogic.pick(usedNewestFirst: usadas, starters: arranque,
                                                    limit: Avisos24AprobarLogica.limite)
        return Avisos24AprobarLogica.chips(masUsadas: masUsadas, sugerida: sugerida?.shortcutID)
            .compactMap { porID[$0] }
            .map(opcion(de:))
    }

    private static func opcion(de sub: Subcategory) -> Avisos24AprobarOpcion {
        let categoria = sub.safeCategory
        return Avisos24AprobarOpcion(
            id: sub.shortcutID.uuidString, nombre: sub.name,
            icono: sub.iconName ?? categoria.iconName ?? "tag",
            rellenoHex: rellenoHex(categoria.colorHex),
            etiquetaVoz: AvisosAprobar24Text.voSubcategoria(sub.name))
    }

    private static func opcion(de cuenta: Account) -> Avisos24AprobarOpcion {
        Avisos24AprobarOpcion(id: cuenta.shortcutID.uuidString, nombre: cuenta.name, icono: cuenta.iconName,
                              rellenoHex: rellenoHex(cuenta.colorHex),
                              etiquetaVoz: AvisosAprobar24Text.voCuenta(cuenta.name))
    }

    /// Lo que necesita la extensión para armar la ficha de un gasto del correo del banco (`FichaCorreoBanco`): todas las
    /// cuentas y subcategorías de gasto, de más a menos usada, y los textos con sus huecos.
    static func opcionesDelCorreo(context: ModelContext) -> FichaCorreoBancoOpciones {
        let recientes = registrosRecientes(context: context)
        let cuentas = DraftBuilder.fetchActiveAccounts(context: context).filter { !$0.isSystemAccount }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let cuentaPorID = Dictionary(cuentas.map { ($0.shortcutID, $0) }, uniquingKeysWith: { primera, _ in primera })
        let idsCuentas = CategoryQuickPickLogic.pick(
            usedNewestFirst: recientes.compactMap { $0.account?.shortcutID }.filter { cuentaPorID[$0] != nil },
            starters: cuentas.map(\.shortcutID), limit: max(1, cuentas.count))
        var subcategorias: [Subcategory] = []
        do {
            subcategorias = try context.fetch(FetchDescriptor<Subcategory>())
                .filter { ManualSubcategoryPickerLogic.isPickable($0, for: .expense) }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        } catch {
            #if DEBUG
            print("Avisos24AprobarFichas: Error leyendo subcategorías: \(error)")
            #endif
        }
        let subPorID = Dictionary(subcategorias.map { ($0.shortcutID, $0) }, uniquingKeysWith: { primera, _ in primera })
        let arranque = CategoryQuickPickLogic.expenseStarterSeeds.compactMap { semilla in
            subcategorias.first { CategoryEverydayWords.seed(forName: $0.name) == semilla }?.shortcutID
        }
        let idsSubs = CategoryQuickPickLogic.pick(
            usedNewestFirst: recientes.filter { $0.amount < 0 }.compactMap { $0.subcategory?.shortcutID }
                .filter { subPorID[$0] != nil },
            starters: arranque + subcategorias.map(\.shortcutID), limit: max(1, subcategorias.count))
        var textos = textos(comercio: FichaCorreoBanco.huecoComercio, monto: FichaCorreoBanco.huecoMonto, motivo: "", ahora: .now)
        textos.comercioYFecha = AvisosAprobar24Text.comercioYFecha(FichaCorreoBanco.huecoComercio, FichaCorreoBanco.huecoDia)
        return FichaCorreoBancoOpciones(
            cuentas: idsCuentas.compactMap { cuentaPorID[$0] }.map { .init(moneda: $0.currencyCode, opcion: opcion(de: $0)) },
            subcategorias: idsSubs.compactMap { subPorID[$0] }.map(opcion(de:)),
            textos: textos, idioma: LanguageManager.resolved.locale.identifier)
    }
}

// MARK: - Aplicar lo que dejó la vista

@MainActor
enum Avisos24AprobarCola {

    /// El almacén personal montado. Sin él (o con un cierre de sesión armado) la cola espera a la próxima vuelta.
    static func contexto() -> ModelContext? {
        guard !StorageModePersistence.isSignOutWipeArmed() else { return nil }
        return PersonalContainerHost.shared.container?.mainContext
            ?? ScheduledPaymentNotificationService.shared.modelContext
    }

    /// Pone en el borrador la cuenta y la subcategoría elegidas, y lo guarda. Así el borrador conserva lo elegido pase
    /// lo que pase después. Una cuenta archivada o que ya no existe no se pone.
    @discardableResult
    static func aplicarEleccion(_ decision: Avisos24AprobarDecision, a draft: InboxDraft,
                                context: ModelContext) -> Bool {
        var cambio = false
        if let id = decision.cuentaID.flatMap(UUID.init(uuidString:)), draft.account?.shortcutID != id,
           let cuenta = cuenta(id, context: context), !cuenta.isArchived {
            draft.account = cuenta
            cambio = true
        }
        if let id = decision.subcategoriaID.flatMap(UUID.init(uuidString:)), draft.subcategory?.shortcutID != id,
           let sub = subcategoria(id, context: context) {
            draft.subcategory = sub
            cambio = true
        }
        guard cambio else { return true }
        DraftService.shared.setContext(context)
        do {
            try DraftService.shared.saveDraft(draft)
            return true
        } catch {
            #if DEBUG
            print("Avisos24AprobarCola: Error guardando lo elegido: \(error)")
            #endif
            return false
        }
    }

    /// Al abrir el borrador desde el aviso («Otra…», «Cambiar en Yala»): se abre con lo elegido.
    static func alAbrirBorrador(clave: String) {
        guard let decision = Avisos24AprobarAlmacen.decision(para: clave), let context = contexto() else { return }
        if let draft = Avisos24AperturaBorrador.borrador(clave: clave, in: context) {
            aplicarEleccion(decision, a: draft, context: context)
        } else {
            Avisos24AprobarAlmacen.marcarResueltos([clave])
        }
        Avisos24AprobarAlmacen.quitar(ids: [decision.id])
    }

    /// En cada vuelta a primer plano y tras cada cambio (`NotificationService.limpiarAvisos`): lo que quedó en la cola se
    /// aplica, y lo de un borrador que ya no está pendiente se descarta y se recuerda como resuelto.
    static func alActualizar(pendientes: Set<String>, ahora: Date = .now) async {
        let enCola = Avisos24AprobarAlmacen.cola()
        guard !enCola.isEmpty else { return }
        // Lo del correo del banco llega con la clave del servidor (`mail:<id>`): pasa a la de su borrador, o espera.
        let cola = LiveActivities24Correo.traducir(enCola, pendientes: pendientes, ahora: ahora)
        let plan = Avisos24AprobarLogica.plan(cola: cola, pendientes: pendientes, ahora: ahora)
        Avisos24AprobarAlmacen.quitar(ids: Set(plan.descartar.map(\.id)))
        Avisos24AprobarAlmacen.marcarResueltos(plan.resueltos)
        for decision in plan.aplicar {
            switch decision.accion {
            case .aprobar: await Avisos24PagoAutomatico.aprobar(clave: decision.clave)
            case .abrir: alAbrirBorrador(clave: decision.clave)
            }
        }
    }

    private static func cuenta(_ id: UUID, context: ModelContext) -> Account? {
        var descriptor = FetchDescriptor<Account>(predicate: #Predicate<Account> { $0.shortcutID == id })
        descriptor.fetchLimit = 1
        do {
            return try context.fetch(descriptor).first
        } catch {
            #if DEBUG
            print("Avisos24AprobarCola: Error leyendo la cuenta: \(error)")
            #endif
            return nil
        }
    }

    private static func subcategoria(_ id: UUID, context: ModelContext) -> Subcategory? {
        var descriptor = FetchDescriptor<Subcategory>(predicate: #Predicate<Subcategory> { $0.shortcutID == id })
        descriptor.fetchLimit = 1
        do {
            return try context.fetch(descriptor).first
        } catch {
            #if DEBUG
            print("Avisos24AprobarCola: Error leyendo la subcategoría: \(error)")
            #endif
            return nil
        }
    }
}

// MARK: - Vitrina de pruebas (solo DEBUG)

#if DEBUG
/// `-uitest-avisos24-aprobar-vista <listo|incompleto|noGuardado|resuelto|largo>`: la vista ampliada sobre un fondo de
/// pantalla bloqueada, con los botones del sistema dibujados debajo. XCUITest no puede tocar una notificación; así se
/// prueban los chips, los estados y la accesibilidad, y se sacan las capturas. Todo lo que enseña se llama «PRUEBA-…».
@MainActor
enum Avisos24AprobarVitrina {
    static let argumento = "-uitest-avisos24-aprobar-vista"
    private static var ventana: UIWindow?
    private static var observador: NSObjectProtocol?

    static var estadoPedido: String? {
        UITestHooks.parseValue(after: argumento, from: ProcessInfo.processInfo.arguments)
    }

    /// Lo llama `NotificationService.installAsCenterDelegate`. Monta la vitrina cuando la primera escena se activa.
    static func montarSiLaPiden() {
        guard estadoPedido != nil, observador == nil else { return }
        observador = NotificationCenter.default.addObserver(
            forName: UIScene.didActivateNotification, object: nil, queue: .main) { aviso in
            let escena = aviso.object as? UIWindowScene
            MainActor.assumeIsolated { montar(en: escena) }
        }
    }

    private static func montar(en escena: UIWindowScene?) {
        guard ventana == nil, let escena, let estado = estadoPedido else { return }
        let modelo = Avisos24AprobarModelo(ficha: ficha(estado), resueltos: estado == "resuelto" ? ["PRUEBA-clave"] : [])
        let nueva = UIWindow(windowScene: escena)
        nueva.windowLevel = .alert + 1
        nueva.rootViewController = UIHostingController(rootView: Avisos24AprobarVitrinaVista(modelo: modelo))
        nueva.makeKeyAndVisible()
        ventana = nueva
    }

    static func ficha(_ estado: String) -> Avisos24AprobarFicha {
        let largo = estado == "largo"
        let comercio = largo ? "PRUEBA-Suscripción anual de la plataforma de música" : "PRUEBA-Netflix"
        let monto = YalaFormatterStatic.currency(value: largo ? 1_234.56 : 44.90, currencyCode: "PEN",
                                                 isEstimate: false)
        let cuentas = [
            ("PRUEBA-Visa BBVA 5512", "creditcard.fill", "#6366F1"),
            (largo ? "PRUEBA-Cuenta sueldo del Banco de Crédito" : "PRUEBA-BCP Ahorros", "building.columns.fill",
             "#0EA5E9"),
            ("PRUEBA-Efectivo", "banknote.fill", "#10B981"),
        ].enumerated().map { indice, cuenta in
            Avisos24AprobarOpcion(id: "cuenta-\(indice)", nombre: cuenta.0, icono: cuenta.1,
                                  rellenoHex: Avisos24AprobarFichas.rellenoHex(cuenta.2),
                                  etiquetaVoz: AvisosAprobar24Text.voCuenta(cuenta.0))
        }
        let subcategorias = [
            ("PRUEBA-Streaming", "play.tv.fill", "#EC4899"),
            (largo ? "PRUEBA-Suscripciones y membresías digitales" : "PRUEBA-Suscripciones", "repeat", "#8B5CF6"),
            ("PRUEBA-Música", "music.note", "#F59E0B"),
        ].enumerated().map { indice, sub in
            Avisos24AprobarOpcion(id: "sub-\(indice)", nombre: sub.0, icono: sub.1,
                                  rellenoHex: Avisos24AprobarFichas.rellenoHex(sub.2),
                                  etiquetaVoz: AvisosAprobar24Text.voSubcategoria(sub.0))
        }
        let tipo: Avisos24AprobarEstado = switch estado {
        case "incompleto": .incompleto
        case "noGuardado": .noGuardado
        default: .listo
        }
        let motivo = tipo == .incompleto ? AvisosAprobar24Text.faltaCuenta : ""
        return Avisos24AprobarFicha(
            clave: "PRUEBA-clave", estado: tipo, monto: monto, cuentas: tipo == .listo ? cuentas : [],
            subcategorias: tipo == .listo ? subcategorias : [], cuentaSugerida: cuentas.first?.id,
            subcategoriaSugerida: subcategorias.first?.id,
            textos: Avisos24AprobarFichas.textos(comercio: comercio, monto: monto, motivo: motivo, ahora: .now))
    }
}

/// La vista sobre un fondo oscuro difuminado, en una plataforma como la de iOS, con los botones del sistema debajo.
private struct Avisos24AprobarVitrinaVista: View {
    @Bindable var modelo: Avisos24AprobarModelo
    @State private var ultimoBoton = ""
    @State private var ultimaOtra = ""

    var body: some View {
        ZStack {
            LinearGradient(colors: [.indigo, .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            ScrollView {
                VStack(spacing: DS.Spacing.sm) {
                    Avisos24AprobarVista(modelo: modelo)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    VStack(spacing: 0) {
                        ForEach(modelo.botones) { boton in
                            Button {
                                ultimoBoton = boton.id
                            } label: {
                                HStack {
                                    Text(boton.titulo)
                                    Spacer()
                                    Image(systemName: boton.icono)
                                }
                                .font(DS.Typography.body)
                                .padding(.horizontal, DS.Spacing.lg)
                                .frame(minHeight: 48)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("avisos24_vitrina_boton_\(boton.id)")
                            if boton.id != modelo.botones.last?.id { Divider() }
                        }
                    }
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    // Lo que XCUITest lee: qué se elegiría al pulsar y qué pidió «Otra…».
                    Text(estadoParaPruebas)
                        .font(.caption2)
                        .foregroundStyle(.clear)
                        .accessibilityIdentifier("avisos24_vitrina_estado")
                }
                .padding(.horizontal, DS.Spacing.sm)
                .padding(.top, 120)
            }
        }
        .onAppear {
            modelo.alPedirOtra = { decision in ultimaOtra = "\(decision.accion.rawValue)" }
        }
    }

    private var estadoParaPruebas: String {
        "cuenta=\(modelo.cuentaID ?? "-");sub=\(modelo.subcategoriaID ?? "-");aprobar=\(modelo.puedeAprobar);"
            + "boton=\(ultimoBoton);otra=\(ultimaOtra)"
    }
}
#endif
