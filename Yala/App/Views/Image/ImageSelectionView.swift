//
//  ImageSelectionView.swift
//  Yala
//
//  El registro por imagen (propuesta C, elegida por Jürgen el 2026-10-04): una hoja a media altura que elige la foto,
//  la lee con la foto a la vista y enseña lo leído como la fila del registro para guardarlo ahí mismo. Es el gemelo de
//  la hoja de voz (`VoiceRecordingView`) y reusa su fila (`VoiceDraftReviewCard`).
//
//  Cuatro fases en la misma hoja, sin presentaciones encadenadas ni alerts:
//  1. **Elegir** — Cámara · Fotos · Archivo (imagen o PDF). En la práctica guiada, también los recibos de ejemplo.
//  2. **Leyendo** — la foto con una línea que la recorre, el paso y Cancelar. Sin cuenta atrás.
//  3. **Lo leído** — una `VoiceDraftReviewCard` por borrador. «Guardar» los aprueba por el camino de la Bandeja
//     (`DraftService.approveDraft`); cerrar sin guardar los deja en la Bandeja. Las fotos que no se pudieron leer se
//     avisan aparte y se reintentan sin perder lo leído.
//  4. **Fallo** — qué pasó en lenguaje de usuario y una salida (`ImageEntryFailure`).
//
//  Un PDF se lee página a página, cada una como una foto más (hasta 10 por vez, `PDFPageImport`); si tiene contraseña,
//  la hoja la pide antes de leer (fase **Contraseña**) y la olvida en cuanto la usa.
//

