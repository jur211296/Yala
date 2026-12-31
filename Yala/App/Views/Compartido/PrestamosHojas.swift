//
//  PrestamosHojas.swift
//  Yala
//
//  Las hojas de los préstamos con personas (2.4, A1): alta de «Le presté» / «Me prestó», el abono, la fecha para
//  devolver y la imagen para recordarle. Guardan con un cierre que lanza: si falla, la hoja se queda abierta con el
//  error y lo que se escribió.
//

import SwiftUI

// MARK: - Alta

struct PrestamoAltaSheet: View {
    let persona: String
    let sentido: PrestamosLogic.Sentido
    let divisa: String
    let onGuardar: (_ monto: Double, _ cuenta: Account?, _ fecha: Date, _ fechaAcordada: Date?, _ recordarme: Bool,
                    _ nota: String?) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var montoTexto = ""
    @State private var cuenta: Account?
    @State private var fecha = Date.now
    @State private var conFechaAcordada = false
    @State private var fechaAcordada = Calendar.current.date(byAdding: .day, value: 14, to: .now) ?? .now
    @State private var recordarme = true
    @State private var nota = ""
    @State private var eligeCuenta = false
    @State private var error: String?
    @FocusState private var montoEnFoco: Bool

    private var monto: Double? { PrestamoMonto.leer(montoTexto) }

    var body: some View {
        NavigationStack {
            Form {
                YalaFormSection(PrestamosTexto.cuanto) {
                    TextField(PrestamosTexto.cuanto, text: $montoTexto, prompt: Text(verbatim: "0.00"))
                        .amountKeyboard()
                        .focused($montoEnFoco)
                        .font(DS.Typography.title2)
                        .accessibilityIdentifier("prestamo_alta_monto")
                }
                YalaFormSection {
                    PrestamoCuentaFila(titulo: sentido == .lePreste ? PrestamosTexto.desde : PrestamosTexto.entraA,
                                       cuenta: cuenta) { eligeCuenta = true }
                    DatePicker(PrestamosTexto.fecha, selection: $fecha, displayedComponents: [.date])
                }
                YalaFormSection {
                    Toggle(PrestamosTexto.paraCuando, isOn: $conFechaAcordada.animation())
                        .accessibilityIdentifier("prestamo_alta_para_cuando")
                    if conFechaAcordada {
                        DatePicker(PrestamosTexto.paraCuando, selection: $fechaAcordada, in: fecha...,
                                   displayedComponents: [.date])
                            .labelsHidden()
                        if sentido == .lePreste {
                            Toggle(PrestamosTexto.recordarme, isOn: $recordarme)
                                .accessibilityIdentifier("prestamo_alta_recordarme")
                        }
                    }
                } footer: {
                    Text(PrestamosTexto.opcional)
                }
                YalaFormSection {
                    TextField(PrestamosTexto.nota, text: $nota)
                        .accessibilityIdentifier("prestamo_alta_nota")
                } footer: {
                    Text(PrestamosTexto.explicaAlta(sentido, persona: persona))
                }
                if let error {
                    YalaFormSection { Text(error).foregroundStyle(DS.Semantic.errorForeground) }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(PrestamosTexto.tituloAlta(sentido, persona: persona))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    YalaToolbarTextButton(L10n.Action.cancel) { dismiss() }
                }
            }
            .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) {
                YalaPrimaryButton(PrestamosTexto.guardarPrestamo, isDisabled: monto == nil) { guardar() }
                    .accessibilityIdentifier("prestamo_alta_guardar")
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.bottom, DS.Spacing.sm)
            }
            .sheet(isPresented: $eligeCuenta) {
                AccountSelectorSheet(selectedAccount: $cuenta, title: PrestamosTexto.elegirCuenta, currencyFilter: divisa)
            }
            .yalaScreenBackground(.subtle)
        }
        .onAppear { montoEnFoco = true }
    }

    private func guardar() {
        guard let monto else { return }
        let limpia = nota.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try onGuardar(monto, cuenta, fecha, conFechaAcordada ? fechaAcordada : nil,
                          conFechaAcordada && recordarme, limpia.isEmpty ? nil : limpia)
            DS.Haptic.success()
            dismiss()
        } catch {
            DS.Haptic.error()
            self.error = PrestamosTexto.errorGuardar
        }
    }
}

// MARK: - Abono

struct PrestamoAbonoSheet: View {
    let persona: String
    let prestamo: PrestamosLogic.Prestamo
    let onApuntar: (_ monto: Double, _ cuenta: Account?, _ fecha: Date) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var todo = true
    @State private var parteTexto = ""
    @State private var cuenta: Account?
    @State private var fecha = Date.now
    @State private var eligeCuenta = false
    @State private var error: String?

