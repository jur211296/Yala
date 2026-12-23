//
//  AsistentePagoPlanificadoView.swift
//  Yala
//
//  «Nuevo pago planificado» por pasos (encargo del 17-nov): una pregunta por pantalla con lo sugerido ya elegido,
//  «Usar formulario» arriba y, al final, el resumen con «Crear pago». Segundo asistente sobre `AsistenteCreacionView`
//  (molde: `AsistentePresupuestoView`). Las respuestas de tipo, día y aviso son las de Primeros pasos
//  (`FirstScheduledPaymentFlowView`). Desde el 21-nov pregunta también si es un gasto compartido (solo con algún grupo
//  activo: grupo, moneda y división) y «¿Algo más?» (descripción, etiquetas, fecha de fin y activo, ya puestos), en
//  `AsistentePagoCompartidoPasos`, y guarda con `AsistentePagoPlanificadoCreador`. Desde el 7-dic-2026 pregunta «¿De qué
//  cuenta sale?» justo antes del monto (`AsistentePasoCuenta`), y el monto va en la moneda de esa cuenta. Lo que no
//  pregunta (cobro en vez de pago, «Cada N») queda como en el formulario recién abierto.
//

import SwiftData
import SwiftUI

struct AsistentePagoPlanificadoView: View {
    typealias Logica = AsistentePagoPlanificadoLogica
    private typealias T = L10n.PrimerosPasos23.Payment
    private typealias P = L10n.PrimerosPasos23.Plan
    private typealias A = L10n.AsistentePagoPlanificado
    private typealias Flujo = FirstScheduledPaymentFlowView
    private typealias Pr = L10n.PrestamoAsistente

    @Bindable var estado: AsistentePagoPlanificadoEstado
    /// Se guardó el pago (para el aviso «Primer pago: …» de la lista).
    let alGuardar: (UUID) -> Void
    /// Se creó el pago, o se descartó: quien presenta cierra la hoja.
    let alCerrar: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(AppPreferences.self) private var appPreferences

    // Datos de la persona (se vuelven a leer si el contenido se rehace: no son respuestas).
    @State private var subcategoriasPorTipo: [Logica.Tipo: Subcategory] = [:]
    @State private var cuentaNombre = ""
    @State private var didLoad = false
    @State private var muestraOtra = false
    /// La subcategoría elegida en «Otra subcategoría» (la hoja escribe aquí).
    @State private var otra: Subcategory?
    @State private var otraAlAbrir: PersistentIdentifier?
    @State private var creando = false
    @State private var fallo = false
    @State private var muestraPermiso = false
    /// La hoja del logo, desde la fila «Logo» del resumen (8-dic-2026).
    @State private var muestraLogo = false
    /// Los grupos activos (no archivados ni ocultos), las cuentas y las etiquetas: datos, no respuestas.
    @State private var grupos: [SplitGroup] = []
    @State private var miembrosPorZona: [String: Int] = [:]
    @State private var cuentas: [Account] = []
    @State private var etiquetas: [Tag] = []
    @State private var cuentaPorDefecto: Account?
    /// «Préstamos y créditos», la subcategoría con que se guarda un préstamo del banco (YAL-393), si la persona la tiene.
    @State private var subcategoriaPrestamo: Subcategory?
    @FocusState private var nombreEnfocado: Bool
    @FocusState private var montoEnfocado: Bool
    /// El cursor del monto: al reformatear con la coma de miles se recoloca (`AmountInputHelper.reformatKeepingCaret`).
    @State private var montoSeleccion: TextSelection?

    private var paso: Logica.Paso { estado.navegador.actual }
    private var draft: FirstScheduledPaymentDraft { estado.draft }
    private var tituloCrear: String {
        dynamicTypeSize.isAccessibilitySize ? A.crearCorto : A.crear
    }

    var body: some View {
        AsistenteCreacionView(
            titulo: A.titulo,
            pregunta: pregunta,
            detalle: detalle,
            indice: estado.navegador.indice(en: estado.pasos),
            total: estado.pasos.count,
            identidad: paso.rawValue,
            tituloPrincipal: paso == .resumen ? tituloCrear : L10n.Action.next,
            puedeSeguir: estado.puedeSeguir && !creando,
            puedeRetroceder: estado.navegador.puedeRetroceder,
            tieneRespuestas: estado.navegador.tieneRespuestas,
            tituloDescartar: A.descartarTitulo,
            ocupado: creando,
            celebracion: estado.navegador.creado ? (estado.esPrestamo ? MascotaPreguntaTexto.prestamoListo : L10n.IAGuiados.donePayment) : nil,
            alSeguir: seguir,
            alRetroceder: { estado.navegador.retroceder(en: estado.pasos) },
            alUsarFormulario: { estado.usarFormulario() },
            alCerrar: alCerrar
        ) {
            tarjeta
        } contenido: {
            respuesta
        }
        .onAppear(perform: cargar)
        .onChange(of: paso) { _, nuevo in alEntrar(en: nuevo) }
        .modifier(PrestamoBorradorObservadores(borrador: $estado.prestamo))
        .modifier(AsistentePagoPresentaciones(
            muestraOtra: $muestraOtra, otra: $otra, alCerrarOtra: aplicarOtra,
            fallo: $fallo, muestraPermiso: $muestraPermiso, alCerrarPermiso: { estado.navegador.terminar() }
        ))
    }

