//
//  ImportarUltimoMesView.swift
//  Yala
//
//  Tutoriales y guías 2.4, parte 2 (opción I1 de Jürgen, 8-dic): «Empieza con tu último mes». Al llegar de la bienvenida
//  la persona sube el estado de cuenta de su banco y llega al Panel con su cuenta creada, su saldo y sus registros. Tres
//  pasos con el patrón de las guías de Integraciones: «Salir», el nombre, «x de 3» y las rayitas arriba; «‹ Atrás» y el
//  botón de seguir abajo, siempre; «¿Tienes problemas?»; y la celebración solo cuando de verdad se guardó algo leído.
//
//  1 · Elegir: «PDF del banco» o «Excel o CSV», y las dos salidas («No lo tengo a mano», «Empezar en blanco»).
//  2 · Leer: el PDF página a página (`EstadoDeCuentaLector`), con contraseña si la tiene y con las páginas que fallen
//      para volver a leerlas; la tabla con la importación de hoy.
//  3 · Esto leí: «Creamos tu cuenta» y la lista de siempre (`MultiDraftReviewList`). «Guardar los N» o «Mejor a la
//      Bandeja, los reviso después».
//
//  Lo abre el Panel (`Importar24PanelPresentacion`), una vez al llegar y desde el aviso del Panel vacío.
//