    private var deEl: Bool { prestamo.sentido == .lePreste }
    private var montoCentimos: Int? {
        if todo { return prestamo.pendienteCentimos }
        guard let parte = PrestamoMonto.leer(parteTexto) else { return nil }
        let centimos = PrestamosLogic.centimos(parte)
        return centimos <= prestamo.pendienteCentimos ? centimos : nil
    }

    var body: some View {
        NavigationStack {
            Form {
                YalaFormSection {
                    Text(PrestamosTexto.debe(
                        deEl: deEl, pendiente: dinero(prestamo.pendienteCentimos), total: dinero(prestamo.montoCentimos)))
                        .font(DS.Typography.subheadline)
                    Picker(PrestamosTexto.registrarAbono, selection: $todo) {
                        Text(PrestamosTexto.todo(dinero(prestamo.pendienteCentimos))).tag(true)
                        Text(PrestamosTexto.unaParte).tag(false)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel(PrestamosTexto.registrarAbono)
                    .accessibilityIdentifier("prestamo_abono_alcance")
                    if !todo {
                        TextField(PrestamosTexto.unaParte, text: $parteTexto, prompt: Text(verbatim: "0.00"))
                            .amountKeyboard()
                            .accessibilityIdentifier("prestamo_abono_monto")
                    }
                }
                YalaFormSection {
                    PrestamoCuentaFila(titulo: deEl ? PrestamosTexto.entraA : PrestamosTexto.saleDe, cuenta: cuenta) {
                        eligeCuenta = true
                    }
                    DatePicker(PrestamosTexto.fecha, selection: $fecha, in: prestamo.fecha..., displayedComponents: [.date])
                }
                if let centimos = montoCentimos {
                    YalaFormSection {
                        Text(PrestamosTexto.despues(dinero(prestamo.pendienteCentimos - centimos)))
                            .font(DS.Typography.subheadline)
                            .accessibilityIdentifier("prestamo_abono_despues")
                        PrestamoBarra(fraccion: Double(prestamo.abonadoCentimos + centimos)
                                      / Double(max(1, prestamo.montoCentimos)))
                    } footer: {
                        if let cuenta { Text(PrestamosTexto.explicaAbono(deEl: deEl, cuenta: cuenta.name)) }
                    }
                }
                if let error {
                    YalaFormSection { Text(error).foregroundStyle(DS.Semantic.errorForeground) }
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(PrestamosTexto.tituloAbono(deEl: deEl, persona: persona))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    YalaToolbarTextButton(L10n.Action.cancel) { dismiss() }
                }
            }
            .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) {
                YalaPrimaryButton(PrestamosTexto.apuntarAbono, isDisabled: (montoCentimos ?? 0) <= 0) { apuntar() }
                    .accessibilityIdentifier("prestamo_abono_apuntar")
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.bottom, DS.Spacing.sm)
            }
            .sheet(isPresented: $eligeCuenta) {
                AccountSelectorSheet(selectedAccount: $cuenta, title: PrestamosTexto.elegirCuenta,
                                     currencyFilter: prestamo.divisa)
            }
            .yalaScreenBackground(.subtle)
        }
    }

    private func dinero(_ centimos: Int) -> String { PrestamosFichaDatos.dinero(centimos, prestamo.divisa) }

    private func apuntar() {
        guard let centimos = montoCentimos, centimos > 0 else { return }
        do {
            try onApuntar(PrestamosLogic.monto(centimos), cuenta, fecha)
            DS.Haptic.success()
            dismiss()
        } catch {
            DS.Haptic.error()
            self.error = PrestamosTexto.errorAbono(persona)
        }
    }
}

// MARK: - Fecha para devolver («Mover fecha»)

struct PrestamoFechaSheet: View {
    let prestamo: PrestamosLogic.Prestamo
    let onGuardar: (_ fecha: Date?, _ recordarme: Bool) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var conFecha: Bool
    @State private var fecha: Date
    @State private var recordarme: Bool
    @State private var error: String?
    @State private var detent: PresentationDetent = .medium

    init(prestamo: PrestamosLogic.Prestamo, onGuardar: @escaping (Date?, Bool) throws -> Void) {
        self.prestamo = prestamo
        self.onGuardar = onGuardar
        _conFecha = State(initialValue: prestamo.fechaAcordada != nil)
        _fecha = State(initialValue: prestamo.fechaAcordada
            ?? Calendar.current.date(byAdding: .day, value: 14, to: .now) ?? .now)
        _recordarme = State(initialValue: prestamo.fechaAcordada == nil || prestamo.recordarme)
    }