    // MARK: - Pregunta

    private var pregunta: String {
        switch paso {
        case .tipo: return T.kindQuestion
        case .nombre: return A.nombrePregunta
        case .cuenta: return A.cuentaPregunta
        case .monto: return estado.esPrestamo ? Pr.montoPregunta : A.montoPregunta
        case .prestamoTasa: return Pr.tasaPregunta
        case .prestamoCuotas: return Pr.cuotasPregunta
        case .prestamoDia: return Pr.diaPregunta
        case .prestamoPrimera: return Pr.primeraPregunta
        case .prestamoPagadas: return Pr.pagadasPregunta
        case .prestamoCuotaBanco: return Pr.cuotaBancoPregunta
        case .prestamoDesembolso: return Pr.desembolsoPregunta
        case .compartido: return A.compartidoPregunta
        case .reparto: return A.repartoPregunta
        case .frecuencia: return A.frecuenciaPregunta
        case .dia: return A.diaPregunta(draft.frequency)
        case .aviso: return T.reminderQuestion
        case .algoMas: return A.algoMasPregunta
        case .resumen: return A.resumenPregunta
        }
    }

    private var detalle: String? {
        switch paso {
        case .tipo: return T.kindSubtitle
        case .nombre: return A.nombreDetalle
        case .cuenta: return A.cuentaDetalle
        case .monto: return estado.esPrestamo ? Pr.montoDetalle : A.montoDetalle
        case .prestamoTasa: return Pr.tasaDetalle
        case .prestamoCuotas: return Pr.cuotasDetalle
        case .prestamoDia: return Pr.diaDetalle
        case .prestamoPrimera: return Pr.primeraDetalle
        case .prestamoPagadas: return Pr.pagadasDetalle
        case .prestamoCuotaBanco: return Pr.cuotaBancoDetalle
        case .prestamoDesembolso: return Pr.desembolsoDetalle
        case .compartido: return A.compartidoDetalle
        case .reparto: return A.repartoDetalle
        case .frecuencia: return A.frecuenciaDetalle
        case .dia: return A.diaDetalle
        case .aviso: return T.reminderSubtitle
        case .algoMas: return A.algoMasDetalle
        case .resumen: return A.resumenDetalle
        }
    }

    // MARK: - Respuesta

    @ViewBuilder
    private var respuesta: some View {
        switch paso {
        case .tipo: tipo
        case .nombre: nombre
        case .cuenta:
            AsistentePasoCuenta(estado: estado, cuentas: cuentas, grupos: grupos, cuentaPorDefecto: cuentaPorDefecto)
        case .monto: monto
        case .compartido:
            AsistentePasoCompartido(estado: estado, grupos: grupos,
                                    miembrosActivos: { miembrosPorZona[$0.cloudKitZoneID] ?? 0 })
        case .reparto:
            AsistentePasoReparto(estado: estado, grupos: grupos, cuentas: cuentas, cuentaPorDefecto: cuentaPorDefecto)
        case .frecuencia: frecuencia
        case .dia: dia
        case .aviso: aviso
        case .algoMas:
            AsistentePasoAlgoMas(estado: estado, etiquetas: etiquetas)
        case .prestamoTasa, .prestamoCuotas, .prestamoDia, .prestamoPrimera, .prestamoPagadas, .prestamoCuotaBanco,
             .prestamoDesembolso:
            pasosPrestamo
        case .resumen:
            if estado.esPrestamo { pasosPrestamo } else { resumen }
        }
    }

