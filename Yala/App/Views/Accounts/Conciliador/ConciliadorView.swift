//
//  ConciliadorView.swift
//  Yala
//
//  La hoja del conciliador de 2.4 (A1, decisión de Jürgen del 9-dic-2026): se abre desde la hoja de la cuenta, lee el
//  estado de cuenta de un mes con el mismo lector que «Empieza con tu último mes» y enseña qué falta para cuadrar.
//  El modelo lo guarda quien presenta la hoja (`AccountDetailSheet`) y descarta sus borradores en el `onDismiss`.
//

import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ConciliadorView: View {
    @Bindable var modelo: ConciliadorModelo

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(CurrencyConverter.self) private var currencyConverter

    @State private var eligePDF = false
    @State private var eligeFotos = false
    @State private var fotos: [PhotosPickerItem] = []
    @State private var pideClave: ConciliadorClave?
    @State private var datosPDF: Data?
    @State private var falloAlAbrir: String?
    @State private var muestraPermisoIA = false
    @State private var pendienteIA: PendingAIInput = .image
    @State private var origenPendiente: Origen = .pdf
    @State private var muestraPro = false
    @State private var editando: ConciliadorFilaEditable?

    enum Origen { case pdf, fotos }

    var body: some View {
        conHojasDos(conHojasUno(contenido))
    }

    private var contenido: some View {
        NavigationStack {
            pantalla
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) { dismiss() }
                            .accessibilityIdentifier("conciliador_close")
                    }
                }
        }
        .yalaScreenBackground(.subtle)
    }

    @ViewBuilder
    private var pantalla: some View {
        switch modelo.fase {
        case .ajustes:
            ConciliadorAjustesView(modelo: modelo, falloAlAbrir: falloAlAbrir,
                                   alElegirPDF: { pedir(.pdf) }, alElegirFotos: { pedir(.fotos) })
        case .leyendo:
            ConciliadorLecturaView(modelo: modelo)
        case .resultado:
            resultado
        case .listo:
            ConciliadorListoView(modelo: modelo, alCerrar: { dismiss() })
        }
    }

    @ViewBuilder
    private var resultado: some View {
        switch modelo.pantalla {
        case .resultado:
            ConciliadorResultadoView(modelo: modelo, alEditar: { editando = ConciliadorFilaEditable(id: $0) },
                                     alConfirmar: confirmar)
        case .some(let raro):
            ConciliadorEstadoView(modelo: modelo, pantalla: raro,
                                  alLeerOtraVez: { paginas in leer(paginas: paginas) },
                                  alConfirmar: confirmar, alCerrar: { dismiss() },
                                  alCambiarArchivo: { modelo.volverAEmpezar() },
                                  alPedirPro: { muestraPro = true })
        case nil:
            ConciliadorLecturaView(modelo: modelo)
        }
    }

    // MARK: - Abrir el archivo

    /// El permiso de IA va antes de elegir el archivo, como en «Empieza con tu último mes».
    private func pedir(_ origen: Origen) {
        falloAlAbrir = nil
        origenPendiente = origen
        guard appPreferences.hasCurrentAIDataConsent else {
            pendienteIA = .image
            muestraPermisoIA = true
            return
        }
        abrir(origen)
    }

    private func abrir(_ origen: Origen) {
        #if DEBUG
        if let perfil = ConciliadorSemillaUITest.perfil {
            let apertura = origen == .pdf ? modelo.abrirPDF(ConciliadorSemillaUITest.pdf())
                                          : modelo.abrirImagenes(ConciliadorSemillaUITest.fotos())
            _ = perfil
            seguir(apertura)
            return
        }
        #endif
        if origen == .pdf { eligePDF = true } else { eligeFotos = true }
    }

    private func archivoElegido(_ resultado: Result<URL, Error>) {
        guard case .success(let url) = resultado else { return }
        let conPermiso = url.startAccessingSecurityScopedResource()
        defer { if conPermiso { url.stopAccessingSecurityScopedResource() } }
        do {
            let datos = try Data(contentsOf: url)
            datosPDF = datos
            seguir(modelo.abrirPDF(datos))
        } catch {
            #if DEBUG
            print("ConciliadorView: Error: leyendo el PDF elegido: \(error)")
            #endif
            falloAlAbrir = L10n.Importar24.unreadableFile
        }
    }

    private func fotosElegidas(_ elegidas: [PhotosPickerItem]) {
        guard !elegidas.isEmpty else { return }
        Task { @MainActor in
            var datos: [Data] = []
            for foto in elegidas {
                do {
                    if let dato = try await foto.loadTransferable(type: Data.self) { datos.append(dato) }
                } catch {
                    #if DEBUG
                    print("ConciliadorView: Error: cargando una foto: \(error)")
                    #endif
                }
            }
            fotos = []
            guard !datos.isEmpty else {
                falloAlAbrir = L10n.Importar24.unreadableFile
                return
            }
            seguir(modelo.abrirImagenes(datos))
        }
    }

    private func abrirConClave(_ clave: String) {
        pideClave = nil
        guard let datosPDF else { return }
        seguir(modelo.abrirPDF(datosPDF, clave: clave))
    }

    private func seguir(_ apertura: EstadoDeCuentaLector.Apertura) {
        switch apertura {
        case .abierto:
            leer(paginas: nil)
        case .pideClave(let incorrecta):
            pideClave = ConciliadorClave(incorrecta: incorrecta)
        case .ilegible:
            falloAlAbrir = L10n.Importar24.unreadableFile
        }
    }

    private func leer(paginas: [Int]?) {
        Task { @MainActor in
            await modelo.leer(paginas: paginas, context: modelContext)
            UIAccessibility.post(notification: .announcement, argument: ConciliadorTexto.titulo)
        }
    }

    private func confirmar(_ destino: ConciliadorLogica.Destino) {
        modelo.confirmar(destino, context: modelContext, currencyConverter: currencyConverter)
    }

    // MARK: - Las hojas, de dos en dos y tres en tres

    private func conHojasUno<Contenido: View>(_ contenido: Contenido) -> some View {
        contenido
            .fileImporter(isPresented: $eligePDF, allowedContentTypes: [.pdf]) { archivoElegido($0) }
            .photosPicker(isPresented: $eligeFotos, selection: $fotos, maxSelectionCount: 10, matching: .images)
            .onChange(of: fotos) { _, elegidas in fotosElegidas(elegidas) }
    }

    private func conHojasDos<Contenido: View>(_ contenido: Contenido) -> some View {
        contenido
            .sheet(item: $pideClave) { clave in
                Importar24ClaveSheet(claveIncorrecta: clave.incorrecta, alAbrir: { abrirConClave($0) },
                                     alCancelar: { pideClave = nil })
            }
            .aiConsentAlert(isPresented: $muestraPermisoIA, pendingInput: $pendienteIA) { _ in abrir(origenPendiente) }
            .onChange(of: modelo.pidePro) { _, pide in
                guard pide else { return }
                modelo.pidePro = false
                muestraPro = true
            }
            .modifier(ConciliadorHojasTres(modelo: modelo, editando: $editando, muestraPro: $muestraPro))
            .modifier(ConciliadorPermisoIA(modelo: modelo))
    }
}

/// La edición de una fila y la oferta Pro, aparte para no pasar de tres modificadores juntos.
private struct ConciliadorHojasTres: ViewModifier {
    let modelo: ConciliadorModelo
    @Binding var editando: ConciliadorFilaEditable?
    @Binding var muestraPro: Bool

    func body(content: Content) -> some View {
        content
            .sheet(item: $editando) { fila in ConciliadorEditarFilaSheet(modelo: modelo, filaID: fila.id) }
            .proUpgradeSheet(isPresented: $muestraPro, feature: .imageInput, context: .proFeature, preview: .conciliador)
    }
}

struct ConciliadorClave: Identifiable {
    let id = UUID()
    let incorrecta: Bool
}

struct ConciliadorFilaEditable: Identifiable {
    let id: Int
}