    var body: some View {
        NavigationStack {
            Form {
                Toggle(PrestamosTexto.paraCuando, isOn: $conFecha.animation())
                if conFecha {
                    DatePicker(PrestamosTexto.fechaParaDevolver, selection: $fecha, displayedComponents: [.date])
                    Toggle(PrestamosTexto.recordarme, isOn: $recordarme)
                }
                if let error { Text(error).foregroundStyle(DS.Semantic.errorForeground) }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle(PrestamosTexto.fechaParaDevolver)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    YalaToolbarTextButton(L10n.Action.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    YalaSaveButton { guardar() }
                        .accessibilityIdentifier("prestamo_fecha_guardar")
                }
            }
            .yalaScreenBackground(detent == .large ? .subtle : .transparent)
        }
        .yalaSheetDetents([.medium, .large], selection: $detent)
    }

    private func guardar() {
        do {
            try onGuardar(conFecha ? fecha : nil, conFecha && recordarme)
            DS.Haptic.success()
            dismiss()
        } catch {
            DS.Haptic.error()
            self.error = PrestamosTexto.errorGuardar
        }
    }
}

// MARK: - Imagen para recordarle

/// La tarjeta que se manda por WhatsApp. Habla en tercera persona con el nombre de quien envía (nunca «Yo»): la lee la
/// otra persona.
struct PrestamoImagenTarjeta: View {
    let quienPresto: String
    let prestamo: PrestamosLogic.Prestamo

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text(PrestamosTexto.imagenTitulo(quien: quienPresto, monto: dinero(prestamo.montoCentimos)))
                .font(DS.Typography.title2.weight(.bold))
            Text([PrestamosFichaDatos.fechaCorta(prestamo.fecha), prestamo.nota].compactMap { $0 }.joined(separator: " · "))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
            Text(PrestamosTexto.imagenFaltan(dinero(prestamo.pendienteCentimos)))
                .font(DS.Typography.title3.weight(.semibold))
            PrestamoBarra(fraccion: prestamo.fraccionAbonada)
            ForEach(prestamo.abonos, id: \.pagoID) { abono in
                Text(PrestamosTexto.imagenAbonaste(dinero(abono.centimos), fecha: PrestamosFichaDatos.fechaCorta(abono.fecha)))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(DS.Spacing.xl)
        .frame(width: 340, alignment: .leading)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }

    private func dinero(_ centimos: Int) -> String { PrestamosFichaDatos.dinero(centimos, prestamo.divisa, paraMandar: true) }
}

struct PrestamoImagenSheet: View {
    let quienPresto: String
    let prestamo: PrestamosLogic.Prestamo

    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var displayScale
    @State private var imagen: Image?

    var body: some View {
        NavigationStack {
            VStack(spacing: DS.Spacing.lg) {
                PrestamoImagenTarjeta(quienPresto: quienPresto, prestamo: prestamo)
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
                    .shadow(radius: 4)
                    .accessibilityIdentifier("prestamo_imagen_tarjeta")
                if let imagen {
                    ShareLink(item: imagen, preview: SharePreview(PrestamosTexto.recordarle, image: imagen)) {
                        Label(PrestamosTexto.compartirImagen, systemImage: "square.and.arrow.up")
                            .font(DS.Typography.subheadlineEmphasized)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("prestamo_imagen_compartir")
                }
            }
            .padding(DS.Spacing.lg)
            .navigationTitle(PrestamosTexto.recordarle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    YalaToolbarTextButton(L10n.Action.cancel) { dismiss() }
                }
            }
            .yalaScreenBackground(.subtle)
        }
        .onAppear { renderizar() }
    }

    private func renderizar() {
        let renderer = ImageRenderer(content: PrestamoImagenTarjeta(quienPresto: quienPresto, prestamo: prestamo))
        renderer.scale = displayScale
        if let uiImage = renderer.uiImage { imagen = Image(uiImage: uiImage) }
    }
}

// MARK: - Piezas

/// «Desde» / «Entra a» con la cuenta elegida.
struct PrestamoCuentaFila: View {
    let titulo: String
    let cuenta: Account?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            AdaptiveRowStack {
                Text(titulo).foregroundStyle(.primary)
            } trailing: {
                Text(cuenta?.name ?? PrestamosTexto.elegirCuenta).foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("prestamo_cuenta")
    }
}