    private var tipo: some View {
        VStack(spacing: DS.Spacing.md) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.Spacing.sm),
                                     count: TutorialGridColumns.count(3, dynamicTypeSize: dynamicTypeSize)),
                      spacing: DS.Spacing.sm) {
                ForEach(Logica.Tipo.allCases.filter { subcategoriasPorTipo[$0] != nil }) { tipo in
                    TutorialSelectableTile(
                        icon: tipo.seedIcon,
                        color: color(de: subcategoriasPorTipo[tipo]),
                        title: Flujo.kindTitle(tipo),
                        isOn: draft.kind == tipo,
                        id: "asistente_pago_tipo_\(tipo.rawValue)"
                    ) { elegir(tipo) }
                }
                // «Préstamo del banco» (YAL-393): sus preguntas son otras. No «Préstamo» a secas, que es el chip de
                // Compartido.
                TutorialSelectableTile(
                    icon: "building.columns.fill",
                    color: subcategoriaPrestamo.map { color(de: $0) } ?? theme.accent,
                    title: Pr.tipo,
                    isOn: estado.esPrestamo,
                    id: "asistente_pago_tipo_prestamo"
                ) { elegirPrestamo() }
            }
            if draft.kind == nil, !estado.esPrestamo, let otra = subcategoriaElegida {
                AsistenteOpcion(titulo: otra.name, detalle: otra.category?.name, icono: otra.iconName ?? "tag.fill",
                                elegida: true, id: "asistente_pago_otra_elegida") { abrirOtra() }
            } else {
                Button(T.otherSubcategory, action: abrirOtra)
                    .font(DS.Typography.body.weight(.semibold))
                    .foregroundStyle(theme.accentText)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityIdentifier("asistente_pago_otra")
            }
            if !estado.esPrestamo {
                TutorialToggleRow(title: T.isSubscription, hint: T.isSubscriptionHint,
                                  isOn: $estado.draft.isSubscription, id: "asistente_pago_suscripcion")
            }
        }
    }

    private var nombre: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            AsistenteTarjeta(esCampo: true) {
                TextField("", text: $estado.draft.name, prompt: Text(T.detailsNamePlaceholder).yalaFieldPrompt())
                    .font(DS.Typography.title3)
                    .yalaFieldText()
                    .focused($nombreEnfocado)
                    .submitLabel(.next)
                    .onSubmit { if estado.puedeSeguir { seguir() } }
                    .onChange(of: estado.draft.name) { _, _ in
                        if nombreEnfocado { estado.nombreEditado = true }
                    }
                    .padding(DS.Spacing.lg)
                    .accessibilityLabel(A.nombrePregunta)
                    .accessibilityIdentifier("asistente_pago_nombre")
            }
            if !ejemplosDeNombre.isEmpty {
                FlowLayout(spacing: DS.Spacing.sm) {
                    ForEach(ejemplosDeNombre, id: \.self) { ejemplo in
                        TutorialChip(title: ejemplo, isOn: draft.name == ejemplo, id: "asistente_pago_ejemplo") {
                            estado.draft.name = ejemplo
                            estado.nombreEditado = true
                            nombreEnfocado = false
                        }
                    }
                }
            }
        }
    }

    private var monto: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            AsistenteTarjeta(esCampo: true) {
                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                    // La moneda de la cuenta elegida (o del reparto): VoiceOver la dice con su código.
                    Text(CurrencyCode(rawValue: monedaVisible)?.symbol ?? monedaVisible)
                        .font(DS.Typography.title2)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(monedaVisible)
                        .accessibilityIdentifier("asistente_pago_monto_moneda")
                    TextField("", text: $estado.montoTexto, selection: $montoSeleccion.onlyWhenRequested,
                              prompt: Text(verbatim: "0").yalaFieldPrompt())
                        .font(DS.Typography.largeTitle.weight(.bold))
                        .yalaFieldText()
                        .amountKeyboard()
                        .focused($montoEnfocado)
                        .onChange(of: estado.montoTexto) { _, nuevo in filtrarMonto(nuevo) }
                        .onChange(of: montoEnfocado) { _, enfocado in if !enfocado { montoSeleccion = nil } }
                        .accessibilityLabel(A.montoPregunta)
                        .accessibilityIdentifier("asistente_pago_monto")
                }
                .padding(DS.Spacing.lg)
            }
            if !estado.esPrestamo {
                TutorialToggleRow(title: T.detailsVariable, hint: T.detailsVariableHint,
                                  isOn: $estado.draft.isVariableAmount, id: "asistente_pago_variable")
            }
        }
    }

    private var frecuencia: some View {
        VStack(spacing: DS.Spacing.sm) {
            ForEach(Logica.Frecuencia.allCases) { opcion in
                AsistenteOpcion(titulo: Flujo.frequencyTitle(opcion), detalle: A.frecuenciaPista(opcion),
                                elegida: draft.frequency == opcion, id: "asistente_pago_frecuencia_\(opcion.rawValue)") {
                    estado.draft.frequency = opcion
                }
            }
        }
    }

    @ViewBuilder
    private var dia: some View {
        switch draft.frequency {
        case .monthly: diaDelMes
        case .weekly: diaDeLaSemana
        case .yearly, .once:
            AsistenteTarjeta {
                DatePicker(T.whenDate, selection: $estado.draft.date, in: rangoDeFechas, displayedComponents: .date)
                    .padding(DS.Spacing.md)
                    .accessibilityIdentifier("asistente_pago_fecha")
            }
        }
    }

    /// «Una vez», de hoy en adelante (como el formulario de un pago nuevo); «Cada año», cualquier fecha (cuenta el día y
    /// el mes).
    private var rangoDeFechas: PartialRangeFrom<Date> {
        draft.frequency == .once ? Calendar.current.startOfDay(for: .now)... : Date.distantPast...
    }

    private var diaDelMes: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            FlowLayout(spacing: DS.Spacing.sm) {
                ForEach(Logica.diasDelMes(), id: \.self) { numero in
                    TutorialChip(title: "\(numero)", isOn: draft.dayOfMonth == numero, id: "asistente_pago_dia_\(numero)") {
                        estado.draft.dayOfMonth = numero
                    }
                }
            }
            AsistenteTarjeta {
                // Un `Picker` de menú fuera de una lista solo pinta el valor: el rótulo va en su fila.
                HStack(spacing: DS.Spacing.sm) {
                    Text(A.otroDia)
                        .font(DS.Typography.body)
                    Spacer(minLength: DS.Spacing.sm)
                    Picker(A.otroDia, selection: $estado.draft.dayOfMonth) {
                        ForEach(1...31, id: \.self) { numero in
                            Text(verbatim: "\(numero)").tag(numero)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .accessibilityLabel(A.otroDia)
                    .accessibilityIdentifier("asistente_pago_otro_dia")
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.sm)
            }
        }
    }

    private var diaDeLaSemana: some View {
        let nombres = Calendar.current.standaloneWeekdaySymbols
        return VStack(spacing: DS.Spacing.sm) {
            ForEach(FirstScheduledPaymentFlowLogic.weekdaysMondayFirst, id: \.self) { dia in
                AsistenteOpcion(titulo: nombres[dia - 1].capitalized(with: AppLocale.current),
                                elegida: draft.weekday == dia, id: "asistente_pago_semana_\(dia)") {
                    estado.draft.weekday = dia
                }
            }
        }
    }

    private var aviso: some View {
        let opciones: [(Logica.Aviso, String, String)] = [
            (.threeDaysBefore, T.reminderThreeDays, "bell.badge.fill"),
            (.oneDayBefore, T.reminderOneDay, "bell.fill"),
            (.sameDay, T.reminderSameDay, "calendar.badge.clock"),
            (.none, P.noThanks, "bell.slash.fill"),
        ]
        return VStack(spacing: DS.Spacing.sm) {
            ForEach(opciones, id: \.0) { opcion, titulo, icono in
                AsistenteOpcion(titulo: titulo, icono: icono, elegida: (draft.reminder ?? Logica.Aviso.none) == opcion,
                                id: "asistente_pago_aviso_\(opcion.rawValue)") {
                    estado.draft.reminder = opcion
                }
            }
        }
    }

    // MARK: - Préstamo del banco (YAL-393)

    private var pasosPrestamo: some View {
        AsistentePasosPrestamo(estado: estado, paso: paso, moneda: monedaVisible,
                               cuentaNombre: estado.tieneCuentas ? cuentaPorDefectoActual?.name : nil,
                               valorCuenta: valorCuenta)
    }

    /// Los nombres de ejemplo bajo «¿Cómo lo llamamos?»: los del tipo, o los de un préstamo.
    private var ejemplosDeNombre: [String] {
        if estado.esPrestamo { return [Pr.nombrePropuesto, L10n.Subcategory.vehicleLoan, Pr.nombreHipotecario] }
        return draft.kind.map { Flujo.examples(for: $0) } ?? []
    }

    // MARK: - Resumen

    /// El pago que se arma, a la vista en todas las preguntas. Cuándo toca se enseña desde que se contesta.
    @ViewBuilder
    private var tarjeta: some View {
        if estado.esPrestamo { tarjetaPrestamo } else { tarjetaPago }
    }

    private var tarjetaPrestamo: some View {
        let nombre = Logica.nombreLimpio(draft.name)
        return MascotaPreguntaTarjeta(
            linea: MascotaPreguntaLinea(
                icono: aspecto.icon, color: aspecto.color, nombre: nombre.isEmpty ? Pr.tipo : nombre,
                esProvisional: nombre.isEmpty, detalle: estado.tieneCuentas ? cuentaPorDefectoActual?.name : nil,
                cifra: estado.monto.map(dinero) ?? "—"),
            identificador: "asistente_pago_tarjeta_prestamo")
    }

    private var tarjetaPago: some View {
        let conFecha = paso == .dia || estado.navegador.respondidos.contains(.dia)
        return FirstPaymentCardPreview(
            name: Logica.nombreLimpio(draft.name),
            look: aspecto,
            due: !conFecha ? nil : primerPago.map { TutorialPlanningMath.dueInText($0) },
            // La tarjeta pone ella el «≈» y el signo (como en Primeros pasos): el monto va sin marca.
            // Compartido, tu parte: es lo que la lista enseñará del pago (el total va en la frase y en «Monto»).
            amount: montoDeLaTarjeta.map { appPreferences.currency($0, currencyCode: monedaVisible) },
            isEstimate: draft.isVariableAmount,
            subcategoryName: subcategoriaElegida?.name,
            accountName: cuentaPorDefectoActual?.name ?? cuentaNombre,
            isSubscription: draft.isSubscription,
            summary: conFecha ? frase : nil,
            // El logo que se va a guardar, con la regla de la fila «Logo» (opción B de Jürgen, 2026-12-09).
            logo: MerchantLogoRowValue.logo(brandLogoID: estado.extras.brandLogoID,
                                            customLogoData: estado.extras.customLogoData,
                                            paymentName: Logica.nombreLimpio(draft.name))
        )
    }

    private var resumen: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            AsistenteTarjeta {
                fila(.tipo, A.resumenTipo, valorTipo)
                Divider().padding(.leading, DS.Spacing.lg)
                fila(.nombre, A.resumenNombre, Logica.nombreLimpio(draft.name))
                Divider().padding(.leading, DS.Spacing.lg)
                filaLogo
                if estado.tieneCuentas {
                    Divider().padding(.leading, DS.Spacing.lg)
                    fila(.cuenta, A.resumenCuenta, valorCuenta)
                }
                Divider().padding(.leading, DS.Spacing.lg)
                fila(.monto, A.resumenMonto, estado.monto.map(dinero) ?? "—")
                Divider().padding(.leading, DS.Spacing.lg)
                fila(.frecuencia, A.resumenFrecuencia, Flujo.frequencyTitle(draft.frequency))
                Divider().padding(.leading, DS.Spacing.lg)
                fila(.dia, A.resumenCuando, valorCuando)
                Divider().padding(.leading, DS.Spacing.lg)
                fila(.aviso, A.resumenAviso, valorAviso)
                if estado.tieneGrupos {
                    Divider().padding(.leading, DS.Spacing.lg)
                    fila(.compartido, A.resumenCompartido, valorCompartido)
                    if estado.reparto.grupoZona != nil {
                        Divider().padding(.leading, DS.Spacing.lg)
                        fila(.reparto, A.resumenDivision, valorDivision)
                    }
                }
            }
            AsistenteTarjeta {
                if conNota {
                    fila(.algoMas, A.resumenNota, Logica.nombreLimpio(estado.extras.note))
                }
                if conEtiquetas {
                    if conNota { Divider().padding(.leading, DS.Spacing.lg) }
                    fila(.algoMas, A.resumenEtiquetas, valorEtiquetas)
                }
                if let fin = estado.extras.endDate, draft.frequency.isRecurring {
                    if conNota || conEtiquetas { Divider().padding(.leading, DS.Spacing.lg) }
                    fila(.algoMas, A.resumenTermina, ScheduledPaymentDateText.dayMonthLong(fin))
                }
                if conNota || conEtiquetas || (estado.extras.endDate != nil && draft.frequency.isRecurring) {
                    Divider().padding(.leading, DS.Spacing.lg)
                }
                fila(.algoMas, A.resumenEstado, estado.extras.isActive ? L10n.Scheduled.Editor.active : A.pausado)
            }
        }
    }

    /// «Logo», opcional y con el que propone el nombre ya puesto: abre el mismo selector que el formulario (banco de
    /// logos, «Automático», «Ninguno» y logo propio). No es un paso: solo se cambia desde aquí.
    private var filaLogo: some View {
        AsistenteResumenFila(
            etiqueta: L10n.Scheduled.logoTitle,
            valor: MerchantLogoRowValue.text(brandLogoID: estado.extras.brandLogoID,
                                             hasCustomPhoto: estado.extras.customLogoData != nil,
                                             paymentName: Logica.nombreLimpio(draft.name)),
            id: "asistente_pago_resumen_logo"
        ) {
            muestraLogo = true
        }
        .sheet(isPresented: $muestraLogo) {
            MerchantLogoPickerSheet(brandLogoID: $estado.extras.brandLogoID,
                                    customLogoData: $estado.extras.customLogoData,
                                    paymentName: Logica.nombreLimpio(draft.name))
        }
    }

    private var conNota: Bool { !Logica.nombreLimpio(estado.extras.note).isEmpty }
    private var conEtiquetas: Bool { estado.reparto.grupoZona == nil && !estado.extras.tagIDs.isEmpty }

    /// «Visa · USD»: la tarjeta (no el nombre de su línea, que ya lleva la divisa) y la moneda en que se guarda.
    private var valorCuenta: String {
        guard let cuenta = cuentaPorDefectoActual else { return "—" }
        let tarjeta = AsistentePasoCuenta.tarjetas(cuentas)
            .first { $0.members.contains { $0.persistentModelID == cuenta.persistentModelID } }
        return "\(tarjeta?.head.name ?? cuenta.name) · \(cuenta.currencyCode)"
    }

    /// «No, es solo mío» o el nombre del grupo.
    private var valorCompartido: String {
        guard let zona = estado.reparto.grupoZona else { return A.soloMio }
        return grupos.first { $0.cloudKitZoneID == zona }?.name ?? "—"
    }

    /// «Entre 2 · Partes iguales · Tu parte S/ 60.00».
    private var valorDivision: String {
        guard estado.reparto.listo else { return NSLocalizedString("common.select", comment: "") }
        let parte = appPreferences.currency(estado.reparto.miParte, currencyCode: estado.reparto.moneda,
                                            isEstimate: draft.isVariableAmount)
        return L10n.Scheduled.GroupExpense.splitSummary(estado.reparto.participantes.count,
                                                        estado.reparto.tipo.shortName, parte)
    }

    private var valorEtiquetas: String {
        etiquetas.filter { estado.extras.tagIDs.contains($0.persistentModelID) }.map(\.name)
            .formatted(.list(type: .and).locale(AppLocale.current))
    }

    /// La cuenta con la que se guardará: la elegida en «¿De qué cuenta sale?» o la última usada (de la moneda del gasto,
    /// si es compartido).
    private var cuentaPorDefectoActual: Account? {
        let moneda = estado.reparto.grupoZona == nil ? nil : estado.reparto.moneda
        if let id = estado.extras.accountID, let elegida = cuentas.first(where: { $0.persistentModelID == id }),
           moneda == nil || elegida.currencyCode == moneda {
            return elegida
        }
        guard let moneda else { return cuentaPorDefecto }
        if cuentaPorDefecto?.currencyCode == moneda { return cuentaPorDefecto }
        return cuentas.first { $0.currencyCode == moneda }
    }

    private func fila(_ destino: Logica.Paso, _ etiqueta: String, _ valor: String) -> some View {
        AsistenteResumenFila(etiqueta: etiqueta, valor: valor, id: "asistente_pago_resumen_\(destino.rawValue)") {
            estado.navegador.cambiar(destino, desde: .resumen)
        }
    }

    private var valorTipo: String {
        let nombre = draft.kind.map { Flujo.kindTitle($0) } ?? subcategoriaElegida?.name ?? "—"
        return draft.isSubscription ? "\(nombre) · \(L10n.Scheduled.Category.subscription)" : nombre
    }

    private var valorCuando: String {
        switch draft.frequency {
        case .monthly: return A.elDia(draft.dayOfMonth)
        case .weekly:
            return Calendar.current.standaloneWeekdaySymbols[draft.weekday - 1].capitalized(with: AppLocale.current)
        case .yearly, .once: return ScheduledPaymentDateText.dayMonthLong(draft.date)
        }
    }

    private var valorAviso: String {
        switch draft.reminder ?? Logica.Aviso.none {
        case .threeDaysBefore: return T.reminderThreeDays
        case .oneDayBefore: return T.reminderOneDay
        case .sameDay: return T.reminderSameDay
        case .none: return A.sinAviso
        }
    }

    private var subcategoriaElegida: Subcategory? {
        if let tipo = draft.kind { return subcategoriasPorTipo[tipo] }
        guard let id = draft.subcategoryID else { return nil }
        return otra?.persistentModelID == id ? otra : modelContext.model(for: id) as? Subcategory
    }

    private var aspecto: (icon: String, color: Color) {
        (draft.kind?.seedIcon ?? subcategoriaElegida?.iconName ?? "calendar.badge.clock", color(de: subcategoriaElegida))
    }

    private func color(de subcategoria: Subcategory?) -> Color {
        if let hex = subcategoria?.category?.colorHex { return Color(hex: hex) }
        return theme.accent
    }

    /// La fecha del primer pago con lo elegido (la misma cuenta que el formulario).
    private var primerPago: Date? {
        TutorialPlanningMath.paymentFirstDue(
            frequency: draft.frequency, dayOfMonth: draft.dayOfMonth, weekday: draft.weekday, date: draft.date)
    }

    /// «≈ S/ 80.00 cada mes, el día 1. Primer pago: 1 de diciembre.» (la línea del formulario).
    private var frase: String? {
        guard let monto = estado.monto, let primer = primerPago else { return nil }
        let texto = appPreferences.currency(monto, currencyCode: monedaVisible, forceFullPrecision: true,
                                            isEstimate: draft.isVariableAmount)
        return TutorialPlanningMath.paymentSummary(
            amountText: texto, frequency: draft.frequency, dayOfMonth: draft.dayOfMonth, date: draft.date, due: primer)
    }

    private var montoDeLaTarjeta: Double? {
        estado.compartido == nil ? estado.monto : estado.reparto.miParte
    }

    /// La moneda en que se escribe y se enseña el monto: la del gasto compartido, o la de la cuenta elegida (la misma
    /// con que se guarda).
    private var monedaVisible: String {
        Logica.monedaDelMonto(cuenta: cuentaPorDefectoActual?.currencyCode,
                              reparto: estado.reparto.grupoZona == nil ? nil : estado.reparto.moneda,
                              porDefecto: appPreferences.defaultCurrencyCode.rawValue)
    }

    private func dinero(_ valor: Double) -> String {
        appPreferences.currency(valor, currencyCode: monedaVisible, forceFullPrecision: true,
                                isEstimate: draft.isVariableAmount)
    }

    // MARK: - Avance

    private func cargar() {
        guard !didLoad else { return }
        didLoad = true
        let viewModel = ScheduledPaymentEditorViewModel()
        viewModel.setContext(modelContext, deletionService: EntityDeletionService.shared)
        let cuenta = viewModel.lastUsedAccount() ?? viewModel.activeAccounts.first
        cuentaNombre = cuenta?.name ?? ""
        cuentaPorDefecto = cuenta
        cuentas = viewModel.activeAccounts
        // «¿De qué cuenta sale?» llega con la que propone el formulario; sin cuentas, no se pregunta.
        estado.tieneCuentas = !cuentas.isEmpty
        if estado.extras.accountID == nil { estado.extras.accountID = cuenta?.persistentModelID }
        etiquetas = viewModel.activeTags
        subcategoriasPorTipo = Flujo.kindSubcategories(in: modelContext)
        subcategoriaPrestamo = AsistentePrestamoCreador.subcategoriaDePrestamos(in: modelContext)
        cargarGrupos()
    }

    /// Los grupos activos: ni archivados ni ocultos para todos, y en los que sigues como miembro activo; con cuántos
    /// miembros activos tiene cada uno. Sin ninguno, no se pregunta si es compartido.
    private func cargarGrupos() {
        let descriptor = FetchDescriptor<SplitGroup>(
            predicate: #Predicate { !$0.isArchived && !$0.isHiddenForAll }, sortBy: [SortDescriptor(\.name)])
        do {
            grupos = try modelContext.fetch(descriptor)
                .filter { AsistenteRepartoPuente.soyMiembroActivo(de: $0, in: modelContext) }
            var conteo: [String: Int] = [:]
            for grupo in grupos {
                conteo[grupo.cloudKitZoneID] = AsistenteRepartoPuente.miembros(de: grupo, in: modelContext)
                    .filter(\.isActive).count
            }
            miembrosPorZona = conteo
        } catch {
            #if DEBUG
            print("AsistentePagoPlanificadoView: Error fetching groups: \(error)")
            #endif
            grupos = []
        }
        estado.tieneGrupos = !grupos.isEmpty
        // Un grupo elegido que dejó de estar disponible no se guarda.
        if let zona = estado.reparto.grupoZona, !grupos.contains(where: { $0.cloudKitZoneID == zona }) {
            estado.reparto = AsistentePagoPlanificadoReparto()
        }
    }

    private func elegir(_ tipo: Logica.Tipo) {
        guard let subcategoria = subcategoriasPorTipo[tipo] else { return }
        otra = nil
        estado.esPrestamo = false
        estado.draft.kind = tipo
        estado.draft.subcategoryID = subcategoria.persistentModelID
        estado.draft.isVariableAmount = tipo.isVariableAmount
        estado.draft.isSubscription = tipo.isSubscription
    }

    /// «Préstamo del banco»: mensual, de monto fijo y no es suscripción; con «Préstamos y créditos» si la hay.
    private func elegirPrestamo() {
        otra = nil
        estado.esPrestamo = true
        // Un préstamo no es compartido: lo elegido antes en «¿Es un gasto compartido?» no se guarda ni cambia la moneda.
        estado.reparto = AsistentePagoPlanificadoReparto()
        estado.draft.kind = nil
        estado.draft.subcategoryID = subcategoriaPrestamo?.persistentModelID
        estado.draft.isVariableAmount = false
        estado.draft.isSubscription = false
        estado.draft.frequency = .monthly
    }

    private func abrirOtra() {
        otraAlAbrir = otra?.persistentModelID
        muestraOtra = true
    }

    /// Al cerrarse la hoja de «Otra subcategoría»: la elegida queda marcada. Cerrarla sin elegir otra no toca nada.
    private func aplicarOtra() {
        guard let elegida = otra, elegida.persistentModelID != otraAlAbrir else { return }
        estado.esPrestamo = false
        estado.draft.kind = nil
        estado.draft.subcategoryID = elegida.persistentModelID
        estado.draft.isVariableAmount = false
    }

    /// El nombre propuesto sigue al tipo hasta que la persona escribe el suyo.
    private var nombrePropuesto: String {
        if estado.esPrestamo { return Pr.nombrePropuesto }
        if let tipo = draft.kind { return Flujo.prefilledName(tipo) }
        return subcategoriaElegida?.name ?? ""
    }

    private func alEntrar(en paso: Logica.Paso) {
        nombreEnfocado = false
        montoEnfocado = false
        // La parte propia sigue al monto de ahora (se puede volver atrás a cambiarlo).
        if paso == .reparto || paso == .resumen, estado.reparto.grupoZona != nil {
            estado.reparto = AsistenteRepartoPuente.recalcular(estado.reparto, grupos: grupos, monto: estado.monto,
                                                               in: modelContext)
        }
        if paso == .prestamoPagadas { estado.prestamo.proponerPagadas() }
        if paso == .nombre, !estado.nombreEditado || Logica.nombreLimpio(draft.name).isEmpty {
            estado.draft.name = nombrePropuesto
            estado.nombreEditado = false
        }
    }

    private func filtrarMonto(_ texto: String) {
        // Con la coma de miles el cursor quedaba un espacio atrás: se recoloca con lo mismo detrás.
        guard let reformateado = AmountInputHelper.reformatKeepingCaret(texto, selection: montoSeleccion) else { return }
        estado.montoTexto = reformateado.text
    }

    private func seguir() {
        guard estado.puedeSeguir else { return }
        if paso == .resumen {
            crear()
        } else {
            estado.navegador.avanzar(en: estado.pasos)
        }
    }

    /// Guarda con el ViewModel del formulario (`AsistentePagoPlanificadoCreador`, con lo compartido y «¿Algo más?») y
    /// apunta lo mismo que el formulario: el primer pago de Primeros pasos y el aviso «Primer pago: …». Con aviso
    /// elegido, la hoja del permiso de notificaciones, como el formulario al guardar un pago nuevo.
    private func crear() {
        guard !creando, let valor = estado.monto else { return }
        if estado.esPrestamo {
            crearPrestamo()
            return
        }
        creando = true
        var borrador = estado.draft
        borrador.name = Logica.nombreLimpio(borrador.name)
        borrador.amount = valor
        if estado.reparto.grupoZona != nil {
            estado.reparto = AsistenteRepartoPuente.recalcular(estado.reparto, grupos: grupos, monto: valor,
                                                               in: modelContext)
        }
        let pago: ScheduledPayment
        do {
            pago = try AsistentePagoPlanificadoCreador.crear(
                borrador, monto: valor, compartido: estado.compartido, miParte: estado.reparto.miParte,
                extras: estado.extras, defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue,
                in: modelContext)
        } catch {
            #if DEBUG
            print("AsistentePagoPlanificadoView: Error: creating the payment: \(error)")
            #endif
            creando = false
            fallo = true
            return
        }
        DS.Haptic.success()
        alGuardar(pago.id)
        ScheduledPaymentEditorView.noteCreated(name: borrador.name, paymentID: pago.id, in: modelContext)
        guard (borrador.reminder ?? Logica.Aviso.none).wantsReminder else {
            estado.navegador.terminar()
            return
        }
        Task { @MainActor in
            if await NotificationPrimerMoments.claim(.scheduledPayment) {
                muestraPermiso = true
            } else {
                estado.navegador.terminar()
            }
        }
    }
}