import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ImageSelectionView: View {
    @Environment(\.dismiss) private var dismiss
    /// Soltar archivos sobre la ventana solo existe donde hay varias ventanas (iPad, iPhone Duo abierto).
    @Environment(\.supportsMultipleWindows) private var supportsMultipleWindows
    @Environment(\.modelContext) private var modelContext
    @Environment(SceneNavigation.self) private var navigation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.usesLargeSheets) private var usesLargeSheets
    @Environment(\.yalaTheme) private var theme
    @Environment(ImageVisionService.self) private var imageVisionService
    @Environment(CurrencyConverter.self) private var currencyConverter
    @Environment(AppPreferences.self) private var appPreferences

    @State private var networkMonitor = NetworkMonitor.shared

    @State private var phase: Phase = .choose
    /// Todas las fotos de esta vez, para las miniaturas de «Lo leído».
    @State private var images: [UIImage] = []
    /// Las que se están leyendo ahora (todas, o solo las que fallaron al reintentar).
    @State private var readingImages: [UIImage] = []
    @State private var readingIndex = 0
    @State private var failedImages: [UIImage] = []
    /// Por qué no se leyó cada una de `failedImages`, en el mismo orden: decide si el aviso ofrece reintentar o Yala Pro.
    @State private var failedReasons: [ImageEntryFailure] = []
    /// Las fotos que son páginas de un PDF: una sin movimientos (portada, condiciones) no se avisa como fallo.
    @State private var documentPages: Set<ObjectIdentifier> = []
    /// De qué PDF es cada página: sus páginas heredan la moneda que escribe una de ellas (card YAL-85).
    @State private var pageDocuments: [ObjectIdentifier: Int] = [:]
    /// Páginas de PDF que no entraron por el tope de la tanda; se avisan en lo leído.
    @State private var pagesLeftOut = 0
    /// Fotos compartidas de una vez que no entraron por el tope de la tanda (`SharedImageBatch`); se avisan en lo leído.
    @State private var sharedPhotosLeftOut = 0
    /// Los ficheros de Archivo (o el PDF soltado) mientras se abren; se detiene en un PDF con contraseña.
    @State private var fileBatch: ImageFileBatch?
    /// Archivos soltados que no entraron por el tope de la tanda, cuando la tanda trae un PDF y va por `openFiles`
    /// (UX 2.2 · L15-12): el aviso de los que no entraron sale igual que en una tanda de fotos.
    @State private var sharedFilesLeftOut = 0
    /// La contraseña que se está escribiendo. Solo vive aquí: se borra al usarla y al cerrar la hoja.
    @State private var pdfPassword = ""
    @State private var readTask: Task<Void, Never>?
    @State private var drafts: [InboxDraft] = []
    /// La cuenta elegida sola al leer (`CuentaSolaAlLeer`): lo que se enseña de cada borrador, y lo que dejó la última
    /// lectura antes de saber qué borradores se enseñan.
    @State private var cuentaSola = CuentaSolaAlLeerHoja()
    @State private var cuentaSolaLeidas: [ObjectIdentifier: CuentaSolaAlLeer.Eleccion] = [:]
    /// El borrador abierto con «Ver todo»: su editor completo va empujado dentro de esta misma hoja (opción A, Jürgen
    /// 2026-11-22), con ‹ para volver a lo leído.
    @State private var editingDraft: InboxDraft?
    /// «Otra foto» con lo leído a la vista: lo que se lea ahora se SUMA a la hoja (recorrido A, paso 4).
    @State private var appendsNextRead = false
    /// Las fotos de esta vez a pantalla completa, desde las miniaturas de la barra.
    @State private var showsPhotos = false
    /// Qué registros están marcados en la hoja de varios (`MultiDraftReviewList`). Todo sale marcado.
    @State private var selection = MultiDraftReviewLogic.Selection<PersistentIdentifier>()
    /// La hoja del borrador pidió convertirlo en un gasto de grupo (`DraftGroupConversionFlow`).
    @State private var conversionRequest: DraftGroupConversionRequest?
    /// Lo que pasó a un gasto de grupo: su borrador ya no existe y la fila sale de esta copia, guardada.
    @State private var registeredInGroup: [DraftRegisteredInGroup] = []
    @State private var saveFailed = false
    @State private var trialReported = false
    @State private var selectedDetent: PresentationDetent = ImageEntrySheetHeightLogic.estoLeiPartial
    /// El borde de arriba de la hoja en la ventana, medido: decide el fondo junto con los detents.
    @State private var sheetTop: CGFloat?
    /// Deslizar una fila ya guardada pide confirmar el borrado de su registro, como «Eliminar» de un registro (encargo del
    /// 27-nov-2026). Título y mensaje se copian al abrir la pregunta: si el registro se borra, no se vuelven a leer.
    @State private var draftAwaitingRecordDelete: InboxDraft?
    @State private var showsRecordDeleteConfirmation = false
    @State private var recordDeleteTitle = ""
    @State private var recordDeleteMessage = ""

    @State private var selectedPhotos: [PhotosPickerItem] = []
    @State private var showPhotosPicker = false
    @State private var showFileImporter = false
    @State private var showCamera = false
    @State private var showUpgrade = false
    /// «Apuntarlo a mano» (UX 2.2 · L4-3): cuando la foto o el archivo no se pueden leer, Nuevo registro sube encima y,
    /// al cerrarse, se cierra también esta hoja.
    @State private var showManualEntry = false
    /// «Apuntarlo a mano» desde el muro de Pro con lo leído a la vista (el aviso de fotos que no entraron): al cerrar el
    /// formulario se vuelve a «Lo leído», no se cierra la hoja (mejoras necesarias 2.3 · V3).
    @State private var manualEntryReturnsToReview = false
    /// El cierre automático tras guardar todo; se cancela si la hoja se va antes.
    @State private var autoCloseTask: Task<Void, Never>?
    /// La hoja ya se va a cerrar sola: no se ofrece «Listo» durante la confirmación.
    @State private var isClosingAlone = false
    /// «Dividir una boleta» abierta encima (maqueta 1A). Con «Listo», al cerrarse se cierra también esta hoja.
    @State private var showDividirBoleta = false
    @State private var dividirBoletaFinished = false

    /// Práctica guiada: recibos de ejemplo que se pueden leer sin tener uno a mano.
    var exampleImages: [UIImage]?

    /// Práctica guiada: se llama cuando el paso se cumple, con el ID del registro, su nombre, su tipo (`.transaction`
    /// si se guardó, `.draft` si quedó en la Bandeja) y los IDs de los demás borradores para limpiarlos con él.
    var onSetupTrialCompleted: ((PersistentIdentifier, String, PracticeItemKind, [PersistentIdentifier]) -> Void)?

    /// Práctica guiada: «Ahora no».
    var onSetupTrialSkipped: (() -> Void)?

    /// La prueba de cortesía de «Aprender a registrar» (Y23-09): con texto, arriba va la franja «Prueba de cortesía: la
    /// foto, una vez gratis» con «Omitir», y de los ejemplos solo el recibo: «Usar el recibo de ejemplo».
    var courtesyTrialText: String?
    /// La prueba de cortesía: los borradores de más de una foto con varias líneas (se revisa el primero; los demás
    /// quedan en la Bandeja). Van a «¿Borramos los de prueba?» con los demás.
    var onCourtesyExtraDrafts: (([PersistentIdentifier]) -> Void)?

    private enum Phase: Equatable {
        case choose
        /// Un PDF con contraseña espera a que se escriba. `wrongPassword` si la anterior no lo abrió.
        case password(wrongPassword: Bool)
        case reading
        case review
        case failure(ImageEntryFailure)
    }

    private let buttonHeight: CGFloat = 48 // A11Y-DT: tap target de los botones de la hoja
    private let maxPhotos = PDFPageImport.maxPagesPerBatch

    var body: some View {
        ZStack {
            VStack(spacing: DS.Spacing.none) {
                header
                content
            }
            .padding(.horizontal, DS.Spacing.xl)
            .padding(.bottom, DS.Spacing.lg)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            // Con «Ver todo» abierto, lo leído sigue montado debajo (su estado no se pierde) pero no se ve ni se toca.
            .opacity(editingDraft == nil ? 1 : 0)
            .allowsHitTesting(editingDraft == nil)
            .accessibilityHidden(editingDraft != nil)

            if let editingDraft {
                InboxDraftEditSheet(
                    draft: editingDraft,
                    onConvertToGroupExpense: { converting, groups in
                        conversionRequest = DraftGroupConversionRequest(draft: converting, groups: groups)
                    },
                    onBack: closeEditor
                )
                .transition(.move(edge: .trailing))
                .zIndex(1)
            }
        }
        .dsAnimation(.easeInOut(duration: 0.25), value: phase, reduceMotion: reduceMotion)
        // Dónde está la hoja de verdad: a media altura lleva glass aunque solo se ofrezca grande (Jürgen, 25-nov-2026).
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { sheetTop = $0 }
        // Vista grande con el detent de media altura (el teclado la sube, o la persona la estira), el fondo del sistema es
        // gris y la tarjeta de lo leído salía del mismo gris: la captura de Jürgen del 27-nov-2026. Debajo va el fondo
        // sólido del tema, encendido solo entonces. Una capa fija que cambia de opacidad y no otra variante de
        // `yalaScreenBackground`: cambiar de variante cambia la estructura de la vista y la tarjeta se rehacía al subir el
        // teclado, sin el campo en edición (medido con `XNativaHojaFotoUITests`).
        .background {
            theme.background
                .ignoresSafeArea()
                .opacity(isLargePresentation ? 1 : 0)
                .accessibilityHidden(true)
        }
        .yalaScreenBackground(
            ImageEntrySheetHeightLogic.background(
                detents: sheetDetents,
                selectedDetent: selectedDetent,
                usesLargeSheets: usesLargeSheets,
                sheetTop: sheetTop
            )
        )
        // Con varios leídos, la hoja pasa a grande sola: a media altura enseñaba una fila (decisión 80 de la revisión 2.3).
        .yalaSheetDetents(sheetDetents, selection: $selectedDetent)
        .onChange(of: needsLargeSheet) { _, large in growForSeveral(large) }
        .growsSheetToLarge(when: needsLargeSheet)
        .interactiveDismissDisabled(phase == .reading)
        // Cada fase y cada fallo se anuncia a VoiceOver (decisión 62 de la revisión 2.3).
        .announcesEntryPhase(phaseAnnouncement)
        .photosPicker(
            isPresented: $showPhotosPicker,
            selection: $selectedPhotos,
            maxSelectionCount: isSetupTrial ? 1 : maxPhotos,
            matching: .images
        )
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.image, .pdf],
            allowsMultipleSelection: !isSetupTrial,
            onCompletion: importFiles
        )
        .fullScreenCover(isPresented: $showCamera) {
            ImageCameraPicker(onFinish: cameraFinished)
                .ignoresSafeArea()
        }
        // Si compra Pro ahí, al volver se lee lo que faltaba (UX 2.2 · L17-9).
        // «Apuntarlo a mano» va al mismo formulario que su botón de los fallos (mejoras necesarias 2.3 · V3).
        .proUpgradeSheet(
            isPresented: $showUpgrade, feature: .imageInput, context: .proFeature,
            onManualEntry: openManualEntryFromProGate
        ) {
            continueAfterProUnlock()
        }
        .sheet(isPresented: $showManualEntry, onDismiss: manualEntryClosed) {
            NewTransactionView()
        }
        .sheet(isPresented: $showsPhotos) {
            EstoLeiPhotoViewer(images: images)
        }
        .sheet(isPresented: $showDividirBoleta, onDismiss: dividirBoletaClosed) {
            DividirBoletaFlowView(
                currencyCode: appPreferences.defaultCurrencyCode.rawValue,
                allowsRegistering: true,
                onFinished: { dividirBoletaFinished = true }
            )
        }
        // «Convertir a gasto compartido» desde la hoja del borrador, como en la Bandeja (bug del 2026-11-03).
        .draftGroupConversionFlow($conversionRequest, onFinished: afterGroupConversion)
        .onChange(of: selectedPhotos) { _, newValue in
            loadPickedPhotos(newValue)
        }
        .onAppear(perform: checkForSharedImage)
        .onDisappear(perform: tearDown)
        .modifier(ImageEntryChoosingPublisher(isChoosing: phase == .choose))
        // «Recordar» tras corregir la cuenta y el permiso de voz y foto que se vuelve a pedir (parte 2).
        .cuentaSolaReglasHoja($cuentaSola, isSetupTrial: isSetupTrial)
    }

    private var isSetupTrial: Bool { onSetupTrialCompleted != nil }

    // MARK: - Altura de la hoja y anuncios

    /// Lo leído trae más de un registro y la hoja lo está enseñando.
    private var showsSeveralToReview: Bool { phase == .review && isMulti }

    /// Varios que revisar o «Ver todo» abierto: la hoja va a grande.
    private var needsLargeSheet: Bool { showsSeveralToReview || editingDraft != nil }

    private var sheetDetents: Set<PresentationDetent> {
        ImageEntrySheetHeightLogic.detents(
            showsSeveralToReview: needsLargeSheet, dynamicTypeSize: dynamicTypeSize,
            partial: ImageEntrySheetHeightLogic.estoLeiPartial)
    }

    /// SwiftUI no mueve la hoja por sí solo (`ImageEntrySheetHeight.swift`): la sube `growsSheetToLarge`. El elegido se
    /// pone a grande para que coincida con el único detent que queda.
    private func growForSeveral(_ several: Bool) {
        guard several else { return }
        selectedDetent = .large
    }

    /// Lo que VoiceOver oye al cambiar de fase: el título y, en un fallo, su porqué. Al abrir no se anuncia nada: el
    /// título de «Elegir» ya tiene el foco.
    private var phaseAnnouncement: String {
        switch phase {
        case .choose:
            return EntryPhaseFeedbackLogic.announcement(title: L10n.Image.Entry.title)
        case .password(let wrongPassword):
            return EntryPhaseFeedbackLogic.announcement(
                title: L10n.Image.Entry.passwordTitle, detail: wrongPassword ? L10n.Image.Entry.passwordWrong : nil)
        case .reading:
            return EntryPhaseFeedbackLogic.announcement(
                title: readingImages.count > 1 ? L10n.Image.Entry.readingMany : L10n.Image.Entry.readingOne)
        case .review:
            return EntryPhaseFeedbackLogic.announcement(title: reviewTitle, detail: reviewProblems)
        case .failure(let failure):
            return EntryPhaseFeedbackLogic.announcement(title: failureTitle(failure), detail: failureMessage(failure))
        }
    }

    /// Los fallos que lo leído enseña aparte: fotos que no se leyeron y un guardado que no salió.
    private var reviewProblems: String? {
        var problems: [String] = []
        if let notice = ImageEntryFlowLogic.failedPhotosNotice(for: failedReasons) {
            switch notice {
            case .retry(let count): problems.append(L10n.Image.Entry.photosFailed(count))
            case .dailyLimit(let count): problems.append(L10n.Image.Entry.dailyLimitLeftOut(count))
            case .trialUsedUp(let count): problems.append(L10n.Image.Entry.trialLeftOut(count))
            }
        }
        if saveFailed { problems.append(L10n.Chat.Draft.saveFailedGeneric) }
        return problems.isEmpty ? nil : problems.joined(separator: " ")
    }

    // MARK: - Cabecera

    /// Cerrar solo cuando no hay un Cancelar abajo; «Ahora no» de la práctica, mientras no haya nada que revisar.
    /// Una sola fila, sin hueco arriba, como la barra de B1 (opción A de «Esto leí», 2026-11-22): la X del sistema a la
    /// izquierda, el título de la fase al centro y, en «Esto leí», las fotos a la derecha para volver a verlas. Eligiendo
    /// otra foto para sumar, ‹ en vez de la X vuelve a lo leído. Con «Omitir» la fila es «X … Omitir» y el título va en
    /// el contenido, debajo: tres piezas no caben en una fila sin apretarse.
    @ViewBuilder
    private var header: some View {
        if let courtesyTrialText, let skip = onSetupTrialSkipped {
            CourtesyTrialStrip(text: courtesyTrialText) {
                skip()
                dismiss()
            }
            .padding(.top, DS.Spacing.md)
        }
        ZStack {
            if let headerTitle {
                Text(headerTitle.text)
                    .font(DS.Typography.title3)
                    .foregroundStyle(.thPrimaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, DS.Spacing.xxxxl + DS.Spacing.md)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier(headerTitle.identifier)
                    // Un título, una vista: al cambiar de fase no se funde con el anterior.
                    .id(headerTitle.text)
                    .transition(.asymmetric(insertion: .opacity, removal: .identity))
            }
            HStack(alignment: .center, spacing: DS.Spacing.md) {
                if returnsToReview {
                    EntrySheetBackButton(action: backToReview)
                        .accessibilityIdentifier("image_back_to_review")
                } else if phase != .reading {
                    EntrySheetCloseButton { dismiss() }
                        .accessibilityIdentifier("image_close")
                }
                Spacer(minLength: DS.Spacing.none)
                if showsSkip, let skip = onSetupTrialSkipped {
                    Button(L10n.SetupChecklist.skipStep) {
                        skip()
                        dismiss()
                    }
                    .font(DS.Typography.label)
                    .frame(minHeight: 44)
                } else if phase == .review {
                    thumbnails
                }
            }
        }
        .frame(minHeight: 44)
        .padding(.top, DS.Spacing.md)
    }

    /// Eligiendo otra foto para sumar a lo leído: ‹ vuelve ahí sin leer nada.
    private var returnsToReview: Bool {
        guard appendsNextRead, !drafts.isEmpty else { return false }
        switch phase {
        case .choose, .password: return true
        case .reading, .review, .failure: return false
        }
    }

    /// «Ahora no» de la práctica guiada, mientras no haya nada que revisar.
    private var showsSkip: Bool {
        courtesyTrialText == nil && onSetupTrialSkipped != nil && phase != .review && phase != .reading
    }

    /// El título que va en la fila de la X. Leyendo (sin X) y el fallo (icono centrado) llevan el suyo en el contenido.
    private var headerTitle: (text: String, identifier: String)? {
        guard !showsSkip else { return nil }
        switch phase {
        case .choose: return (L10n.Image.Entry.title, "image_choose_title")
        case .password: return (L10n.Image.Entry.passwordTitle, "image_password_title")
        case .review: return (reviewTitle, "image_review_title")
        case .reading, .failure: return nil
        }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .choose:
            chooseContent
        case .password(let wrongPassword):
            passwordContent(wrongPassword: wrongPassword)
        case .reading:
            readingContent
        case .review:
            reviewContent
                .environment(\.cuentaSolaAlLeerHoja, cuentaSola)
        case .failure(let failure):
            failureContent(failure)
        }
    }

    // MARK: - Elegir

    private var chooseContent: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                if headerTitle == nil {
                    Text(L10n.Image.Entry.title)
                        .font(DS.Typography.title3)
                        .foregroundStyle(.thPrimaryText)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("image_choose_title")
                }
                Text(returnsToReview ? L10n.EstoLei.appendNotePhoto : L10n.Image.Entry.subtitle)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(returnsToReview ? "image_append_note" : "image_choose_subtitle")
            }

            if courtesyTrialText == nil, let examples = exampleImages, !examples.isEmpty {
                exampleRow(examples)
            }

            sourceTiles

            // «Dividir una boleta» (maqueta 1A, 26-nov-2026): un camino aparte, fuera de la práctica guiada y de «Otra foto».
            if !isSetupTrial && !returnsToReview {
                DividirBoletaEntryButton(hint: L10n.DividirBoleta.entryHint, identifier: "image_dividir_boleta") {
                    showDividirBoleta = true
                }
            }

            if courtesyTrialText != nil, let receipt = exampleImages?.first {
                exampleReceiptButton(receipt)
            }

            if !isSetupTrial {
                Text(L10n.Image.Entry.multipleHint)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            }

            // Donde se puede soltar un archivo sobre Yala (iPad, iPhone Duo abierto), se dice (UX 2.2 · L4-11).
            if supportsMultipleWindows && !isSetupTrial {
                Label(L10n.Image.Entry.dropHint, systemImage: "square.and.arrow.down")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("image_drop_hint")
            }

            Spacer(minLength: DS.Spacing.none)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, DS.Spacing.xs)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("image_choose")
    }

    /// Con texto de accesibilidad, una debajo de otra: tres en fila no caben.
    private var sourceTiles: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: DS.Spacing.sm))
            : AnyLayout(HStackLayout(spacing: DS.Spacing.sm))
        let hasCamera = ImageCameraPicker.isAvailable
        return layout {
            if hasCamera {
                sourceTile(L10n.Image.Entry.camera, icon: "camera", isPrimary: true, identifier: "image_source_camera") {
                    Task { await openCamera() }
                }
            }
            sourceTile(L10n.Image.Entry.photos, icon: "photo.on.rectangle", isPrimary: !hasCamera, identifier: "image_source_photos") {
                openPhotos()
            }
            sourceTile(L10n.Image.Entry.file, icon: "doc", isPrimary: false, identifier: "image_source_file") {
                showFileImporter = true
            }
        }
    }

    private func sourceTile(
        _ title: String,
        icon: String,
        isPrimary: Bool,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: DS.Spacing.sm) {
                Image(systemName: icon)
                    .font(DS.Typography.title3)
                    .foregroundStyle(isPrimary ? theme.onAccent : theme.accentText)
                    .frame(width: 48, height: 48) // A11Y-DT: disco del icono de la fuente
                    .background(
                        Circle().fill(isPrimary ? theme.onAccent.opacity(0.18) : theme.accent.opacity(0.15))
                    )
                Text(title)
                    .font(DS.Typography.label)
                    .foregroundStyle(isPrimary ? theme.onAccent : Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 104)
            .padding(.vertical, DS.Spacing.sm)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
                    .fill(isPrimary ? AnyShapeStyle(theme.accent) : AnyShapeStyle(.thCard))
            )
            .contentShape(RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private func exampleRow(_ examples: [UIImage]) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(L10n.SetupChecklist.ImageTrial.pickExample)
                .font(DS.Typography.label)
                .foregroundStyle(.thPrimaryText)
            HStack(spacing: DS.Spacing.sm) {
                ForEach(examples.indices, id: \.self) { index in
                    Button {
                        startReading([examples[index]])
                    } label: {
                        Image(uiImage: examples[index])
                            .resizable()
                            .scaledToFill()
                            .frame(width: 72, height: 92) // A11Y-DT: miniatura del recibo de ejemplo
                            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
                            .contentShape(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(exampleLabel(index))
                    .accessibilityIdentifier("image_example_\(index)")
                }
            }
        }
    }

    /// «Usar el recibo de ejemplo» (Y23-09): la imagen de ejemplo de la app, para probar sin buscar una foto.
    private func exampleReceiptButton(_ receipt: UIImage) -> some View {
        Button {
            startReading([receipt])
        } label: {
            HStack(spacing: DS.Spacing.md) {
                Image(uiImage: receipt)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 48, height: 60) // A11Y-DT: miniatura del recibo de ejemplo
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.PrimerosPasos23.Record.useExampleReceipt)
                        .font(DS.Typography.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(L10n.PrimerosPasos23.Record.useExampleReceiptHint)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: DS.Spacing.sm)
                Image(systemName: "chevron.right").font(DS.Typography.caption).foregroundStyle(.tertiary)
            }
            .padding(DS.Spacing.md)
            .background(RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous).fill(.thCard))
            .contentShape(RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("image_example_receipt")
    }

    private func exampleLabel(_ index: Int) -> String {
        let labels = [
            L10n.SetupChecklist.ImageTrial.exampleReceipt,
            L10n.SetupChecklist.ImageTrial.exampleBankAlert,
            L10n.SetupChecklist.ImageTrial.exampleTransactionList
        ]
        return index < labels.count ? labels[index] : ""
    }

    // MARK: - Contraseña

    /// Un PDF con contraseña: se pide aquí y se desbloquea en el dispositivo (`ImageFileBatch`). Cancelar salta ese PDF y
    /// sigue con lo demás que se eligió; si no queda nada, vuelve a elegir.
    private func passwordContent(wrongPassword: Bool) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                if headerTitle == nil {
                    Text(L10n.Image.Entry.passwordTitle)
                        .font(DS.Typography.title3)
                        .foregroundStyle(.thPrimaryText)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("image_password_title")
                }
                Text(L10n.Image.Entry.passwordMessage)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                // Qué contraseña es (UX 2.2 · L4-15): no la eligió la persona, la puso el banco.
                Label(L10n.Image.Entry.passwordHint, systemImage: "lightbulb")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("image_password_hint")
            }

            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                SecureField(L10n.Image.Entry.passwordField, text: $pdfPassword)
                    .textContentType(.password)
                    .submitLabel(.go)
                    .onSubmit(submitPassword)
                    .font(DS.Typography.body)
                    .padding(.horizontal, DS.Spacing.md)
                    .frame(minHeight: buttonHeight)
                    .background(
                        RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                            .fill(.thCard)
                    )
                    .accessibilityIdentifier("image_password_field")
                    // El aviso de contraseña incorrecta se va al empezar a escribir otra (UX 2.2 · L4-15).
                    .onChange(of: pdfPassword) { _, newValue in clearWrongPasswordIfTyping(newValue) }
                if wrongPassword {
                    Text(L10n.Image.Entry.passwordWrong)
                        .font(DS.Typography.caption)
                        .foregroundStyle(DS.Semantic.errorForeground)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("image_password_wrong")
                }
            }

            Spacer(minLength: DS.Spacing.lg)

            HStack(spacing: DS.Spacing.md) {
                secondaryButton(L10n.Action.cancel, identifier: "image_password_cancel", action: skipLockedFile)
                primaryButton(
                    L10n.Image.Entry.passwordOpen,
                    isEnabled: !pdfPassword.isEmpty,
                    identifier: "image_password_open",
                    action: submitPassword
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, DS.Spacing.xs)
        .dismissKeyboardOnTap()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("image_password")
    }

    private func clearWrongPasswordIfTyping(_ newValue: String) {
        guard case .password(wrongPassword: true) = phase, !newValue.isEmpty else { return }
        phase = .password(wrongPassword: false)
    }

    // MARK: - Leyendo

    private var readingContent: some View {
        VStack(spacing: DS.Spacing.md) {
            VStack(spacing: DS.Spacing.xs) {
                Text(readingImages.count > 1 ? L10n.Image.Entry.readingMany : L10n.Image.Entry.readingOne)
                    .font(DS.Typography.title3)
                    .foregroundStyle(.thPrimaryText)
                HStack(spacing: DS.Spacing.sm) {
                    // Con la Gota pensando sobre la foto, la rueda sobra (maqueta C4, card YAL-727).
                    if !appPreferences.muestraMascota(en: .ia) {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Text(readingStepText)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .contentTransition(.opacity)
                }
            }
            .accessibilityElement(children: .combine)

            if appPreferences.muestraMascota(en: .ia) {
                FotoConGota(image: currentReadingImage)
                    .padding(.top, DS.Spacing.md)
            } else if let image = currentReadingImage {
                ImageReadingPhoto(image: image, accent: theme.accent, reduceMotion: reduceMotion)
                    .id(readingIndex)
                    .padding(.top, DS.Spacing.xs)
            }

            Spacer(minLength: DS.Spacing.lg)

            Button(L10n.Action.cancel, action: cancelReading)
                .font(DS.Typography.body)
                .foregroundStyle(.secondary)
                .frame(minHeight: buttonHeight)
                .accessibilityLabel(L10n.Image.Entry.cancelReading)
                .accessibilityIdentifier("image_cancel_reading")
        }
        .padding(.top, DS.Spacing.xs)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("image_reading")
    }

    private var currentReadingImage: UIImage? {
        guard !readingImages.isEmpty else { return nil }
        return readingImages[min(readingIndex, readingImages.count - 1)]
    }

    private var readingStepText: String {
        guard readingImages.count > 1 else { return L10n.Image.Entry.readingStep }
        let isPage = currentReadingImage.map { documentPages.contains(ObjectIdentifier($0)) } ?? false
        return isPage
            ? L10n.Image.Entry.readingPageProgress(readingIndex + 1, readingImages.count)
            : L10n.Image.Entry.readingProgress(readingIndex + 1, readingImages.count)
    }

    // MARK: - Lo leído

    private var pendingDrafts: [InboxDraft] {
        drafts.filter { $0.status == .pending }
    }

    /// Lo pasado a un grupo cuenta como guardado (bug del 2026-11-20).
    private var allSaved: Bool {
        DraftGroupConversionReviewLogic.allSaved(
            pending: pendingDrafts.count, drafts: drafts.count, registeredInGroup: registeredInGroup.count)
    }

    /// Las filas que enseña lo leído: los borradores y lo que ya pasó a un grupo.
    private var rowCount: Int {
        DraftGroupConversionReviewLogic.rowCount(drafts: drafts.count, registeredInGroup: registeredInGroup.count)
    }

    /// Con varios, la hoja elige: se guarda lo marcado y lo demás se queda en la Bandeja. Cuenta también lo que pasó a un
    /// grupo, para que la hoja no cambie de forma al volver del formulario.
    private var isMulti: Bool { rowCount > 1 }

    private var reviewItems: [MultiDraftReviewLogic.Item<PersistentIdentifier>] {
        MultiDraftReviewLogic.items(for: drafts, defaultCurrency: appPreferences.defaultCurrencyCode.rawValue)
    }

    /// Lo que «Guardar» aprueba: con varios, solo los marcados; con uno, el pendiente.
    private var draftsToSave: [InboxDraft] {
        guard isMulti else { return pendingDrafts }
        // Lo que la lógica da por marcado, no la selección cruda: un incompleto sigue en ella aunque no cuente como
        // marcado (Jürgen, 25-nov-2026), y aprobarlo falla y corta el resto.
        let ids = Set(MultiDraftReviewLogic.toSave(reviewItems, selection).map(\.id))
        return pendingDrafts.filter { ids.contains($0.persistentModelID) }
    }

    private var canSave: Bool {
        isMulti
            ? MultiDraftReviewLogic.canSave(reviewItems, selection)
            : VoiceEntryFlowLogic.canSave(pendingDrafts.map(readiness))
    }

    /// Sin nada más que hacer en la hoja: todo guardado o, con varios, lo marcado ya guardado.
    private var isFinished: Bool {
        isMulti && !drafts.isEmpty ? MultiDraftReviewLogic.isFinished(reviewItems, selection) : allSaved
    }

    private var reviewContent: some View {
        VStack(spacing: DS.Spacing.md) {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    // La descripción se corrige ahí mismo al tocarla; «Ver todo» abre el editor completo en la misma hoja.
                    if isMulti {
                        if !drafts.isEmpty {
                            MultiDraftReviewList(drafts: drafts, selection: $selection, editsNoteInPlace: true, onShare: { draft, group in
                                conversionRequest = DraftGroupConversionRequest(draft: draft, groups: [group])
                            }) {
                                openEditor($0)
                            }
                        }
                    } else {
                        ForEach(drafts, id: \.persistentModelID) { draft in
                            VoiceDraftReviewCard(draft: draft, editsNoteInPlace: true, onShare: { group in
                                conversionRequest = DraftGroupConversionRequest(draft: draft, groups: [group])
                            }) {
                                openEditor(draft)
                            }
                            .estoLeiDeslizable(
                                EstoLeiDeslizarLogic.accion(for: draft),
                                isEnabled: isLargePresentation,
                                cornerRadius: EstoLeiCardLayout.cornerRadius(large: true)
                            ) { swiped(draft, $0) }
                        }
                    }

                    ForEach(registeredInGroup) { entry in
                        DraftRegisteredInGroupRow(entry: entry)
                    }

                    if let notice = ImageEntryFlowLogic.failedPhotosNotice(for: failedReasons) {
                        failedPhotosBanner(notice)
                    }

                    if pagesLeftOut > 0 {
                        pagesLeftOutNote
                    }

                    if sharedPhotosLeftOut > 0 {
                        sharedPhotosLeftOutNote
                    }

                    if let note = inboxNote {
                        Text(note)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("review_inbox_note")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            // En grande: fondo de card del Panel y deslizar, en las dos formas de lo leído (encargo del 27-nov-2026).
            .environment(\.estoLeiEnGrande, isLargePresentation)
            .environment(\.estoLeiAlDeslizar, swiped)

            if saveFailed {
                Text(L10n.Chat.Draft.saveFailedGeneric)
                    .font(DS.Typography.caption)
                    .foregroundStyle(DS.Semantic.errorForeground)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Siempre en una fila, nunca un botón debajo de otro (opción A): con texto grande «Otra foto» se queda en su
            // icono y «Guardar» encoge su texto en una línea.
            HStack(spacing: DS.Spacing.md) {
                if isClosingAlone {
                    EmptyView()
                } else if isFinished {
                    primaryButton(L10n.Action.done, isEnabled: true, identifier: "image_finish") {
                        dismiss()
                    }
                } else {
                    compactSecondaryButton(
                        L10n.Image.Entry.otherPhoto, systemImage: "camera", identifier: "image_other_photo",
                        action: otherPhotoTapped)
                    primaryButton(saveTitle, isEnabled: canSave, identifier: "image_save", singleLine: true, action: saveAll)
                }
            }
        }
        // Aire entre la cabecera (X, título y fotos) y la primera tarjeta: con 4 pt el borde de arriba se pegaba a la X y a
        // la miniatura (encargo del 2026-11-23).
        .padding(.top, EstoLeiCardLayout.airAboveFirstCard)
        .onChange(of: drafts.map(\.persistentModelID), initial: true) { _, ids in selection.sync(with: ids) }
        // La pregunta de «Eliminar» de un registro (`RecordDeleteConfirmationText`), centrada y con Cancelar a la vista.
        .alert(recordDeleteTitle, isPresented: $showsRecordDeleteConfirmation) {
            Button(L10n.Action.cancel, role: .cancel) { draftAwaitingRecordDelete = nil }
            Button(L10n.Action.delete, role: .destructive) { confirmRecordDelete() }
        } message: {
            Text(recordDeleteMessage)
        }
    }

    // MARK: - Deslizar (encargo del 27-nov-2026)

    /// Lo leído se pinta en grande: con la hoja vista grande, el fondo de card del Panel y el deslizar.
    private var isLargePresentation: Bool {
        ImageEntrySheetHeightLogic.showsLargePresentation(sheetTop: sheetTop, usesLargeSheets: usesLargeSheets)
    }

    private func swiped(_ draft: InboxDraft, _ accion: EstoLeiDeslizarLogic.Accion) {
        switch accion {
        case .descartar: discardSwiped(draft)
        case .eliminar: askToDeleteRecord(of: draft)
        }
    }

    /// Como «Descartar» del editor: a Archivados, con «Deshacer» en el aviso de siempre, sin pregunta.
    private func discardSwiped(_ draft: InboxDraft) {
        guard !draft.isDeleted, draft.modelContext != nil, draft.status == .pending else { return }
        autoCloseTask?.cancel()
        isClosingAlone = false
        let service = DraftService.shared
        let context = modelContext
        service.setContext(context)
        do {
            try service.rejectDraft(draft)
            DS.Haptic.warning()
            DraftDiscardUndoNotice.show {
                // Si en esos segundos se borró o cambió de estado por otro camino, no hay nada que deshacer.
                guard !draft.isDeleted, draft.status == .rejected else { return }
                service.setContext(context)
                do {
                    try service.returnToPending(draft)
                    DS.Haptic.success()
                } catch {
                    #if DEBUG
                    print("ImageSelectionView: Error undoing swiped discard: \(error)")
                    #endif
                }
            }
            afterSwipeRemoval()
        } catch {
            #if DEBUG
            print("ImageSelectionView: Error discarding swiped draft: \(error)")
            #endif
        }
    }

    private func askToDeleteRecord(of draft: InboxDraft) {
        guard !draft.isDeleted, draft.modelContext != nil, let record = draft.approvedTransaction,
              !record.isDeleted, record.modelContext != nil
        else { return }
        recordDeleteTitle = RecordDeleteConfirmationText.title(for: record, preferences: appPreferences)
        recordDeleteMessage = RecordDeleteConfirmationText.message(for: record)
        draftAwaitingRecordDelete = draft
        showsRecordDeleteConfirmation = true
    }

    private func confirmRecordDelete() {
        let draft = draftAwaitingRecordDelete
        draftAwaitingRecordDelete = nil
        guard let draft, !draft.isDeleted, draft.modelContext != nil, let record = draft.approvedTransaction,
              !record.isDeleted, record.modelContext != nil
        else { return }
        let id = draft.persistentModelID
        do {
            try EstoLeiBorrarRegistro.borrar(record, context: modelContext)
            // Borrado al confirmarlo (mapa de `DS.Haptic`).
            DS.Haptic.warning()
            drafts.removeAll { $0.persistentModelID == id }
            afterSwipeRemoval()
        } catch {
            #if DEBUG
            print("ImageSelectionView: Error deleting the record of a swiped draft: \(error)")
            #endif
        }
    }

    /// Tras quitar una fila: sin filas, la hoja se cierra; con todo lo que queda guardado, se cierra como al guardar.
    private func afterSwipeRemoval() {
        drafts.removeAll { $0.isDeleted || $0.modelContext == nil || $0.status == .rejected }
        guard phase == .review else { return }
        switch EstoLeiDeslizarLogic.despuesDeQuitar(filasRestantes: rowCount, pendientesRestantes: pendingDrafts.count) {
        case .cerrarHoja: dismiss()
        case .cerrarComoAlGuardar: closeIfEverythingIsSaved()
        case .seguir: break
        }
    }

    /// Con varios y alguno sin marcar, la hoja dice que esos siguen en la Bandeja; si no, el aviso de siempre.
    private var inboxNote: String? {
        if isMulti, MultiDraftReviewLogic.leavesUnmarkedInInbox(reviewItems, selection) {
            return L10n.Voice.reviewLeftInInbox
        }
        return allSaved ? nil : L10n.Voice.reviewInboxNote
    }

    /// Las fotos de esta vez, en pequeño (dos como mucho, para que el título quepa centrado); las que no se leyeron,
    /// atenuadas. Tocarlas las abre a pantalla completa.
    private var thumbnails: some View {
        Button {
            showsPhotos = true
        } label: {
            thumbnailStack
        }
        .buttonStyle(.plain)
        .disabled(images.isEmpty)
        .accessibilityLabel(L10n.EstoLei.seePhotos)
        .accessibilityIdentifier("image_review_photos")
    }

    private var thumbnailStack: some View {
        HStack(spacing: -DS.Spacing.md) {
            ForEach(images.indices.prefix(2), id: \.self) { index in
                let image = images[index]
                let failed = failedImages.contains { $0 === image }
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 34, height: 44) // A11Y-DT: miniatura decorativa de la foto
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                            .strokeBorder(.thCard, lineWidth: 2)
                    )
                    .opacity(failed ? 0.45 : 1)
                    .rotationEffect(.degrees(index.isMultiple(of: 2) ? -4 : 4))
            }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    /// Las fotos o páginas que no se leyeron. Si se acabó el cupo de prueba, reintentar no sirve: ofrece Yala Pro.
    private func failedPhotosBanner(_ notice: ImageEntryFlowLogic.FailedPhotosNotice) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(DS.Semantic.warningForeground)
                .accessibilityHidden(true)
            switch notice {
            case .retry(let count):
                failedPhotosText(L10n.Image.Entry.photosFailed(count))
                Spacer(minLength: DS.Spacing.sm)
                Button(L10n.Action.retry, action: retryFailedPhotos)
                    .font(DS.Typography.label)
                    .foregroundStyle(DS.Semantic.warningForeground)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("image_retry_failed")
            case .dailyLimit(let count):
                failedPhotosText(L10n.Image.Entry.dailyLimitLeftOut(count))
            case .trialUsedUp(let count):
                failedPhotosText(L10n.Image.Entry.trialLeftOut(count))
                Spacer(minLength: DS.Spacing.sm)
                Button(L10n.Voice.trialSeePro) { showUpgrade = true }
                    .font(DS.Typography.label)
                    .foregroundStyle(DS.Semantic.warningForeground)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("image_trial_see_pro")
            }
        }
        .padding(.horizontal, DS.Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                .fill(DS.Semantic.warningBackground)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("image_failed_photos")
    }

    private func failedPhotosText(_ text: String) -> some View {
        Text(text)
            .font(DS.Typography.subheadline)
            .foregroundStyle(.thPrimaryText)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Un PDF más largo que el tope: lo leído son sus primeras páginas, y la persona lo sabe.
    private var pagesLeftOutNote: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
            Image(systemName: "doc.on.doc")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(L10n.Image.Entry.pagesLeftOut(pagesLeftOut, limit: maxPhotos))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("image_pages_left_out")
    }

    /// Más fotos compartidas que el tope: lo leído son las primeras, y la persona sabe cuántas quedaron y qué hacer.
    private var sharedPhotosLeftOutNote: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
            Image(systemName: "photo.on.rectangle")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(L10n.Image.Entry.sharedPhotosLeftOut(sharedPhotosLeftOut, limit: maxPhotos))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("image_shared_left_out")
    }

    private var reviewTitle: String {
        if allSaved { return L10n.Chat.Draft.savedBadge }
        return rowCount > 1 ? L10n.Image.Entry.reviewTitleMany(rowCount) : L10n.Image.Entry.reviewTitle
    }

    /// Con varios, cuántos marcados y cuánto suman («Guardar 5 · S/ 224.81»); sin cifra si mezclan divisas.
    private var saveTitle: String {
        guard isMulti else {
            return pendingDrafts.count > 1 ? L10n.Voice.saveMany(pendingDrafts.count) : L10n.Chat.Draft.saveButton
        }
        let toSave = MultiDraftReviewLogic.toSave(reviewItems, selection)
        guard !toSave.isEmpty else { return L10n.Chat.Draft.saveButton }
        guard let code = MultiDraftReviewLogic.sharedCurrency(toSave) else { return L10n.Voice.saveMany(toSave.count) }
        let amount = appPreferences.currency(
            MultiDraftReviewLogic.saveTotal(reviewItems, selection), currencyCode: code, forceFullPrecision: true)
        return L10n.Voice.reviewSaveSelected(toSave.count, amount: amount)
    }

    private func readiness(_ draft: InboxDraft) -> VoiceDraftReadiness {
        VoiceDraftReadiness(
            hasAmount: draft.amount != nil,
            hasAccount: draft.account != nil,
            accountIsArchived: draft.account?.isArchived ?? false,
            hasSubcategory: draft.subcategory != nil,
            isFutureDate: DraftFutureDateLogic.isFuture(draft.effectiveDate)
        )
    }

    // MARK: - Fallo

    private func failureContent(_ failure: ImageEntryFailure) -> some View {
        VStack(spacing: DS.Spacing.md) {
            Image(systemName: failureIcon(failure))
                .font(DS.Typography.title)
                .foregroundStyle(DS.Semantic.warningForeground)
                .frame(width: 72, height: 72) // A11Y-DT: disco del icono del fallo
                .background(Circle().fill(DS.Semantic.warningBackground))
                .accessibilityHidden(true)

            VStack(spacing: DS.Spacing.xs) {
                Text(failureTitle(failure))
                    .font(DS.Typography.title3)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("image_failure_title")
                Text(failureMessage(failure))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: DS.Spacing.lg)

            HStack(spacing: DS.Spacing.md) {
                failureActions(failure)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("image_failure")
    }

    @ViewBuilder
    private func failureActions(_ failure: ImageEntryFailure) -> some View {
        switch failure {
        case .cameraPermission:
            secondaryButton(L10n.Image.Entry.otherPhoto, identifier: "image_other_photo", action: otherPhotoTapped)
            primaryButton(L10n.Image.openSettings, isEnabled: true, identifier: "image_open_settings", action: openSystemSettings)
        case .serviceUnavailable, .dailyLimit:
            secondaryButton(L10n.Action.close, identifier: "image_failure_close") { dismiss() }
            primaryButton(L10n.Voice.enterManually, isEnabled: true, identifier: "image_enter_manually") { showManualEntry = true }
        case .trialUsedUp:
            secondaryButton(L10n.Action.close, identifier: "image_failure_close") { dismiss() }
            primaryButton(L10n.Voice.trialSeePro, isEnabled: true, identifier: "image_trial_see_pro") { showUpgrade = true }
        case .noAmount, .unreadable, .unreadableFile:
            secondaryButton(L10n.Voice.enterManually, identifier: "image_enter_manually") { showManualEntry = true }
            primaryButton(L10n.Image.Entry.otherPhoto, isEnabled: true, identifier: "image_other_photo", action: otherPhotoTapped)
        case .noConnection, .generic, .saveFailed, .busy:
            if failure.retriesSamePhotos, !readingImages.isEmpty {
                secondaryButton(L10n.Image.Entry.otherPhoto, identifier: "image_other_photo", action: otherPhotoTapped)
                primaryButton(L10n.Action.retry, isEnabled: true, identifier: "image_retry") {
                    startReading(readingImages)
                }
            } else {
                primaryButton(L10n.Image.Entry.otherPhoto, isEnabled: true, identifier: "image_other_photo", action: otherPhotoTapped)
            }
        }
    }

    private func failureIcon(_ failure: ImageEntryFailure) -> String {
        switch failure {
        case .noConnection: "wifi.slash"
        case .cameraPermission: "camera"
        case .noAmount: "questionmark"
        case .unreadable: "photo"
        case .unreadableFile: "doc"
        case .trialUsedUp: "sparkles"
        case .busy: "hourglass"
        case .dailyLimit: "calendar"
        case .serviceUnavailable, .saveFailed, .generic: "exclamationmark"
        }
    }

    private func failureTitle(_ failure: ImageEntryFailure) -> String {
        switch failure {
        case .noConnection: L10n.Voice.failureNoConnectionTitle
        case .cameraPermission: L10n.Image.Entry.failureCameraTitle
        case .noAmount: L10n.Image.Entry.failureNoAmountTitle
        case .unreadable: L10n.Image.Entry.failureUnreadableTitle
        case .unreadableFile: L10n.Image.Entry.failureUnreadableFileTitle
        case .trialUsedUp: L10n.Image.Entry.failureTrialUsedUpTitle
        case .busy: L10n.Image.Entry.failureBusyTitle
        case .dailyLimit: L10n.Image.Entry.failureDailyLimitTitle
        case .serviceUnavailable, .saveFailed, .generic: L10n.Image.Entry.failureGenericTitle
        }
    }

    private func failureMessage(_ failure: ImageEntryFailure) -> String {
        switch failure {
        case .noConnection: L10n.Image.errorNoConnection
        case .cameraPermission: L10n.Image.Entry.failureCameraMessage
        case .noAmount: L10n.Image.Entry.failureNoAmountMessage
        case .unreadable: L10n.Image.errorCorrupted
        case .unreadableFile: L10n.Image.Entry.failureUnreadableFileMessage
        case .serviceUnavailable: L10n.Image.errorNoApiKey
        case .saveFailed: L10n.Image.errorSaveFailed
        case .generic: L10n.Image.Entry.failureGenericMessage
        case .trialUsedUp: L10n.Image.Entry.failureTrialUsedUpMessage
        case .busy: L10n.Image.Entry.failureBusyMessage
        case .dailyLimit: L10n.Image.Entry.failureDailyLimitMessage
        }
    }

    private func openSystemSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(settingsURL)
    }

    // MARK: - Botones

    /// `singleLine`: en la fila de «Esto leí» el texto no se parte («Guardar 7 · S/ 248.71»), encoge.
    private func primaryButton(
        _ title: String,
        isEnabled: Bool,
        identifier: String,
        singleLine: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(DS.Typography.body.weight(.semibold))
                .lineLimit(singleLine ? 1 : 2)
                .minimumScaleFactor(singleLine ? 0.7 : 1)
                .multilineTextAlignment(.center)
                // Apagado se VE apagado: con fondo explícito, `.disabled` no atenúa nada (#348).
                .foregroundStyle(isEnabled ? theme.onAccent : Color.secondary)
                .frame(maxWidth: .infinity, minHeight: buttonHeight)
                .padding(.horizontal, DS.Spacing.sm)
                .background(
                    Capsule().fill(isEnabled ? theme.accent : DS.Semantic.disabledForeground.opacity(0.35))
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityIdentifier(identifier)
    }

    private func secondaryButton(_ title: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(DS.Typography.body.weight(.medium))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .foregroundStyle(.thPrimaryText)
                .frame(maxWidth: .infinity, minHeight: buttonHeight)
                .padding(.horizontal, DS.Spacing.sm)
                .background(Capsule().fill(Color(.tertiarySystemFill)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    /// El secundario de «Esto leí»: icono y texto a su medida, al lado de «Guardar», que se lleva el resto; con texto de
    /// accesibilidad, solo el icono (`EstoLeiLogic.secondaryShowsTitle`).
    private func compactSecondaryButton(
        _ title: String, systemImage: String, identifier: String, action: @escaping () -> Void
    ) -> some View {
        let showsTitle = EstoLeiLogic.secondaryShowsTitle(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
        return Button(action: action) {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: systemImage)
                    .accessibilityHidden(true)
                if showsTitle {
                    Text(title)
                        .lineLimit(1)
                }
            }
            .font(DS.Typography.body.weight(.medium))
            .foregroundStyle(.thPrimaryText)
            .frame(minWidth: buttonHeight, minHeight: buttonHeight)
            .padding(.horizontal, showsTitle ? DS.Spacing.lg : DS.Spacing.sm)
            .background(Capsule().fill(Color(.tertiarySystemFill)))
            .contentShape(Capsule())
            .fixedSize(horizontal: true, vertical: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityIdentifier(identifier)
    }

    // MARK: - Fuentes

    private func openPhotos() {
        #if DEBUG
        if UITestHooks.imageResult != nil {
            startReading(uiTestImages())
            return
        }
        #endif
        selectedPhotos = []
        showPhotosPicker = true
    }

    private func openCamera() async {
        if await ImageCameraPicker.requestAccess() {
            showCamera = true
        } else {
            phase = .failure(.cameraPermission)
        }
    }

    private func cameraFinished(_ image: UIImage?) {
        showCamera = false
        guard let image else { return }
        startReading([PhotoIntake.image(reducing: image, maxEdge: PhotoIntake.currentIntakeMaxEdge())])
    }

    private func loadPickedPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        Task {
            var loaded: [UIImage] = []
            let maxEdge = PhotoIntake.currentIntakeMaxEdge()
            for item in items {
                do {
                    if let data = try await item.loadTransferable(type: Data.self),
                       let image = await PhotoIntake.imageOffMainActor(from: data, maxEdge: maxEdge) {
                        loaded.append(image)
                    }
                } catch {
                    #if DEBUG
                    print("ImageSelectionView: Error loading picked photo: \(error)")
                    #endif
                }
            }
            selectedPhotos = []
            guard !loaded.isEmpty else {
                phase = .failure(.unreadable)
                return
            }
            startReading(loaded)
        }
    }

    private func importFiles(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard !urls.isEmpty else { return }
            openFiles(urls.compactMap(loadFile(from:)))
        case .failure(let error):
            #if DEBUG
            print("ImageSelectionView: Error importing files: \(error)")
            #endif
            phase = .failure(.unreadableFile)
        }
    }

    /// Lo que hay en el fichero, como imagen o como PDF. `nil` si no se pudo leer del disco.
    private func loadFile(from url: URL) -> ImageFileBatch.File? {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer {
            if hasAccess { url.stopAccessingSecurityScopedResource() }
        }
        do {
            let data = try Data(contentsOf: url)
            return Self.isPDF(url) ? .pdf(data) : .image(data)
        } catch {
            #if DEBUG
            print("ImageSelectionView: Error reading file: \(error)")
            #endif
            return nil
        }
    }

    nonisolated private static func isPDF(_ url: URL) -> Bool {
        UTType(filenameExtension: url.pathExtension)?.conforms(to: .pdf) == true
    }

    /// Abre los ficheros en orden —cada página de PDF es una foto más, hasta el tope— y se para a pedir la contraseña de
    /// un PDF que la tenga. En la práctica guiada, una sola: es la práctica de UN registro.
    private func openFiles(_ files: [ImageFileBatch.File]) {
        guard !files.isEmpty else {
            phase = .failure(.unreadableFile)
            return
        }
        fileBatch = ImageFileBatch(files: files, limit: isSetupTrial ? 1 : maxPhotos)
        continueFileBatch(password: nil)
    }

    private func continueFileBatch(password: String?) {
        guard var batch = fileBatch else { return }
        let step = batch.advance(password: password)
        fileBatch = batch
        switch step {
        case .needsPassword(let wrongPassword):
            phase = .password(wrongPassword: wrongPassword)
        case .finished:
            finishFileBatch(batch)
        }
    }

    private func submitPassword() {
        guard !pdfPassword.isEmpty else { return }
        let password = pdfPassword
        // Se olvida en cuanto se usa: si no abre el PDF, se vuelve a escribir.
        pdfPassword = ""
        continueFileBatch(password: password)
    }

    private func skipLockedFile() {
        pdfPassword = ""
        fileBatch?.skipLockedFile()
        continueFileBatch(password: nil)
    }

    private func finishFileBatch(_ batch: ImageFileBatch) {
        fileBatch = nil
        pdfPassword = ""
        let sharedLeftOut = sharedFilesLeftOut
        sharedFilesLeftOut = 0
        guard !batch.images.isEmpty else {
            // Solo se saltó la contraseña: no falló nada, se vuelve a elegir.
            if batch.unreadableFiles == 0, batch.skippedLockedFiles > 0 {
                phase = .choose
            } else {
                phase = .failure(.unreadableFile)
            }
            return
        }
        startReading(
            batch.images, documentPages: batch.documentPages, pageDocuments: batch.pageDocuments,
            pagesLeftOut: batch.pagesLeftOut, sharedPhotosLeftOut: sharedLeftOut)
    }

    /// Una foto compartida desde otra app (o soltada en el iPad) llega ya elegida: se lee directamente. Varias compartidas
    /// de una vez llegan como una tanda (`SharedImageBatch`): la URL es una de ellas y aquí se leen todas, como una
    /// selección múltiple de Fotos. Lo soltado que no se pudo abrir llega como su fallo (`ReceiptDropHandler`) y se
    /// enseña sin pasar por elegir.
    private func checkForSharedImage() {
        if let failure = navigation.pendingImageEntryFailure {
            navigation.pendingImageEntryFailure = nil
            phase = .failure(failure)
            return
        }
        guard let url = navigation.pendingSharedImageURL else { return }
        navigation.pendingSharedImageURL = nil
        let batch = SharedContainerService.pendingImageBatch(containing: url)
        guard batch.count > 1 else {
            readSharedFile(url)
            return
        }
        // Varios archivos soltados en el iPad pueden traer PDFs (UX 2.2 · L15-12): esos se leen como los de Archivo, cada
        // página una foto, hasta el tope de la tanda. Las fotos compartidas desde otra app siguen el camino de abajo.
        if batch.contains(where: { Self.isPDF($0) }) {
            readSharedFiles(batch)
            return
        }
        // Las fotos se reducen fuera del hilo principal: una tanda de diez grandes congelaba la pantalla (YALA-IOS-B).
        Task {
            var loaded: [UIImage] = []
            let maxEdge = PhotoIntake.currentIntakeMaxEdge()
            for member in batch {
                do {
                    let data = try Data(contentsOf: member)
                    if let image = await PhotoIntake.imageOffMainActor(from: data, maxEdge: maxEdge) {
                        loaded.append(image)
                    }
                } catch {
                    #if DEBUG
                    print("ImageSelectionView: Error loading shared image \(member.lastPathComponent): \(error)")
                    #endif
                }
                SharedContainerService.removePendingImage(at: member)
            }
            guard !loaded.isEmpty else {
                phase = .failure(.unreadable)
                return
            }
            startReading(loaded, sharedPhotosLeftOut: SharedImageBatch.leftOutCount(for: url))
        }
    }

    /// Una tanda soltada con algún PDF: fotos y PDF juntos, por el mismo camino que varios archivos elegidos en Archivo.
    private func readSharedFiles(_ urls: [URL]) {
        var files: [ImageFileBatch.File] = []
        for member in urls {
            do {
                let data = try Data(contentsOf: member)
                files.append(Self.isPDF(member) ? .pdf(data) : .image(data))
            } catch {
                #if DEBUG
                print("ImageSelectionView: Error loading dropped file \(member.lastPathComponent): \(error)")
                #endif
            }
            SharedContainerService.removePendingImage(at: member)
        }
        sharedFilesLeftOut = urls.first.map(SharedImageBatch.leftOutCount(for:)) ?? 0
        openFiles(files)
    }

    /// Un solo fichero compartido o soltado: una foto, o un PDF que se trocea aquí.
    private func readSharedFile(_ url: URL) {
        do {
            let data = try Data(contentsOf: url)
            SharedContainerService.removePendingImage(at: url)
            // Un PDF soltado en el iPad llega tal cual: se trocea aquí, donde se puede pedir su contraseña.
            if Self.isPDF(url) {
                openFiles([.pdf(data)])
                return
            }
            guard let image = PhotoIntake.image(from: data, maxEdge: PhotoIntake.currentIntakeMaxEdge()) else {
                phase = .failure(.unreadable)
                return
            }
            startReading([image], sharedPhotosLeftOut: SharedImageBatch.leftOutCount(for: url))
        } catch {
            SharedContainerService.removePendingImage(at: url)
            #if DEBUG
            print("ImageSelectionView: Error loading shared image: \(error)")
            #endif
            phase = .failure(.unreadable)
        }
    }

    // MARK: - Leer

    private func startReading(
        _ batch: [UIImage],
        documentPages pages: Set<ObjectIdentifier> = [],
        pageDocuments documents: [ObjectIdentifier: Int] = [:],
        pagesLeftOut leftOut: Int = 0,
        sharedPhotosLeftOut sharedLeftOut: Int = 0
    ) {
        guard !batch.isEmpty else { return }
        if appendsNextRead, !drafts.isEmpty {
            appendsNextRead = false
            images += batch
            documentPages.formUnion(pages)
            // Los PDF de esta tanda se numeran detrás de los de antes: un reintento no mezcla dos documentos.
            let offset = (pageDocuments.values.max() ?? -1) + 1
            pageDocuments.merge(documents.mapValues { $0 + offset }) { _, new in new }
            pagesLeftOut += leftOut
            sharedPhotosLeftOut += sharedLeftOut
            saveFailed = false
            // Sin red, la lectura falla foto a foto y vuelve a lo leído con el aviso de las que no se leyeron.
            beginReading(batch, appending: true)
            return
        }
        appendsNextRead = false
        images = batch
        documentPages = pages
        pageDocuments = documents
        pagesLeftOut = leftOut
        sharedPhotosLeftOut = sharedLeftOut
        failedImages = []
        failedReasons = []
        drafts = []
        registeredInGroup = []
        saveFailed = false
        guard networkMonitor.isConnected else {
            readingImages = batch
            phase = .failure(.noConnection)
            return
        }
        beginReading(batch, appending: false)
    }

    /// Tras comprar Pro desde «Ver Yala Pro» con el cupo de prueba agotado: si la lectura entera se paró, se elige otra
    /// foto; si quedaron fotos fuera, se leen esas (UX 2.2 · L17-9).
    private func continueAfterProUnlock() {
        if case .failure = phase {
            chooseAnother()
        } else {
            retryFailedPhotos()
        }
    }

    /// Reintenta solo las que fallaron, sin perder lo ya leído.
    private func retryFailedPhotos() {
        guard !failedImages.isEmpty else { return }
        // Sin red no se calla: la lectura falla igual y vuelve a lo leído con las mismas fotos avisadas.
        beginReading(failedImages, appending: true)
    }

    private func beginReading(_ batch: [UIImage], appending: Bool) {
        readingImages = batch
        readingIndex = 0
        phase = .reading
        readTask?.cancel()
        readTask = Task {
            await read(batch, appending: appending)
        }
    }

    /// Cancelar la primera lectura cierra la hoja; cancelar un reintento vuelve a lo ya leído.
    private func cancelReading() {
        readTask?.cancel()
        readTask = nil
        if drafts.isEmpty {
            dismiss()
        } else {
            phase = .review
        }
    }

    private func read(_ batch: [UIImage], appending: Bool) async {
        // Telemetría propia: «usó esta función» (uno al día). Cuenta el intento, salga o no la lectura.
        MetricsService.used(.leerFoto)
        // Foto de los pendientes ANTES de crear los nuevos, para que el auto-insert de SwiftData no se cuele en la
        // deduplicación.
        let existingDrafts = fetchPendingDrafts()
        var outcomes: [ImageReadOutcome] = []
        // Por posición en la tanda: las páginas de un PDF se convierten en borradores al final, todas juntas.
        var draftsByIndex: [Int: [InboxDraft]] = [:]
        // Las páginas de PDF leídas, a la espera de heredar la moneda de su documento (card YAL-85).
        var documentReads: [(index: Int, document: Int, response: VisionResponse?)] = []
        var failed: [UIImage] = []
        var reasons: [ImageEntryFailure] = []
        var skipReason: ImageEntryFailure?

        func fail(_ image: UIImage, _ failure: ImageEntryFailure) {
            outcomes.append(.failed(failure))
            failed.append(image)
            reasons.append(failure)
            if skipReason == nil, ImageEntryFlowLogic.skipsRemainingReads(after: failure) { skipReason = failure }
        }

        for (index, image) in batch.enumerated() {
            readingIndex = index
            // Sin cupo (de prueba o del día), las siguientes fallarían igual: no se piden.
            if let skipReason {
                fail(image, skipReason)
                continue
            }
            do {
                if let document = pageDocuments[ObjectIdentifier(image)], !usesUITestImageProfile {
                    let response = try await visionResponse(for: image)
                    guard !Task.isCancelled else { return }
                    documentReads.append((index, document, response))
                    continue
                }
                let found = try await analyze(image, index: index)
                guard !Task.isCancelled else { return }
                if found.isEmpty {
                    // Una página de PDF sin movimientos (portada, condiciones) no es un fallo que avisar.
                    if documentPages.contains(ObjectIdentifier(image)) {
                        outcomes.append(.empty)
                    } else {
                        fail(image, .noAmount)
                    }
                } else {
                    outcomes.append(.read)
                    draftsByIndex[index] = found
                }
            } catch let error as VisionError {
                guard !Task.isCancelled else { return }
                #if DEBUG
                print("ImageSelectionView: Error reading photo \(index + 1): \(error)")
                #endif
                if let detail = ImageEntryFlowLogic.canaryDetail(for: error) {
                    MetricsService.canaryOnce(.aiEntryReadFailed, key: detail, detail: detail)
                }
                fail(image, ImageEntryFlowLogic.failure(for: error, isConnected: networkMonitor.isConnected))
            } catch {
                guard !Task.isCancelled else { return }
                #if DEBUG
                print("ImageSelectionView: Error reading photo \(index + 1): \(error)")
                #endif
                fail(image, ImageEntryFlowLogic.failure(forUnknownErrorWhenConnected: networkMonitor.isConnected))
            }
        }

        // Las páginas de cada PDF, con la moneda que escribe una de ellas en las que volvieron sin ella: sin moneda, el
        // borrador no casa con ninguna cuenta (card YAL-85, `PDFPageImport.inheritingCurrencyPerDocument`).
        let readPages = documentReads.compactMap { read in read.response.map { (read.index, read.document, $0) } }
        let inherited = PDFPageImport.inheritingCurrencyPerDocument(readPages.map { (document: $0.1, response: $0.2) })
        for (page, response) in zip(readPages, inherited) {
            let found = remember(VisionDraftFactory.makeDraftsWithAccountChoice(
                from: response, rawText: nil, context: modelContext))
            outcomes.append(found.isEmpty ? .empty : .read)
            draftsByIndex[page.0] = found
        }
        // Una página sin movimientos (portada, condiciones) no es un fallo que avisar.
        outcomes.append(contentsOf: Array(repeating: .empty, count: documentReads.count - readPages.count))
        let readDrafts = draftsByIndex.keys.sorted().flatMap { draftsByIndex[$0] ?? [] }

        switch ImageEntryFlowLogic.result(for: outcomes) {
        case .failure(let failure):
            if appending {
                // El reintento volvió a fallar: lo leído sigue ahí, con las mismas fotos avisadas.
                failedImages = failed
                failedReasons = reasons
                phase = .review
            } else {
                phase = .failure(failure)
            }
        case .review:
            guard let shown = insert(readDrafts, existing: existingDrafts) else {
                phase = appending ? .review : .failure(.saveFailed)
                saveFailed = appending
                return
            }
            // Al sumar, lo que ya se enseñaba no se repite (la deduplicación puede devolverlo).
            let combined = appending
                ? EstoLeiLogic.appended(drafts, shown, id: { $0.persistentModelID })
                : shown
            // La práctica guiada es de UN registro: se revisa el primero; los demás quedan en la Bandeja.
            drafts = isSetupTrial ? Array(combined.prefix(1)) : combined
            applyCuentaSola(appending: appending)
            if isSetupTrial, combined.count > 1 { onCourtesyExtraDrafts?(combined.dropFirst().map(\.persistentModelID)) }
            failedImages = failed
            failedReasons = reasons
            phase = .review
            DS.Haptic.success()
        }
    }

    /// Inserta los nuevos y devuelve lo que se enseña. Si todos parecen duplicados de borradores que ya esperaban en la
    /// Bandeja, se enseñan ESOS (ya insertados): aprobar uno transitorio dejaría un registro duplicado. `nil` si no se
    /// pudo guardar.
    private func insert(_ newDrafts: [InboxDraft], existing: [InboxDraft]) -> [InboxDraft]? {
        let unique = DraftDeduplicationService.deduplicate(newDrafts: newDrafts, existingDrafts: existing)
        if unique.isEmpty {
            return existing.filter { old in newDrafts.contains { DraftDeduplicationService.isDuplicate($0, old) } }
        }
        for draft in unique {
            modelContext.insert(draft)
        }
        do {
            try modelContext.save()
            return unique
        } catch {
            #if DEBUG
            print("ImageSelectionView: Error saving drafts: \(error)")
            #endif
            return nil
        }
    }

    /// Lee una foto con el servicio de imagen: los borradores que trae, sin insertar. Vacío si no trae importes.
    private func analyze(_ image: UIImage, index: Int) async throws -> [InboxDraft] {
        #if DEBUG
        if let profile = UITestHooks.imageResult {
            // `trial-used-up`: el gateway contesta que el cupo de prueba de fotos se agotó (403 yala_trial_exhausted).
            if profile == "trial-used-up" { throw VisionError.networkError(ProxyErrorMapper.trialExhaustedResponse()) }
            // `busy` / `daily-limit`: el gateway contesta 429 por ráfaga o por cupo del día (card vv0k).
            if profile == "busy" { throw VisionError.networkError(ProxyErrorMapper.quotaResponse(type: "yala_quota_burst")) }
            if profile == "daily-limit" { throw VisionError.networkError(ProxyErrorMapper.quotaResponse(type: "yala_quota_daily")) }
            return try await uiTestDrafts(profile, index: index)
        }
        #endif
        guard let response = try await visionResponse(for: image) else { return [] }
        return remember(VisionDraftFactory.makeDraftsWithAccountChoice(from: response, rawText: nil, context: modelContext))
    }

    /// Lo que el servicio de imagen lee en una foto, o `nil` si no trae importes.
    private func visionResponse(for image: UIImage) async throws -> VisionResponse? {
        let response = try await imageVisionService.analyze(
            image: image, currency: visionCurrencyContext(), accounts: accountsForVision())
        guard !response.transactions.isEmpty, response.imageType != "unknown" else { return nil }
        return response
    }

    /// Con un perfil de imagen de XCUITest, las páginas se leen como siempre (borradores de prueba por foto).
    private var usesUITestImageProfile: Bool {
        #if DEBUG
        return UITestHooks.imageResult != nil
        #else
        return false
        #endif
    }

    /// Las cuentas que la IA de la foto puede proponer, con sus reglas: en la nube, o en iCloud privado con el permiso de
    /// voz y foto aceptado en su versión que lo dice (`CuentaSolaAlLeerPeticion.Envio.foto`).
    private func accountsForVision() -> [CuentaSolaAlLeerPeticion.Cuenta] {
        let envio = CuentaSolaAlLeerPeticion.Envio.foto(
            isCloud: CloudSyncFlags.storageMode == .cloud,
            hasCurrentProcessingConsent: appPreferences.hasCurrentAIDataConsent)
        guard envio != .nada else { return [] }
        let candidates = DraftBuilder.cuentaSolaCandidates(in: DraftBuilder.fetchActiveAccounts(context: modelContext))
        return CuentaSolaAlLeerPeticion.cuentas(from: candidates, envio: envio)
    }

    /// Guarda la elección de cuenta de cada borrador leído hasta saber cuáles se enseñan.
    private func remember(_ made: [(draft: InboxDraft, eleccion: CuentaSolaAlLeer.Eleccion)]) -> [InboxDraft] {
        for item in made { cuentaSolaLeidas[ObjectIdentifier(item.draft)] = item.eleccion }
        return made.map(\.draft)
    }

    /// Pasa a la hoja la elección de los borradores que se enseñan. La línea de «por qué» sale en los elegidos solos
    /// mientras la persona no la haya visto tres veces (`AppPreferences.cuentaSolaPorqueVeces`). Una lectura nueva que
    /// no se añade empieza de cero: un borrador soltado puede dejar su identidad a otro.
    private func applyCuentaSola(appending: Bool) {
        let shown = Set(drafts.map { ObjectIdentifier($0) })
        var hoja = CuentaSolaAlLeerHoja()
        if appending {
            hoja.elecciones = cuentaSola.elecciones.filter { shown.contains($0.key) }
            hoja.conPorque = cuentaSola.conPorque.intersection(shown)
            hoja.recordadas = cuentaSola.recordadas.filter { shown.contains($0.key) }
            hoja.descartadas = cuentaSola.descartadas.intersection(shown)
        }
        for draft in drafts {
            let id = ObjectIdentifier(draft)
            guard hoja.elecciones[id] == nil, let eleccion = cuentaSolaLeidas[id] else { continue }
            hoja.elecciones[id] = eleccion
            if case .sola = eleccion.resultado,
               CuentaSolaAlLeer.muestraPorque(vecesMostrada: appPreferences.cuentaSolaPorqueVeces) {
                hoja.conPorque.insert(id)
                appPreferences.cuentaSolaPorqueVeces += 1
            }
        }
        cuentaSolaLeidas = [:]
        cuentaSola = hoja
    }

    /// Las divisas del usuario para la lectura: la principal (decide qué es un «$» a secas) y las de sus cuentas activas.
    private func visionCurrencyContext() -> VisionCurrencyContext {
        let main = appPreferences.defaultCurrencyCode.rawValue
        let descriptor = FetchDescriptor<Account>(
            predicate: #Predicate<Account> { account in account.isArchived == false && account.isSystemAccount == false }
        )
        do {
            let codes = try modelContext.fetch(descriptor).map(\.currencyCode)
            var seen = Set<String>()
            return VisionCurrencyContext(mainCurrency: main, accountCurrencies: codes.filter { seen.insert($0).inserted })
        } catch {
            #if DEBUG
            print("ImageSelectionView: Error fetching account currencies: \(error)")
            #endif
            return VisionCurrencyContext(mainCurrency: main, accountCurrencies: [])
        }
    }

    /// «Otra foto»: con lo leído a la vista, se elige otra y lo que se lea se SUMA a la hoja (recorrido A, paso 4): ya no
    /// se borra nada, así que no hay que preguntar (sustituye a la decisión 81 de la revisión 2.3 en esta hoja). Desde un
    /// fallo, sin nada leído, vuelve a elegir como siempre.
    private func otherPhotoTapped() {
        if phase == .review, !drafts.isEmpty {
            autoCloseTask?.cancel()
            isClosingAlone = false
            appendsNextRead = true
            phase = .choose
        } else {
            chooseAnother()
        }
    }

    /// ‹ desde «Elegir» con lo leído esperando: vuelve sin leer nada.
    private func backToReview() {
        appendsNextRead = false
        fileBatch = nil
        pdfPassword = ""
        phase = .review
    }

    // MARK: - «Dividir una boleta»

    /// Con «Listo» la persona terminó: volver a la hoja de foto no tiene sentido. Cerrada con la X o deslizando, se vuelve.
    private func dividirBoletaClosed() {
        guard dividirBoletaFinished else { return }
        dividirBoletaFinished = false
        dismiss()
    }

    // MARK: - «Ver todo»

    /// El editor completo del borrador, empujado dentro de esta hoja (opción A).
    private func openEditor(_ draft: InboxDraft) {
        autoCloseTask?.cancel()
        isClosingAlone = false
        dsWithAnimation(reduceMotion) {
            editingDraft = draft
        }
    }

    /// ‹ del editor (o lo que lo cierra: guardar, descartar, pasar a un grupo). Si el borrador se borró, sin animación:
    /// el editor saliente no puede volver a pintarse con un modelo borrado (`swiftui-ds.md`, modelos borrados).
    private func closeEditor() {
        let deleted = editingDraft.map { $0.isDeleted || $0.modelContext == nil } ?? false
        if deleted || reduceMotion {
            editingDraft = nil
        } else {
            withAnimation(.easeInOut(duration: 0.25)) {
                editingDraft = nil
            }
        }
        afterDetails()
    }

    /// «Otra foto» desde un fallo: lo pendiente de esta vez se descarta —si se quedara, la Bandeja acabaría con el mismo gasto dos
    /// veces— y se vuelve a elegir. Lo ya guardado no se toca.
    private func chooseAnother() {
        let pending = pendingDrafts
        for draft in pending {
            modelContext.delete(draft)
        }
        if !pending.isEmpty {
            do {
                try modelContext.save()
            } catch {
                #if DEBUG
                print("ImageSelectionView: Error discarding drafts: \(error)")
                #endif
            }
        }
        drafts = []
        registeredInGroup = []
        images = []
        readingImages = []
        failedImages = []
        failedReasons = []
        documentPages = []
        pagesLeftOut = 0
        sharedPhotosLeftOut = 0
        fileBatch = nil
        pdfPassword = ""
        saveFailed = false
        phase = .choose
    }

    // MARK: - Guardar

    /// Aprueba los pendientes por el mismo camino que la Bandeja: transacción, memoria del comercio, widgets y avisos de
    /// presupuesto. Si uno falla, los anteriores ya quedaron guardados y el resto sigue pendiente.
    private func saveAll() {
        saveFailed = false
        DraftService.shared.setContext(modelContext)
        for draft in draftsToSave {
            do {
                let transaction = try DraftService.shared.approveDraft(draft, currencyConverter: currencyConverter)
                reportTrial(id: transaction.persistentModelID, name: draft.note, kind: .transaction)
            } catch {
                #if DEBUG
                print("ImageSelectionView: Error approving draft: \(error)")
                #endif
                saveFailed = true
                break
            }
        }
        if !saveFailed {
            DS.Haptic.success()
        }
        closeIfEverythingIsSaved()
    }

    /// Con todo guardado y nada más que avisar, la hoja enseña «Guardado» un instante y se cierra sola, sin «Listo»
    /// (encargo «X nativa en la hoja de foto», 2026-11-17). Con algo pendiente o un error, se queda abierta.
    private func closeIfEverythingIsSaved() {
        let state = ImageEntryAutoCloseLogic.State(
            draftCount: rowCount,
            savedCount: DraftGroupConversionReviewLogic.savedCount(
                approved: drafts.filter { $0.status == .approved }.count, registeredInGroup: registeredInGroup.count),
            saveFailed: saveFailed,
            failedPhotos: failedImages.count,
            leftOut: pagesLeftOut + sharedPhotosLeftOut + sharedFilesLeftOut
        )
        guard phase == .review, ImageEntryAutoCloseLogic.closesAfterSaving(state) else { return }
        autoCloseTask?.cancel()
        isClosingAlone = true
        autoCloseTask = Task { @MainActor in
            do {
                try await Task.sleep(for: ImageEntryAutoCloseLogic.delay)
            } catch {
                return
            }
            guard phase == .review, allSaved, editingDraft == nil else {
                isClosingAlone = false
                return
            }
            dismiss()
        }
    }

    /// Tras el formulario de grupo: el borrador convertido sale marcado como guardado (de su copia: el borrador ya no
    /// está) y el aviso dice adónde fue. Si era el último pendiente, la hoja se cierra como al guardar. Cancelado, nada.
    private func afterGroupConversion(_ outcome: DraftGroupConversionOutcome?) {
        if let registered = outcome?.registered {
            let ids = DraftGroupConversionReviewLogic.registered(registeredInGroup.map(\.id), adding: registered.id)
            if ids.count > registeredInGroup.count { registeredInGroup.append(registered) }
        }
        afterDetails()
        if let group = outcome?.group {
            DraftGroupConversion.announce(group, navigation: navigation) { dismiss() }
        }
    }

    /// Al volver del formulario completo: si allí se aprobó, la fila ya sale guardada. Si se rechazó o se borró, sale
    /// de la lista; y si no queda ninguno, la hoja ya no tiene nada que enseñar.
    private func afterDetails() {
        // Tras guardar el borrado, `isDeleted` vuelve a `false` y el modelo se queda sin contexto: se miran los dos, y
        // antes de leer nada más del borrador (leer uno borrado aborta en el teléfono).
        drafts.removeAll { $0.isDeleted || $0.modelContext == nil || $0.status == .rejected }
        if let approved = drafts.first(where: { $0.status == .approved }), let transaction = approved.approvedTransaction {
            reportTrial(id: transaction.persistentModelID, name: approved.note, kind: .transaction)
        }
        if DraftGroupConversionReviewLogic.closesEmpty(drafts: drafts.count, registeredInGroup: registeredInGroup.count),
           phase == .review {
            dismiss()
            return
        }
        // Si el último pendiente se guardó desde el formulario completo, cuenta igual que «Guardar».
        if allSaved {
            closeIfEverythingIsSaved()
        }
    }

    // MARK: - Práctica guiada y cierre

    private func reportTrial(id: PersistentIdentifier, name: String, kind: PracticeItemKind, others: [PersistentIdentifier] = []) {
        guard let callback = onSetupTrialCompleted, !trialReported else { return }
        trialReported = true
        callback(id, name, kind, others)
    }

    /// Al cerrar: corta lo que se estuviera leyendo y, en la práctica guiada, da el paso por cumplido con el borrador
    /// que quedó en la Bandeja.
    private func openManualEntryFromProGate() {
        manualEntryReturnsToReview = phase == .review
        showManualEntry = true
    }

    /// Tras el formulario a mano se cierra la hoja, como siempre; si se abrió con lo leído a la vista, se vuelve ahí.
    private func manualEntryClosed() {
        if manualEntryReturnsToReview {
            manualEntryReturnsToReview = false
        } else {
            dismiss()
        }
    }

    private func tearDown() {
        autoCloseTask?.cancel()
        autoCloseTask = nil
        // Cerrar sin guardar: lo leído queda en la Bandeja, y el aviso lo dice con «Ver» (recorrido A, paso 5).
        if EstoLeiLogic.showsInboxNoticeOnClose(pendingCount: pendingDrafts.count, isSetupTrial: isSetupTrial) {
            EstoLeiInboxNotice.show(message: L10n.EstoLei.inboxNoticePhoto)
        }
        readTask?.cancel()
        readTask = nil
        fileBatch = nil
        pdfPassword = ""
        let pending = pendingDrafts
        if let first = pending.first {
            reportTrial(
                id: first.persistentModelID,
                name: first.note,
                kind: .draft,
                others: pending.dropFirst().map(\.persistentModelID)
            )
        }
    }

    private func fetchPendingDrafts() -> [InboxDraft] {
        let descriptor = FetchDescriptor<InboxDraft>(
            predicate: #Predicate<InboxDraft> { draft in
                draft.statusRaw == "pending"
            }
        )
        do {
            return try modelContext.fetch(descriptor)
        } catch {
            #if DEBUG
            print("ImageSelectionView: Error fetching pending drafts: \(error)")
            #endif
            return []
        }
    }

    // MARK: - Seam de XCUITest

    #if DEBUG
    /// `-uitest-image-result`: las fotos que «elige» Fotos son los recibos de ejemplo de la práctica guiada, o la de
    /// `-uitest-image-file` si la hay y se pide una sola.
    private func uiTestImages() -> [UIImage] {
        let names = ["ExampleImages/example-receipt-es", "ExampleImages/example-bank-alert-es"]
        let count = ["two", "partial"].contains(UITestHooks.imageResult ?? "") ? 2 : 1
        if count == 1, let path = UITestHooks.imageFile {
            if let image = UIImage(contentsOfFile: path) { return [image] }
            print("ImageSelectionView: Error: -uitest-image-file no se pudo leer: \(path)")
        }
        return names.prefix(count).compactMap { UIImage(named: $0) }
    }

    /// Lo que la hoja «lee» sin red, resuelto contra los datos sembrados para que la cuenta y la subcategoría casen.
    private func uiTestDrafts(_ profile: String, index: Int) async throws -> [InboxDraft] {
        // Lo bastante para que la fase «Leyendo» se vea y XCUITest, que sondea a ~1 s, la alcance.
        try await Task.sleep(for: .milliseconds(2500))
        switch profile {
        case "none":
            return []
        case "partial" where index == 1:
            throw VisionError.invalidResponse
        case "pages-trial" where index > 0:
            // El cupo de prueba se acaba tras la primera página.
            throw VisionError.networkError(ProxyErrorMapper.trialExhaustedResponse())
        default:
            break
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        let today = formatter.string(from: Date.now)
        if profile == "many" {
            return uiTestManyDrafts(formatter: formatter)
        }
        if CuentaSolaAlLeerUITestPerfil.handles(profile) {
            return uiTestCuentaSolaDrafts(profile, today: today)
        }
        let isFirst = index == 0
        // `pages`: un movimiento distinto por página, para que la deduplicación no junte dos páginas en uno.
        let perPage = profile.hasPrefix("pages")
        // Comercio y total en el idioma de la app: el recibo de la ficha de cada idioma (en español, el de siempre).
        let transaction = VisionTransaction(
            amount: perPage ? -Double(10 + index) : (isFirst ? -L10n.UITestDemo.Photo.receiptTotal : -22),
            date: today,
            merchant: perPage
                ? L10n.UITestDemo.Photo.page(index + 1)
                : (isFirst ? L10n.UITestDemo.Photo.merchant : L10n.UITestDemo.Photo.secondMerchant),
            note: nil,
            currency: uiTestAccountCurrency()
        )
        let response = VisionResponse(
            imageType: "receipt",
            transactions: [transaction],
            confidence: VisionConfidence(overall: 1, imageType: 1)
        )
        let made = VisionDraftFactory.makeDrafts(from: response, rawText: nil, context: modelContext)
        // Con varias cuentas en la divisa (la semilla `ficha`) la regla real no elige; la demo va a la corriente.
        if let currency = transaction.currency, made.contains(where: { $0.account == nil }) {
            let account = UITestDemoAccountLogic.account(for: .photo, among: uiTestActiveAccounts(), currencyCode: currency)
            for draft in made where draft.account == nil {
                draft.account = account
                if account != nil { draft.needsUserInput.removeAll { $0 == DraftInputRequirement.account } }
            }
        }
        if profile != "incomplete" {
            // La segunda foto es la del taxi: va a su subcategoría de transporte, no a la de la comida.
            let subcategory = uiTestExpenseSubcategory(isTaxi: !perPage && !isFirst)
            for draft in made where draft.subcategory == nil {
                draft.subcategory = subcategory
                draft.needsUserInput.removeAll { $0 == DraftInputRequirement.subcategory }
            }
        }
        return made
    }

    /// `cuenta-sola*`: un recibo con medio de pago (y la cuenta que diría la IA). La cuenta la elige la escalera real; la
    /// subcategoría se rellena como en el perfil de siempre.
    private func uiTestCuentaSolaDrafts(_ profile: String, today: String) -> [InboxDraft] {
        let lectura = CuentaSolaAlLeerUITestPerfil.lectura(profile, context: modelContext)
        let transaction = VisionTransaction(
            amount: -L10n.UITestDemo.Photo.receiptTotal, date: today, merchant: L10n.UITestDemo.Photo.merchant, note: nil,
            currency: uiTestAccountCurrency(), payment: lectura.payment, account: lectura.account)
        let response = VisionResponse(
            imageType: "receipt", transactions: [transaction], confidence: VisionConfidence(overall: 1, imageType: 1))
        let made = remember(VisionDraftFactory.makeDraftsWithAccountChoice(from: response, rawText: nil, context: modelContext))
        let subcategory = uiTestExpenseSubcategory(isTaxi: false)
        for draft in made where draft.subcategory == nil {
            draft.subcategory = subcategory
            draft.needsUserInput.removeAll { $0 == DraftInputRequirement.subcategory }
        }
        return made
    }

    /// `many`: un estado de cuenta con siete movimientos en cuatro días y cuatro categorías, dos sin categoría, para la
    /// hoja de varios registros (resumen, selección y agrupado por día).
    private func uiTestManyDrafts(formatter: DateFormatter) -> [InboxDraft] {
        let calendar = Calendar.current
        func day(_ offset: Int) -> String {
            formatter.string(from: calendar.date(byAdding: .day, value: -offset, to: Date.now) ?? Date.now)
        }
        let currency = uiTestAccountCurrency()
        let rows: [(String, Double, Int, [String])] = [
            ("Wong", 83.47, 0, ["Supermercado"]), ("Starbucks", 6.25, 0, ["Café", "Restaurante"]), ("Uber", 18.90, 1, []),
            ("Netflix", 15.49, 1, ["Streaming", "Suscrip"]), ("Primax", 52.10, 2, ["Gasolina", "Combustible"]),
            ("Ladislao Bal", 5.00, 3, []), ("Warda", 67.50, 3, ["Supermercado"]),
        ]
        let response = VisionResponse(
            imageType: "list",
            transactions: rows.map {
                VisionTransaction(amount: -$0.1, date: day($0.2), merchant: $0.0, note: nil, currency: currency)
            },
            confidence: VisionConfidence(overall: 1, imageType: 1)
        )
        let made = VisionDraftFactory.makeDrafts(from: response, rawText: nil, context: modelContext)
        let account = currency.flatMap {
            UITestDemoAccountLogic.account(for: .photo, among: uiTestActiveAccounts(), currencyCode: $0)
        }
        let pool = uiTestSubcategoriesByCategory()
        for (draft, row) in zip(made, rows) {
            if draft.account == nil, let account {
                draft.account = account
                draft.needsUserInput.removeAll { $0 == DraftInputRequirement.account }
            }
            draft.subcategory = row.3.lazy.compactMap { prefix in pool.first { $0.name.hasPrefix(prefix) } }.first
            if draft.subcategory != nil {
                draft.needsUserInput.removeAll { $0 == DraftInputRequirement.subcategory }
            }
        }
        return made
    }

    /// Las subcategorías de gasto visibles, en orden de nombre.
    private func uiTestSubcategoriesByCategory() -> [Subcategory] {
        let descriptor = FetchDescriptor<Subcategory>(sortBy: [SortDescriptor(\.name)])
        do {
            return try modelContext.fetch(descriptor).filter { $0.isVisible && !$0.safeCategory.isIncome }
        } catch {
            print("ImageSelectionView: Error fetching subcategories for the UI-test seam: \(error)")
            return []
        }
    }

    private func uiTestActiveAccounts() -> [Account] {
        do {
            return try modelContext.fetch(FetchDescriptor<Account>())
        } catch {
            print("ImageSelectionView: Error fetching accounts for the UI-test seam: \(error)")
            return []
        }
    }

    private func uiTestAccountCurrency() -> String? {
        let descriptor = FetchDescriptor<Account>(
            predicate: #Predicate<Account> { account in account.isArchived == false && account.isSystemAccount == false },
            sortBy: [SortDescriptor(\.name)]
        )
        do {
            let codes = try modelContext.fetch(descriptor).map(\.currencyCode)
            let preferred = appPreferences.defaultCurrencyCode.rawValue
            return codes.contains(preferred) ? preferred : codes.first
        } catch {
            print("ImageSelectionView: Error fetching accounts for the UI-test seam: \(error)")
            return nil
        }
    }

    private func uiTestExpenseSubcategory(isTaxi: Bool) -> Subcategory? {
        let descriptor = FetchDescriptor<Subcategory>(sortBy: [SortDescriptor(\.name)])
        do {
            let expense = try modelContext.fetch(descriptor).filter { $0.isVisible && !$0.safeCategory.isIncome }
            let food = expense.first { $0.name.hasPrefix("Restaurant") } ?? expense.first
            guard isTaxi else { return food }
            let name = UITestDemoSubcategoryLogic.taxiSubcategory(among: expense.map(\.name), fallback: food?.name)
            return expense.first { $0.name == name } ?? food
        } catch {
            print("ImageSelectionView: Error fetching subcategories for the UI-test seam: \(error)")
            return nil
        }
    }
    #endif
}

/// La foto mientras se lee: una línea del color del tema la recorre de arriba abajo. Sin movimiento si el usuario lo
/// pidió reducido.
private struct ImageReadingPhoto: View {
    let image: UIImage
    let accent: Color
    let reduceMotion: Bool

    @State private var sweepDown = false

    var body: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFit()
            .frame(maxHeight: 190) // A11Y-DT: la foto que se está leyendo
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
            .overlay {
                if !reduceMotion {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(accent)
                            .frame(height: 3)
                            .shadow(color: accent.opacity(0.8), radius: 8)
                            .offset(y: sweepDown ? proxy.size.height - 3 : 0)
                    }
                }
            }
            .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
            // La línea recorre la foto solo con la hoja a la vista y la app activa (encargo de trabas, 27-nov-2026; el
            // mismo molde que la captura de Grupos).
            .animation(sweepDown ? .easeInOut(duration: 1.6).repeatForever(autoreverses: true) : nil, value: sweepDown)
            .animaSoloVisible($sweepDown, si: !reduceMotion)
            .accessibilityHidden(true)
    }
}

#Preview {
    ImageSelectionView()
        .environment(SceneNavigation())
        .modelContainer(for: [InboxDraft.self, Account.self, Subcategory.self])
}

/// Publica en la ventana si la hoja está en «elige una foto» (`SceneNavigation.isImageEntryChoosing`): una foto
/// compartida puede cerrarla entonces y empezar la lectura (`SharedPhotoPanelSheetLogic`). En cualquier otra fase —una
/// contraseña a medias, una lectura, la revisión, un fallo— la foto espera a que se cierre.
private struct ImageEntryChoosingPublisher: ViewModifier {
    let isChoosing: Bool
    @Environment(SceneNavigation.self) private var navigation

    func body(content: Content) -> some View {
        content
            .onAppear { navigation.isImageEntryChoosing = isChoosing }
            .onChange(of: isChoosing) { _, choosing in navigation.isImageEntryChoosing = choosing }
            .onDisappear { navigation.isImageEntryChoosing = false }
    }
}