/// Lee un monto tecleado («1.234,50», «1,234.50» o «500»): `nil` si no es un número positivo.
enum PrestamoMonto {
    static func leer(_ texto: String) -> Double? {
        var limpio = texto.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: " ", with: "")
        if let coma = limpio.lastIndex(of: ","), let punto = limpio.lastIndex(of: ".") {
            // El separador que va último es el decimal; el otro, de miles.
            if coma > punto {
                limpio = limpio.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
            } else {
                limpio = limpio.replacingOccurrences(of: ",", with: "")
            }
        } else {
            limpio = limpio.replacingOccurrences(of: ",", with: ".")
        }
        guard let valor = Double(limpio), valor.isFinite, valor > 0 else { return nil }
        return (valor * 100).rounded() / 100
    }
}

// MARK: - Despacho

/// Abre la hoja pedida y guarda con `GroupExpenseService`. Lanza si el guardado falla: la hoja se queda con su error.
struct PrestamosHojaRouter: View {
    let hoja: PrestamosFichaHoja
    let ficha: PrestamosFichaModelo
    let onGuardado: () -> Void

    var body: some View {
        switch hoja {
        case .alta(_, let sentido):
            PrestamoAltaSheet(persona: ficha.persona, sentido: sentido, divisa: ficha.divisa) {
                monto, cuenta, fecha, acordada, recordarme, nota in
                try crear(sentido, monto: monto, cuenta: cuenta, fecha: fecha, acordada: acordada,
                          recordarme: recordarme, nota: nota)
            }
            .yalaSheetDetents([.large])
            .presentationDragIndicator(.visible)
        case .abono(_, let prestamo):
            PrestamoAbonoSheet(persona: ficha.persona, prestamo: prestamo) { monto, cuenta, fecha in
                try abonar(prestamo, monto: monto, cuenta: cuenta, fecha: fecha)
            }
            .yalaSheetDetents([.large])
            .presentationDragIndicator(.visible)
        case .fecha(_, let prestamo):
            PrestamoFechaSheet(prestamo: prestamo) { fecha, recordarme in
                guard let settlement = ficha.settlement(prestamo.id) else { throw PrestamosHojaError.sinPrestamo }
                try GroupExpenseService.shared.updateLoanDueDate(settlement, dueDate: fecha, remindMe: recordarme)
                guardado()
            }
        case .imagen(_, let prestamo):
            PrestamoImagenSheet(quienPresto: ficha.miNombre, prestamo: prestamo)
                .yalaSheetDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private func crear(_ sentido: PrestamosLogic.Sentido, monto: Double, cuenta: Account?, fecha: Date,
                       acordada: Date?, recordarme: Bool, nota: String?) throws {
        guard let persona = ficha.personMemberID else { throw PrestamosHojaError.sinPersona }
        let settlement = try GroupExpenseService.shared.createLoan(
            in: ficha.group, sentido: sentido, personMemberID: persona, amount: monto,
            currencyCode: ficha.divisa, note: nota, date: fecha, dueDate: acordada, remindMe: recordarme,
            account: cuenta)
        GroupExpenseService.shared.registerIncomingLoanMoney(settlement, in: cuenta)
        guardado()
    }

    /// Un abono es un pago normal en sentido contrario al préstamo (`PrestamosLogic`, reparto del más viejo al más nuevo).
    private func abonar(_ prestamo: PrestamosLogic.Prestamo, monto: Double, cuenta: Account?, fecha: Date) throws {
        guard let persona = ficha.personMemberID, let me = ficha.viewModel.currentMemberID else {
            throw PrestamosHojaError.sinPersona
        }
        let deEl = prestamo.sentido == .lePreste
        let settlement = try GroupExpenseService.shared.createSettlement(
            in: ficha.group, fromMemberID: deEl ? persona : me, toMemberID: deEl ? me : persona, amount: monto,
            currencyCode: prestamo.divisa, note: nil, date: fecha, accountForCurrentUser: cuenta, confirmed: true)
        GroupExpenseService.shared.registerIncomingLoanMoney(settlement, in: cuenta)
        guardado()
    }

    /// Recarga la ficha y, con los préstamos ya al día, reprograma sus avisos (un abono total retira el suyo).
    private func guardado() {
        onGuardado()
        GroupSettlementReminderService.shared.sincronizarPrestamos(
            ficha.prestamos, persona: ficha.persona, grupoID: ficha.group.id)
    }
}

enum PrestamosHojaError: Error {
    case sinPersona
    case sinPrestamo
}