extension AsistentePagoPlanificadoView {
    /// El préstamo, por `AsistentePrestamoCreador`: el pago mensual con sus datos y, si se pidió, el ingreso del
    /// desembolso. Lo demás, como un pago del asistente: el aviso «Primer pago: …», el paso de Primeros pasos y la hoja del
    /// permiso de notificaciones (el préstamo lleva aviso).
    fileprivate func crearPrestamo() {
        guard let datos = estado.prestamoDatos else { return }
        creando = true
        let nombre = Logica.nombreLimpio(estado.draft.name)
        let pago: ScheduledPayment
        do {
            pago = try AsistentePrestamoCreador.crear(
                nombre: nombre, datos: datos, borrador: estado.prestamo, cuentaID: estado.extras.accountID,
                subcategoriaID: estado.draft.subcategoryID, extras: estado.extras,
                defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue, in: modelContext)
        } catch {
            #if DEBUG
            print("AsistentePagoPlanificadoView: Error: creating the loan: \(error)")
            #endif
            creando = false
            fallo = true
            return
        }
        DS.Haptic.success()
        alGuardar(pago.id)
        ScheduledPaymentEditorView.noteCreated(name: nombre, paymentID: pago.id, in: modelContext)
        Task { @MainActor in
            if await NotificationPrimerMoments.claim(.scheduledPayment) {
                muestraPermiso = true
            } else {
                estado.navegador.terminar()
            }
        }
    }
}

/// La hoja de «Otra subcategoría», el error al guardar y la hoja del permiso de notificaciones. En su propio modificador
/// para no alargar el `body` (`swiftui-ds.md`, el compilador del CI).
private struct AsistentePagoPresentaciones: ViewModifier {
    @Binding var muestraOtra: Bool
    @Binding var otra: Subcategory?
    let alCerrarOtra: () -> Void
    @Binding var fallo: Bool
    @Binding var muestraPermiso: Bool
    let alCerrarPermiso: () -> Void

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $muestraOtra, onDismiss: alCerrarOtra) {
                SubcategorySelectorSheet(selectedSubcategory: $otra, transactionType: .expense)
            }
            .alert(L10n.Common.error, isPresented: $fallo) {
                Button(L10n.Common.understood, role: .cancel) {}
            } message: {
                Text(L10n.Common.saveError)
            }
            .notificationPrimerSheet(isPresented: $muestraPermiso, context: .scheduledPayment, onDismiss: alCerrarPermiso)
    }
}
