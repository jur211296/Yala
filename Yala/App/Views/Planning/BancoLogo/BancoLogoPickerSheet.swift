//
//  BancoLogoPickerSheet.swift
//  Yala
//
//  Elegir el logo del banco de un préstamo (YAL-395, 12-dic-2026): los bancos del catálogo agrupados por país (el tuyo,
//  Perú, Latinoamérica y el mundo), con buscador, el banco que se sugiere por el nombre o la cuenta, y la foto propia
//  para el banco que no esté. Lo que se elige se guarda donde cualquier pago guarda su logo (`brandLogoID` y
//  `customLogoData`), así que la fila de Planificados lo pinta sin cambios (`PagoLogoComercio`). Sin logo, el icono de
//  siempre.
//
//  Molde: `MerchantLogoPickerSheet` (el selector de logo de cualquier pago). Igual que allí, elegir la foto abre el
//  ajuste (`PagoLogoPropioAjusteView`) y solo «Usar» la guarda; elegir cualquier otra opción quita la foto.
//

import PhotosUI
import SwiftUI

struct BancoLogoPickerSheet: View {
    /// Lo que guarda el préstamo: `nil` = el que case con el nombre, `SubscriptionBrandCatalog.noneID` = sin logo, o el
    /// id del banco elegido.
    @Binding var brandLogoID: String?
    /// La foto propia del préstamo (`ScheduledPayment.customLogoData`): `nil` = sin foto.
    @Binding var customLogoData: Data?
    let paymentName: String
    /// El nombre de la cuenta de la que sale la cuota, para sugerir su banco.
    let accountName: String?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.yalaTheme) private var theme
    @State private var query = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var photoUnreadable = false
    @State private var photoToAdjust: PagoLogoPropioFotoParaAjustar?
    @State private var adjustOutcome: PagoLogoPropioAjusteDesenlace?

    private var automatic: PaymentLogo? { PaymentLogoResolver.automatic(name: paymentName) }

    private var sugerido: Merchant? {
        BancoLogoCatalogo.sugerido(nombre: paymentName, cuenta: accountName)
    }

    private var secciones: [BancoLogoCatalogo.Seccion] {
        BancoLogoCatalogo.secciones(BancoLogoCatalogo.bancos, region: Locale.current.region?.identifier,
                                    nombrePais: { Self.nombrePais($0) })
    }

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty {
                    inicio
                } else {
                    resultados
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle(BancoLogoText.titulo)
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) { dismiss() }
                }
            }
            .onChange(of: photoItem) { _, item in loadPhoto(item) }
            .sheet(item: $photoToAdjust, onDismiss: applyAdjustOutcome) { foto in
                PagoLogoPropioAjusteView(foto: foto, nombreDelPago: paymentName) { desenlace in
                    adjustOutcome = desenlace
                    photoToAdjust = nil
                }
            }
            .alert(PagoLogoPropioText.unreadable, isPresented: $photoUnreadable) {
                Button(L10n.Common.ok, role: .cancel) {}
            }
        }
        .yalaScreenBackground(.subtle)
    }

    // MARK: - Sin buscar

    @ViewBuilder
    private var inicio: some View {
        if let sugerido {
            Section {
                bancoRow(sugerido)
            } header: {
                Text(BancoLogoText.sugerido)
            }
        }
        ownPhotoSection
        Section {
            // Siempre que el nombre case con un banco: es la única forma de volver a que el logo siga al nombre.
            if let automatic {
                choiceRow(id: "banco_logo_option_auto", isSelected: customLogoData == nil && brandLogoID == nil) {
                    customLogoData = nil
                    brandLogoID = nil
                } label: {
                    SubscriptionBrandBadge(logo: automatic, diameter: DS.Icon.badgeSmall, isDecorative: true)
                    Text(L10n.Scheduled.logoAutoNamed(automatic.name))
                }
            }
            // Sin nada elegido no se marca nada: la fila dice «Elegir», no «Sin logo».
            choiceRow(id: "banco_logo_option_none",
                      isSelected: customLogoData == nil && brandLogoID == SubscriptionBrandCatalog.noneID) {
                customLogoData = nil
                brandLogoID = SubscriptionBrandCatalog.noneID
            } label: {
                Image(systemName: "circle.slash")
                    .frame(width: DS.Icon.badgeSmall)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(L10n.Scheduled.logoNone)
            }
        }
        ForEach(secciones) { seccion in
            Section {
                ForEach(seccion.bancos) { banco in
                    bancoRow(banco)
                }
            } header: {
                Text(seccion.pais.isEmpty ? BancoLogoText.otrosPaises : Self.nombrePais(seccion.pais))
            }
        }
    }

    // MARK: - Buscando

    @ViewBuilder
    private var resultados: some View {
        let busqueda = BancoLogoCatalogo.buscar(query, en: MerchantCatalog.sortedForPicking)
        if busqueda.bancos.isEmpty && busqueda.otros.isEmpty {
            ContentUnavailableView.search(text: query)
                .listRowBackground(Color.clear)
        }
        if !busqueda.bancos.isEmpty {
            Section {
                ForEach(busqueda.bancos) { banco in
                    bancoRow(banco, conPaises: true)
                }
            }
        }
        if !busqueda.otros.isEmpty {
            Section {
                ForEach(busqueda.otros) { comercio in
                    bancoRow(comercio)
                }
            } header: {
                Text(BancoLogoText.otros)
            }
        }
    }

    // MARK: - Filas

    private func bancoRow(_ banco: Merchant, conPaises: Bool = false) -> some View {
        choiceRow(id: "banco_logo_option_\(banco.id)",
                  isSelected: customLogoData == nil && brandLogoID == banco.id) {
            customLogoData = nil
            brandLogoID = banco.id
        } label: {
            SubscriptionBrandBadge(logo: PaymentLogo(merchant: banco), diameter: DS.Icon.badgeSmall, isDecorative: true)
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(verbatim: banco.name)
                if conPaises, !banco.countries.isEmpty {
                    Text(verbatim: banco.countries.map { Self.nombrePais($0) }.joined(separator: " · "))
                        .font(DS.Typography.caption)
                        .foregroundStyle(Color(.secondaryLabel))
                        .lineLimit(2)
                }
            }
        }
    }

    /// La foto propia: sin foto, «Usar una foto»; con foto, la foto elegida y «Cambiar» en la misma fila.
    private var ownPhotoSection: some View {
        Section {
            if let data = customLogoData, let image = PhotoIntake.image(from: data, maxEdge: PagoLogoPropioFoto.lado) {
                HStack(spacing: DS.Spacing.md) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: DS.Icon.badgeSmall, height: DS.Icon.badgeSmall)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(Color(.separator), lineWidth: 0.5))
                        .accessibilityHidden(true)
                    Text(PagoLogoPropioText.yourPhoto)
                        .foregroundStyle(Color(.label))
                    Image(systemName: "checkmark")
                        .font(DS.Typography.label)
                        .foregroundStyle(theme.accentText)
                        .accessibilityHidden(true)
                    Spacer(minLength: DS.Spacing.sm)
                    PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                        Text(PagoLogoPropioText.change)
                            .foregroundStyle(theme.accentText)
                    }
                    // Estilo propio: dos controles en una fila de `List` no pueden compartir la zona de toque.
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("banco_logo_photo_change")
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("banco_logo_option_photo")
                .accessibilityAddTraits(.isSelected)
            } else {
                PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                    HStack(spacing: DS.Spacing.md) {
                        Image(systemName: "photo.on.rectangle")
                            .frame(width: DS.Icon.badgeSmall)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text(PagoLogoPropioText.usePhoto)
                            .foregroundStyle(Color(.label))
                        Spacer(minLength: DS.Spacing.sm)
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("banco_logo_option_use_photo")
            }
        } header: {
            Text(PagoLogoPropioText.section)
        } footer: {
            Text(BancoLogoText.pieFoto)
        }
    }

    private func choiceRow<Label: View>(
        id: String,
        isSelected: Bool,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) -> some View {
        Button {
            action()
            DS.Haptic.selection()
            dismiss()
        } label: {
            HStack(spacing: DS.Spacing.md) {
                label()
                Spacer(minLength: DS.Spacing.sm)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(DS.Typography.label)
                        .foregroundStyle(theme.accentText)
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(Color(.label))
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    // MARK: - Foto propia

    /// Lee la foto elegida fuera del hilo principal (reducida al leerla, `PhotoIntake`) y abre la pantalla de ajuste.
    private func loadPhoto(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task {
            var read: UIImage?
            do {
                if let raw = try await item.loadTransferable(type: Data.self) {
                    read = await Self.read(raw)
                }
            } catch {
                #if DEBUG
                print("BancoLogoPickerSheet: Error: \(error)")
                #endif
            }
            photoItem = nil
            guard let read else {
                photoUnreadable = true
                DS.Haptic.error()
                return
            }
            adjustOutcome = nil
            photoToAdjust = PagoLogoPropioFotoParaAjustar(imagen: read)
        }
    }

    @concurrent
    private static func read(_ raw: Data) async -> UIImage? {
        PhotoIntake.image(from: raw, maxEdge: PagoLogoPropioFoto.ladoDeLectura)
    }

    /// Con «Usar», la foto recortada pasa a ser el logo del préstamo y el selector se cierra; con «Cancelar», nada cambia.
    private func applyAdjustOutcome() {
        defer { adjustOutcome = nil }
        guard let cambios = adjustOutcome?.cambios else { return }
        customLogoData = cambios.customLogoData
        brandLogoID = cambios.brandLogoID
        dismiss()
    }

    static func nombrePais(_ codigo: String) -> String {
        LanguageManager.resolved.locale.localizedString(forRegionCode: codigo) ?? codigo
    }
}