import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ImportarUltimoMesView: View {
    enum Salida {
        /// Guardó lo leído: al Panel, con su mes.
        case listo
        /// «Salir», «Empezar en blanco», «Empezar registrando a mano».
        case enBlanco
        /// «Recuérdamelo mañana»: el aviso del Panel vacío.
        case recordar
    }

    let alCerrar: (Salida) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(CurrencyConverter.self) private var currencyConverter

    @State private var progreso = IntegracionGuiaProgreso(total: 3)
    @State private var tipo: Importar24Tipo = .pdf
    @State private var resultado: Importar24Guardado.Resultado?

    // El archivo y su lectura.
    @State private var eligeArchivo = false
    @State private var archivo = ""
    @State private var detalleArchivo: String?
    @State private var lector: EstadoDeCuentaLector?
    @State private var datosPDF: Data?
    @State private var pideClave: ClaveIncorrecta?
    @State private var leyendo = false
    @State private var paginaEnCurso: Int?
    @State private var falloAlAbrir: String?
    @State private var tabla: Importar24Guardado.VistaDeTabla?
    @State private var urlTabla: URL?
    @State private var usaRegalo = false

    // Esto leí.
    @State private var borradores: [InboxDraft] = []
    @State private var preparada: Importar24Guardado.Preparada?
    @State private var seleccion = MultiDraftReviewLogic.Selection<PersistentIdentifier>()
    @State private var nombre = ""
    @State private var tipoCuenta: FirstAccountFlowLogic.Kind = .savings
    @State private var saldo = ""
    @State private var guardando = false
    @State private var falloAlGuardar = false
    @State private var editando: InboxDraft?

    // Las hojas.
    @State private var muestraNoLoTengo = false
    @State private var muestraProblemas = false
    @State private var muestraPro = false
    @State private var muestraPermisoIA = false
    @State private var pendienteIA: PendingAIInput = .image

    struct ClaveIncorrecta: Identifiable {
        let id = UUID()
        let incorrecta: Bool
    }

    var body: some View {
        conHojasTres(conHojasDos(conHojasUno(navegacion)))
    }

    private var navegacion: some View {
        NavigationStack {
            Group {
                if let resultado {
                    Importar24Listo(resultado: resultado) { alCerrar(.listo) }
                } else {
                    paso
                        .safeAreaBar(edge: .top) {
                            Importar24Rayitas(progreso: progreso) { indice in saltar(a: indice) }
                        }
                }
            }
            .yalaScreenBackground(.subtle)
            .navigationTitle(L10n.Importar24.title)
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar { barra }
        }
        .task { Importar24SemillaUITest.sembrarCategoriasSiHaceFalta(context: modelContext) }
    }

    // MARK: - Arriba

    @ToolbarContentBuilder
    private var barra: some ToolbarContent {
        if resultado == nil {
            ToolbarItem(placement: .topBarLeading) {
                YalaToolbarTextButton(L10n.IntegracionesGuias24.exit) { salirSinGuardar() }
                    .accessibilityIdentifier("importar24_exit")
            }
            ToolbarItem(placement: .principal) {
                VStack(spacing: 0) {
                    Text(L10n.Importar24.title)
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(.thPrimaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .accessibilityIdentifier("importar24_root")
                    Text(L10n.IntegracionesGuias24.stepOf(progreso.numero, progreso.total))
                        .font(DS.Typography.labelSmall)
                        .foregroundStyle(.thSecondaryText)
                        .monospacedDigit()
                        .accessibilityIdentifier("importar24_step_of")
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
        }
    }

    // MARK: - Los pasos

    @ViewBuilder
    private var paso: some View {
        switch progreso.actual {
        case 0: pantalla(pasoElegir) { botonesElegir }
        case 1: pantalla(pasoLeer) { botonesLeer }
        default: pantalla(pasoRevisar) { botonesRevisar }
        }
    }

    private func pantalla<Contenido: View, Abajo: View>(
        _ contenido: Contenido, @ViewBuilder abajo: () -> Abajo
    ) -> some View {
        ScrollView {
            contenido
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.lg)
                .frame(maxWidth: DS.Adaptive.readableWidth)
                .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) { abajo() }
        .scrollEdgeEffectStyle(.hard, for: .bottom)
        .id(progreso.actual)
    }

    private var sinPro: Bool { !FeatureGateService.shared.isProUser }

    private var pasoElegir: some View {
        Importar24PasoElegir(
            tipo: $tipo, sinPro: sinPro,
            alNoLoTengo: { muestraNoLoTengo = true },
            alEmpezarEnBlanco: { salirSinGuardar() },
            alTenerProblemas: { muestraProblemas = true })
    }

    private var botonesElegir: some View {
        Importar24BotonesAbajo(
            atrasDesactivado: true, siguiente: L10n.Importar24.chooseFile, siguienteIcono: "doc.badge.plus",
            alAtras: {}, alSiguiente: elegirArchivo
        ) { EmptyView() }
    }

    // MARK: Leer

    private var pasoLeer: some View {
        Importar24PasoLeer(
            archivo: archivo, detalleArchivo: detalleArchivo, tipo: tipo, lineas: lineasDeAvance,
            avance: Importar24Avance(lector),
            nota: notaDeLectura, notaEsError: notaEsError,
            alTenerProblemas: { muestraProblemas = true })
    }

    private var desenlace: Importar24Logica.Desenlace? {
        guard tipo == .pdf, let lector, !leyendo, !lector.paginas.isEmpty,
              lector.paginas.allSatisfy({ $0.estado != nil }) else { return nil }
        return lector.desenlace
    }

    private var lineasDeAvance: [Importar24LineaDeAvance] {
        let abierto = falloAlAbrir == nil && (lector?.paginas.isEmpty == false || tabla != nil)
        var lineas = [Importar24LineaDeAvance(id: "open", texto: abierto ? MascotaEsperas1Texto.archivoAbierto(archivo)
                                                  : L10n.Importar24.opening(archivo),
                                              estado: abierto ? .hecha : (falloAlAbrir == nil ? .enCurso : .aviso))]
        if tipo == .tabla {
            if let tabla {
                lineas.append(.init(id: "result", texto: L10n.Importar24.readRecords(tabla.filas.count),
                                    estado: tabla.filas.isEmpty ? .aviso : .hecha))
            }
            return lineas
        }
        guard let lector, !lector.paginas.isEmpty else { return lineas }
        let total = lector.paginas.count
        // Hecho el paso, dice lo que leyó: «Leyendo 3 páginas» con su ✓ parecía seguir en curso (YAL-747).
        let leidas = lector.paginas.count { $0.yaLeida }
        let lectura = leyendo
            ? L10n.Importar24.readingPage(paginaEnCurso ?? 1, of: total)
            : DetallesConciliacionBandejaTexto.paginas(leidas: leidas, de: total + lector.paginasFuera)
        lineas.append(.init(id: "pages", texto: lectura, estado: leyendo ? .enCurso : (leidas == 0 ? .aviso : .hecha)))
        switch desenlace {
        case .completo(let registros):
            lineas.append(.init(id: "result", texto: L10n.Importar24.readRecords(registros), estado: .hecha))
        case .parcial(_, _, let fallidas):
            lineas.append(.init(id: "result",
                                texto: L10n.Importar24.failedLine(fallidas, timedOut: lector.paginasPorTiempo),
                                estado: .aviso))
        case .nada:
            lineas.append(.init(id: "result", texto: L10n.Importar24.nothingTitle, estado: .aviso))
        case .fallo:
            lineas.append(.init(id: "result", texto: L10n.Importar24.readRecords(0), estado: .aviso))
        case nil:
            break
        }
        return lineas
    }

    private var notaDeLectura: String? {
        if let falloAlAbrir { return falloAlAbrir }
        if tipo == .tabla { return tabla?.filas.isEmpty == true ? L10n.Importar24.nothingBody : nil }
        switch desenlace {
        case .parcial(let registros, let leidas, _):
            return L10n.Importar24.partial(records: registros, pages: leidas)
        case .nada:
            return L10n.Importar24.nothingBody
        case .fallo(let fallo):
            return L10n.Importar24.timedOutNote(fallo, timedOut: lector?.paginasPorTiempo ?? []) ?? mensaje(fallo)
        case .completo:
            guard let fuera = lector?.paginasFuera, fuera > 0 else { return nil }
            return L10n.Importar24.pagesLeftOut(lector?.paginas.count ?? 0)
        case nil:
            return nil
        }
    }

    private var notaEsError: Bool {
        if falloAlAbrir != nil { return true }
        switch desenlace {
        case .nada, .fallo: return true
        default: return tipo == .tabla && tabla?.filas.isEmpty == true
        }
    }

    private func mensaje(_ fallo: ImageEntryFailure) -> String {
        switch fallo {
        case .noConnection: L10n.Importar24.noConnection
        case .unreadable, .unreadableFile: L10n.Importar24.unreadableFile
        case .trialUsedUp: L10n.Importar24.withoutPro
        default: L10n.Importar24.genericError
        }
    }

    private var botonesLeer: some View {
        Importar24BotonesAbajo(
            atrasDesactivado: leyendo, siguiente: textoSiguienteLeer.texto, siguienteIcono: textoSiguienteLeer.icono,
            siguienteDesactivado: leyendo || (falloAlAbrir == nil && desenlace == nil && tabla == nil),
            cargando: leyendo,
            alAtras: volverAElegir, alSiguiente: seguirDesdeLeer
        ) {
            if case .parcial(_, _, let fallidas) = desenlace {
                YalaSecondaryButton(L10n.Importar24.readAgain(fallidas), icon: "arrow.clockwise") {
                    leer(fallidas)
                }
                .accessibilityIdentifier("importar24_read_again")
            }
        }
    }

    private var textoSiguienteLeer: (texto: String, icono: String?) {
        if falloAlAbrir != nil { return (L10n.Importar24.otherFile, "doc.badge.plus") }
        if tipo == .tabla {
            return tabla?.filas.isEmpty == false
                ? (L10n.Importar24.seeWhatIRead, "chevron.right") : (L10n.Importar24.otherFile, "doc.badge.plus")
        }
        switch desenlace {
        case .parcial(let registros, _, _): return (L10n.Importar24.continueWith(registros), "chevron.right")
        case .nada: return (L10n.Importar24.otherFile, "doc.badge.plus")
        case .fallo(.trialUsedUp): return (L10n.Voice.trialSeePro, "sparkles")
        case .fallo: return (L10n.Importar24.tryAgain, "arrow.clockwise")
        default: return (L10n.Importar24.seeWhatIRead, "chevron.right")
        }
    }

    // MARK: Esto leí

    private var reviewItems: [MultiDraftReviewLogic.Item<PersistentIdentifier>] {
        MultiDraftReviewLogic.items(for: borradores.filter { !$0.isDeleted && $0.modelContext != nil },
                                    defaultCurrency: appPreferences.defaultCurrencyCode.rawValue)
    }

    private var aGuardar: [InboxDraft] {
        let ids = Set(MultiDraftReviewLogic.toSave(reviewItems, seleccion).map(\.id))
        return borradores.filter { !$0.isDeleted && ids.contains($0.persistentModelID) }
    }

    private var cuantos: Int { tipo == .tabla ? (tabla?.filas.count ?? 0) : aGuardar.count }

    private var monedaDeLaCuenta: String {
        if tipo == .tabla, let tabla { return tabla.moneda }
        return Importar24Logica.monedaDeLaCuenta(documento: lector?.monedaDelDocumento,
                                                 principal: appPreferences.defaultCurrencyCode.rawValue)
    }

    private var rango: ClosedRange<Date>? {
        if tipo == .tabla, let fechas = tabla?.filas.map(\.fecha), let primera = fechas.min(), let ultima = fechas.max() {
            return primera...ultima
        }
        return lector?.rangoDeFechas
    }

    private var pasoRevisar: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(L10n.Importar24.readRecords(tipo == .tabla ? (tabla?.filas.count ?? 0) : reviewItems.count))
                    .font(DS.Typography.title2)
                    .foregroundStyle(.thPrimaryText)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("importar24_review_title")
                if let rango {
                    // «26–30 de noviembre», con el idioma de la app (sin repetir el mes).
                    Text((rango.lowerBound..<rango.upperBound).formatted(
                        Date.IntervalFormatStyle(date: .long, time: .omitted, locale: LanguageManager.resolved.locale)))
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thSecondaryText)
                }
            }
            Importar24TarjetaCuenta(
                nombre: $nombre, tipo: $tipoCuenta, saldo: $saldo, moneda: monedaDeLaCuenta,
                fechaDelSaldo: rango?.upperBound.formatted(.dateTime.day().month(.wide)))
            if tipo == .tabla, let tabla {
                Importar24FilasDeTabla(filas: tabla.filas)
            } else {
                MultiDraftReviewList(drafts: borradores.filter { !$0.isDeleted && $0.modelContext != nil },
                                     selection: $seleccion) { editando = $0 }
            }
            // Con texto de accesibilidad, «Mejor a la Bandeja» va al final del contenido: en la barra de abajo, a AX5,
            // ocupaba media pantalla.
            if tipo == .pdf, dynamicTypeSize.isAccessibilitySize { enlaceBandeja }
            if falloAlGuardar {
                Text(L10n.Importar24.saveFailed)
                    .font(DS.Typography.body)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("importar24_save_failed")
            }
        }
    }

    private var botonesRevisar: some View {
        Importar24BotonesAbajo(
            atrasDesactivado: guardando, siguiente: L10n.Importar24.save(cuantos), siguienteIcono: "checkmark",
            siguienteDesactivado: cuantos == 0 || guardando, cargando: guardando, siguienteCorto: L10n.Action.save,
            alAtras: volverALeer, alSiguiente: { guardar(.guardar) }
        ) {
            if tipo == .pdf, !dynamicTypeSize.isAccessibilitySize { enlaceBandeja }
        }
    }

    private var enlaceBandeja: some View {
        Importar24Enlace(texto: L10n.Importar24.toInbox, id: "importar24_to_inbox") { guardar(.bandeja) }
            .disabled(guardando || borradores.isEmpty)
    }

    // MARK: - Avance

    private func mover(_ cambio: (inout IntegracionGuiaProgreso) -> Void) {
        var nuevo = progreso
        cambio(&nuevo)
        guard nuevo != progreso else { return }
        DS.Haptic.selection()
        dsWithAnimation(reduceMotion, .easeOut(duration: DS.Animation.normal)) { progreso = nuevo }
    }

    private func saltar(a indice: Int) {
        guard !leyendo, !guardando else { return }
        if progreso.actual == 2, indice < 2 { descartarBorradores() }
        if indice == 0 { olvidarArchivo() }
        mover { $0.saltar(a: indice) }
    }

    private func volverAElegir() {
        olvidarArchivo()
        mover { $0.atras() }
    }

    private func volverALeer() {
        descartarBorradores()
        mover { $0.atras() }
    }

    // MARK: - Elegir el archivo

    private func elegirArchivo() {
        if tipo == .tabla {
            abrirArchivo()
            return
        }
        switch Importar24Logica.accesoPDF(isPro: FeatureGateService.shared.isProUser,
                                         regaloUsado: UserDefaults.standard.bool(forKey: Importar24Logica.Clave.regaloUsado)) {
        case .oferta:
            muestraPro = true
            return
        case .regalo:
            usaRegalo = true
        case .libre:
            usaRegalo = false
        }
        guard appPreferences.hasCurrentAIDataConsent else {
            pendienteIA = .image
            muestraPermisoIA = true
            return
        }
        abrirArchivo()
    }

    /// Con el permiso de IA aceptado en el aviso, sigue donde iba.
    private func permisoIAAceptado() {
        abrirArchivo()
    }

    private func abrirArchivo() {
        #if DEBUG
        if tipo == .tabla, Importar24SemillaUITest.usaTabla {
            do { procesarTabla(try Importar24SemillaUITest.csv()) } catch { falloAlAbrir = L10n.Importar24.unreadableFile }
            return
        }
        if tipo == .pdf, let perfil = Importar24SemillaUITest.perfil {
            procesarPDF(Importar24SemillaUITest.pdf(conClave: perfil == .clave),
                        nombre: Importar24SemillaUITest.nombreDelArchivo)
            return
        }
        #endif
        eligeArchivo = true
    }

    private var tiposDeArchivo: [UTType] {
        tipo == .pdf ? [.pdf] : [.commaSeparatedText, UTType(filenameExtension: "xlsx") ?? .spreadsheet]
    }

    /// Lo que devuelve Archivos: se lee dentro de su permiso y se suelta.
    private func archivoElegido(_ resultado: Result<URL, Error>) {
        guard case .success(let url) = resultado else { return }
        let conPermiso = url.startAccessingSecurityScopedResource()
        defer { if conPermiso { url.stopAccessingSecurityScopedResource() } }
        if tipo == .pdf {
            do {
                procesarPDF(try Data(contentsOf: url), nombre: url.lastPathComponent)
            } catch {
                #if DEBUG
                print("ImportarUltimoMesView: Error: leyendo el PDF elegido: \(error)")
                #endif
                abrirConFallo(nombre: url.lastPathComponent)
            }
        } else {
            // La importación lee la ruta más tarde (al guardar): se copia fuera del permiso de Archivos.
            let copia = FileManager.default.temporaryDirectory.appendingPathComponent("importar24-\(UUID().uuidString)")
                .appendingPathExtension(url.pathExtension)
            do {
                try FileManager.default.copyItem(at: url, to: copia)
                procesarTabla(copia, nombre: url.lastPathComponent)
            } catch {
                #if DEBUG
                print("ImportarUltimoMesView: Error: copiando la tabla elegida: \(error)")
                #endif
                abrirConFallo(nombre: url.lastPathComponent)
            }
        }
    }

    private func abrirConFallo(nombre: String) {
        archivo = nombre
        falloAlAbrir = L10n.Importar24.unreadableFile
        mover { $0.saltar(a: 1) }
    }

    private func olvidarArchivo() {
        lector = nil
        datosPDF = nil
        tabla = nil
        urlTabla = nil
        falloAlAbrir = nil
        detalleArchivo = nil
    }

    // MARK: - Leer

    private func procesarPDF(_ datos: Data, nombre: String) {
        olvidarArchivo()
        archivo = nombre
        datosPDF = datos
        let lectura: EstadoDeCuentaLector.Lectura
        #if DEBUG
        if let perfil = Importar24SemillaUITest.perfil {
            lectura = Importar24SemillaUITest.lectura(perfil)
        } else {
            lectura = EstadoDeCuentaLector.lecturaDeProduccion(monedaPrincipal: appPreferences.defaultCurrencyCode.rawValue)
        }
        #else
        lectura = EstadoDeCuentaLector.lecturaDeProduccion(monedaPrincipal: appPreferences.defaultCurrencyCode.rawValue)
        #endif
        lector = EstadoDeCuentaLector(leer: lectura)
        mover { $0.siguiente() }
        abrir(clave: nil)
    }

    private func abrir(clave: String?) {
        guard let lector, let datosPDF else { return }
        switch lector.abrir(datosPDF, clave: clave) {
        case .pideClave(let incorrecta):
            pideClave = ClaveIncorrecta(incorrecta: incorrecta)
        case .ilegible:
            falloAlAbrir = L10n.Importar24.unreadableFile
        case .abierto(let paginas, _):
            pideClave = nil
            detalleArchivo = nil
            _ = paginas
            leer(nil)
        }
    }

    private func cancelarClave() {
        pideClave = nil
        volverAElegir()
    }

    private func leer(_ paginas: [Int]?) {
        guard let lector else { return }
        leyendo = true
        Task { @MainActor in
            if usaRegalo { FeatureGateService.shared.enableSetupTrial(for: .imageInput) }
            await lector.leer(paginas: paginas) { paginaEnCurso = $0 }
            if usaRegalo {
                FeatureGateService.shared.disableSetupTrial(for: .imageInput)
                if Importar24Logica.gastaElRegalo(lector.desenlace) {
                    UserDefaults.standard.set(true, forKey: Importar24Logica.Clave.regaloUsado)
                    usaRegalo = false
                }
            }
            paginaEnCurso = nil
            leyendo = false
            UIAccessibility.post(notification: .announcement, argument: lineasDeAvance.last?.texto ?? "")
        }
    }

    private func procesarTabla(_ url: URL, nombre: String? = nil) {
        olvidarArchivo()
        archivo = nombre ?? url.lastPathComponent
        urlTabla = url
        mover { $0.siguiente() }
        leyendo = true
        Task { @MainActor in
            defer { leyendo = false }
            do {
                tabla = try await Importar24Guardado.leerTabla(
                    url: url, monedaPrincipal: appPreferences.defaultCurrencyCode.rawValue, container: modelContext.container)
            } catch {
                falloAlAbrir = (error as? LocalizedError)?.errorDescription ?? L10n.Importar24.unreadableFile
            }
        }
    }

    private func seguirDesdeLeer() {
        if falloAlAbrir != nil || tabla?.filas.isEmpty == true {
            volverAElegir()
            return
        }
        switch desenlace {
        case .nada:
            volverAElegir()
        case .fallo(.trialUsedUp):
            muestraPro = true
        case .fallo:
            leer(nil)
        case .completo, .parcial:
            entrarARevisar()
        case nil:
            if tipo == .tabla { entrarARevisar() }
        }
    }

    // MARK: - Esto leí

    private var propuesta: Importar24Guardado.CuentaPropuesta {
        Importar24Guardado.CuentaPropuesta(
            nombre: nombre, tipo: tipoCuenta, moneda: monedaDeLaCuenta,
            saldoFinal: Importar24Logica.saldo(desde: saldo))
    }

    private func entrarARevisar() {
        if tipo == .pdf, let lector {
            descartarBorradores()
            let nuevos = lector.borradores(context: modelContext)
            for borrador in nuevos { modelContext.insert(borrador) }
            do {
                preparada = try Importar24Guardado.prepararCuenta(propuesta, borradores: nuevos, context: modelContext)
            } catch {
                #if DEBUG
                print("ImportarUltimoMesView: Error: preparando la cuenta de lo leído: \(error)")
                #endif
                falloAlGuardar = true
            }
            borradores = nuevos
            seleccion = MultiDraftReviewLogic.Selection()
            seleccion.sync(with: nuevos.map(\.persistentModelID))
        } else {
            falloAlGuardar = false
        }
        mover { $0.siguiente() }
    }

    /// Lo leído que no se guardó: volver atrás o salir lo retira con su cuenta, para no dejarlo dos veces ni dejar una
    /// cuenta que nadie confirmó.
    private func descartarBorradores() {
        guard !borradores.isEmpty || preparada != nil else { return }
        Importar24Guardado.retirar(preparada, borradores: borradores, context: modelContext)
        borradores = []
        preparada = nil
    }

    /// «Salir» y «Empezar en blanco»: sin guardar nada.
    private func salirSinGuardar() {
        if resultado == nil { descartarBorradores() }
        alCerrar(.enBlanco)
    }

    private func guardar(_ destino: Importar24Guardado.Destino) {
        let propuesta = propuesta
        guardando = true
        falloAlGuardar = false
        Task { @MainActor in
            defer { guardando = false }
            do {
                if tipo == .tabla, let tabla, let urlTabla {
                    resultado = try await Importar24Guardado.guardarTabla(
                        tabla, url: urlTabla, cuenta: propuesta, context: modelContext)
                } else if let preparada {
                    let elegidos = destino == .guardar
                        ? aGuardar
                        : borradores.filter { !$0.isDeleted && $0.status == .pending }
                    resultado = try Importar24Guardado.guardar(
                        borradores: elegidos, preparada: preparada, cuenta: propuesta, destino: destino,
                        context: modelContext, currencyConverter: currencyConverter)
                } else {
                    falloAlGuardar = true
                }
            } catch {
                #if DEBUG
                print("ImportarUltimoMesView: Error: guardando: \(error)")
                #endif
                falloAlGuardar = true
                DS.Haptic.error()
            }
        }
    }

    // MARK: - Las hojas

    /// Las hojas y avisos del paso, de tres en tres (el compilador del CI tipa peor con muchos modificadores juntos).
    private func conHojasUno<Contenido: View>(_ contenido: Contenido) -> some View {
        contenido
            .fileImporter(isPresented: $eligeArchivo, allowedContentTypes: tiposDeArchivo) { archivoElegido($0) }
            .sheet(item: $pideClave) { clave in
                Importar24ClaveSheet(claveIncorrecta: clave.incorrecta, alAbrir: { abrir(clave: $0) },
                                     alCancelar: { cancelarClave() })
            }
    }

    private func conHojasDos<Contenido: View>(_ contenido: Contenido) -> some View {
        contenido
            .sheet(isPresented: $muestraNoLoTengo) {
                Importar24NoLoTengoSheet(alRecordar: recordarManana, alEmpezarAMano: empezarAMano)
            }
            .sheet(isPresented: $muestraProblemas) { Importar24ProblemasSheet() }
            .proUpgradeSheet(isPresented: $muestraPro, feature: .imageInput, context: .proFeature)
    }

    private func conHojasTres<Contenido: View>(_ contenido: Contenido) -> some View {
        contenido
            .aiConsentAlert(isPresented: $muestraPermisoIA, pendingInput: $pendienteIA) { _ in permisoIAAceptado() }
            .sheet(item: $editando) { borrador in InboxDraftEditSheet(draft: borrador) }
    }

    private func recordarManana() {
        muestraNoLoTengo = false
        Importar24Apertura.shared.recordar()
        alCerrar(.recordar)
    }

    private func empezarAMano() {
        muestraNoLoTengo = false
        salirSinGuardar()
    }
}
