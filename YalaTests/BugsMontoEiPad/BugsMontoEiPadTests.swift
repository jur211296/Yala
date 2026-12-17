//
//  BugsMontoEiPadTests.swift
//  YalaTests / BugsMontoEiPad
//
//  Bugs de 2.4 (16-dic-2026), cards YAL-483, YAL-482 y YAL-486.
//
//  La carrera del monto, reproducida con un `UITextField` de verdad y una cola de teclas que imita la de UIKit: al avisar
//  de que la selección va a cambiar, el teclado ejecuta lo que tenía pendiente (medido con la pila: `setAttributedText:` →
//  `selectionWillChange:` → `waitUntilAllTasksAreFinished`). El primer caso es el control: sin el arreglo, la tecla se
//  pierde.
//

import Foundation
import SwiftUI
import Testing
import UIKit

@testable import Yala

/// Un campo con teclas en cola. Se ejecutan al avisar de un cambio de selección, y también dentro del setter, como UIKit.
@MainActor
private final class CampoConCola: UITextField, UITextInputDelegate {
    enum Tecla { case escribe(Character), borra }

    var enCola: [Tecla] = []
    /// El cursor en caracteres: fuera de una ventana, `selectedTextRange` no es fiable.
    private(set) var cursor = 0

    override var inputDelegate: UITextInputDelegate? {
        get { self }
        set {}
    }

    override var selectedTextRange: UITextRange? {
        get {
            guard let p = position(from: beginningOfDocument, offset: cursor) else { return nil }
            return textRange(from: p, to: p)
        }
        set { cursor = newValue.map { offset(from: beginningOfDocument, to: $0.end) } ?? 0 }
    }

    /// Lo que hay escrito, con el cursor donde se diga (al final si no se dice).
    func poner(_ texto: String, cursor: Int? = nil) {
        super.attributedText = NSAttributedString(string: texto)
        self.cursor = cursor ?? texto.count
    }

    func pulsar(_ tecla: Tecla) {
        var texto = text ?? ""
        switch tecla {
        case .escribe(let caracter):
            texto.insert(caracter, at: texto.index(texto.startIndex, offsetBy: cursor))
            poner(texto, cursor: cursor + 1)
        case .borra:
            guard cursor > 0 else { return }
            texto.remove(at: texto.index(texto.startIndex, offsetBy: cursor - 1))
            poner(texto, cursor: cursor - 1)
        }
    }

    /// Cómo escribe SwiftUI: UIKit vacía la cola primero y pone SU texto encima, con lo que hubiera entrado.
    override var attributedText: NSAttributedString? {
        get { super.attributedText }
        set {
            selectionWillChange(self)
            super.attributedText = newValue
            cursor = newValue?.length ?? 0
        }
    }

    func selectionWillChange(_ textInput: UITextInput?) {
        let pendientes = enCola
        enCola = []
        pendientes.forEach(pulsar)
    }
    func selectionDidChange(_ textInput: UITextInput?) {}
    func textWillChange(_ textInput: UITextInput?) {}
    func textDidChange(_ textInput: UITextInput?) {}
    func conversationContext(_ context: UIConversationContext?, didChange textInput: (any UITextInput)?) {}
}

@Suite("YAL-483 · El monto no pierde teclas con la app trabada")
@MainActor
struct MontoSinTeclasPerdidasTests {
    private var miles: String { Locale.current.groupingSeparator ?? "," }
    private var decimal: String { Locale.current.decimalSeparator ?? "." }

    /// El `onChange` de una vista de monto sobre ese campo: reformatea, guarda el valor y SwiftUI lo escribe si difiere.
    private func alCambiar(_ campo: CampoConCola, conArreglo: Bool = true) -> String {
        let nuevo = campo.text ?? ""
        let cursor = TextSelection(insertionPoint: nuevo.index(nuevo.startIndex, offsetBy: campo.cursor))
        guard let r = AmountInputHelper.reformatKeepingCaret(
            nuevo, selection: cursor,
            live: { conArreglo ? AmountLiveField(settling: campo, showing: $0) : nil })
        else { return nuevo }
        if campo.text != r.text { campo.attributedText = NSAttributedString(string: r.text) }
        return r.text
    }

    @Test("Control: reescribiendo `newValue`, la tecla en cola se pierde (el bug)")
    func sinElArreglo_sePierde() {
        let campo = CampoConCola()
        campo.poner("1249")
        campo.enCola = [.escribe(Character(decimal))]
        _ = alCambiar(campo, conArreglo: false)
        #expect(campo.text == "1\(miles)249", "el punto tenía que perderse aquí: si no, el banco ya no imita a UIKit")
        campo.pulsar(.escribe("5"))
        _ = alCambiar(campo, conArreglo: false)
        #expect(campo.text == "12\(miles)495", "lo medido en la app: «12,495»")
    }

    @Test("El punto que esperaba en la cola entra: «1249.5» queda en «1,249.5»")
    func elPuntoEnColaEntra() {
        let campo = CampoConCola()
        campo.poner("1249")
        campo.enCola = [.escribe(Character(decimal))]
        #expect(alCambiar(campo) == "1\(miles)249\(decimal)")
        campo.pulsar(.escribe("5"))
        #expect(alCambiar(campo) == "1\(miles)249\(decimal)5")
        #expect(campo.text == "1\(miles)249\(decimal)5", "el campo y el valor tienen que decir lo mismo")
    }

    @Test("Varias teclas en cola entran todas y en orden")
    func variasTeclasEnCola() {
        let campo = CampoConCola()
        campo.poner("1249")
        campo.enCola = [.escribe("7"), .escribe(Character(decimal)), .escribe("5")]
        #expect(alCambiar(campo) == "12\(miles)497\(decimal)5")
        #expect(campo.text == "12\(miles)497\(decimal)5")
        #expect(campo.cursor == campo.text?.count)
    }

    @Test("Dos ⌫ seguidos borran dos dígitos, y el campo enseña el mismo valor")
    func dosBorrados() {
        let campo = CampoConCola()
        campo.poner("1\(miles)049\(miles)500")
        campo.pulsar(.borra)
        campo.enCola = [.borra]
        #expect(alCambiar(campo) == "10\(miles)495")
        #expect(campo.text == "10\(miles)495", "medido antes del arreglo: «104,950»")
        #expect(campo.cursor == 6)
    }

    @Test("Con el cursor en medio, la tecla en cola cae donde está el cursor")
    func cursorEnMedio() {
        let campo = CampoConCola()
        campo.poner("12\(miles)049", cursor: 1)
        campo.pulsar(.escribe("3"))           // «132,049», cursor tras el 3
        campo.pulsar(.escribe("4"))           // «1342,049»
        campo.enCola = [.escribe("5")]
        #expect(alCambiar(campo) == "13\(miles)452\(miles)049")
        #expect(campo.cursor == 5, "tras el 5: \(campo.cursor)")
    }

    @Test("Sin nada que reformatear no se vacía la cola ni se toca el campo")
    func sinReformateo_noTocaNada() {
        let campo = CampoConCola()
        campo.poner("12")
        campo.enCola = [.escribe("4")]
        #expect(alCambiar(campo) == "12")
        #expect(campo.enCola.count == 1)
    }

    @Test("Un monto puesto por código no lee el campo que tiene el foco")
    func otroCampoConFoco() {
        let descripcion = CampoConCola()
        descripcion.poner("Taxi")
        descripcion.enCola = [.escribe("s")]
        #expect(AmountLiveField(settling: descripcion, showing: "1249") == nil)
        #expect(descripcion.enCola.count == 1)
        #expect(descripcion.text == "Taxi")
    }
}

/// La segunda vía por la que se perdían teclas: con `selection:` a secas, SwiftUI reescribe el cursor en cada repintado.
@Suite("YAL-483 · La selección del monto solo se escribe cuando se pide")
@MainActor
struct SeleccionDelMontoSoloPedidaTests {
    @Test("Teclear o mover el cursor no deja nada guardado que SwiftUI reescriba; pedir una selección, sí, una vez")
    func soloLoPedido() {
        var guardada: TextSelection?
        var escrituras = 0
        let binding = Binding<TextSelection?>(get: { guardada }, set: { guardada = $0; escrituras += 1 }).onlyWhenRequested
        let texto = "1,249"
        // SwiftUI avisa del cursor tras cada tecla.
        binding.wrappedValue = TextSelection(insertionPoint: texto.endIndex)
        #expect(guardada == nil)
        #expect(escrituras == 0, "un cursor que se mueve no debería repintar la vista")
        // La app pide seleccionar todo (un favorito).
        guardada = TextSelection(range: texto.startIndex..<texto.endIndex)
        #expect(binding.wrappedValue == guardada, "lo pedido tiene que llegar al campo")
        // La persona escribe: lo pedido se olvida.
        binding.wrappedValue = TextSelection(insertionPoint: texto.startIndex)
        #expect(guardada == nil)
    }

    /// Parte 1 de YAL-517 (16-dic): cuentas, favoritos, Bandeja, edición masiva, presupuesto, calculadora y tipo de cambio.
    @Test("Los campos de monto pasan su selección así", arguments: [
        ("Yala/App/Views/Transactions/NewTransactionView.swift", 1),
        ("Yala/App/Views/Transactions/Components/TransferAmountInputView.swift", 2),
        ("Yala/App/Views/Accounts/AccountFormView.swift", 2),
        ("Yala/App/Views/Accounts/AccountLineBalanceEditor.swift", 1),
        ("Yala/App/Views/Accounts/AsistenteCuenta/AsistenteCuentaView.swift", 1),
        ("Yala/App/Views/Favorites/AsistenteFavorito/AsistenteFavoritoView.swift", 1),
        ("Yala/App/Views/Favorites/FavoriteEditorView.swift", 1),
        ("Yala/App/Views/Inbox/InboxDraftEditSheet.swift", 1),
        ("Yala/App/Views/Records/BulkEditSheet.swift", 1),
        ("Yala/App/Views/Shared/AsistenteCreacion/Presupuesto/AsistentePresupuestoView.swift", 1),
        ("Yala/App/Views/Shared/SplitCalculatorSheet.swift", 1),
        ("Yala/App/Views/Transactions/Components/ExchangeRateCapsule.swift", 1),
        // Parte 2 de YAL-522 (16-dic): grupos, planificación y flujo de caja.
        ("Yala/App/Views/Groups/GroupExpenseFormView.swift", 1),
        ("Yala/App/Views/Groups/GroupSplitEditorCard.swift", 1),
        ("Yala/App/Views/Groups/SettlementFormView.swift", 1),
        ("Yala/App/Views/Groups/SplitLines/GroupSplitLineSheet.swift", 1),
        ("Yala/App/Views/Planning/AsistentePagoPlanificado/AsistentePagoPlanificadoView.swift", 1),
        ("Yala/App/Views/Planning/BudgetEditorView.swift", 1),
        ("Yala/App/Views/Planning/Components/ScheduledPaymentPaidSheet.swift", 1),
        ("Yala/App/Views/Planning/ScheduledPaymentEditorView.swift", 1),
        ("Yala/App/Views/Reports/CashFlow/CalculoMonto/FlujoCalculoMontoSheet.swift", 1),
        ("Yala/App/Views/Reports/CashFlow/PagosDeLinea/FlujoPagosDeLineaCard.swift", 1),
    ])
    func cableado(_ path: String, _ campos: Int) throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let code = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
        // `.onlyWhenRequested` sobre la selección, se llame como se llame (`$amountSelection`, `$saldoSeleccion`, o el
        // binding por persona del reparto de grupos, `selectionBinding(for: id)`).
        #expect(code.matches(of: /selection: [^\n]*\.onlyWhenRequested/).count == campos)
        // Ningún `TextField` con la selección a secas: ni `$cursor` ni el binding propio sin `.onlyWhenRequested`.
        #expect(code.matches(of: /TextField\([^\n]*selection: \$\w+[,)]/).isEmpty, "\(path) pasa la selección a secas")
        #expect(code.matches(of: /selection: selectionBinding\(for: \w+\)[,)\n]/).isEmpty, "\(path) pasa la selección a secas")
        #expect(code.matches(of: /= [^\n]*reforma\w*\.selection/).isEmpty,
                "volver a guardar el cursor reabre la pérdida de teclas")
    }
}

@Suite("YAL-484 · Más entra después de que la barra se arme")
@MainActor
struct MasTrasEstrecharTests {
    @Test func desdeElPrimerFotogramaEnIPhone() {
        #expect(RootTabLayoutLogic.mountsMoreTab(layout: .tabBar, settled: nil))
        #expect(RootTabLayoutLogic.mountsMoreTab(layout: .tabBar, settled: .tabBar))
    }

    @Test func alEstrecharEsperaAQueLaBarraSeArme() {
        #expect(!RootTabLayoutLogic.mountsMoreTab(layout: .tabBar, settled: .sidebar))
    }

    @Test func nuncaEnLaBarraLateral() {
        for settled in [RootTabLayoutLogic.Layout?.none, .tabBar, .sidebar] {
            #expect(!RootTabLayoutLogic.mountsMoreTab(layout: .sidebar, settled: settled))
        }
    }
}

@Suite("YAL-482 y YAL-486 · iPad: cableado")
struct HojasYTutorialesEnIPadTests {
    private func source(_ relative: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relative), encoding: .utf8)
    }

    /// Una pila de un solo tipo no admite el `Tutorial24` que empuja la biblioteca: en iPad la fila no hacía nada.
    @Test func laPilaDelDetalleDeAjustesAdmiteCualquierDestino() throws {
        let code = try source("Yala/App/Views/Profile/ProfileView.swift")
        #expect(code.contains("@State private var detailPath = NavigationPath()"))
        #expect(!code.contains("detailPath: [ProfileDestination]"))
    }

    @Test(arguments: [
        "Yala/App/Views/Settings/Integraciones/IntegracionProblemasSheet.swift",
        "Yala/App/Views/Settings/Integraciones/IntegracionesAyudaSheet.swift",
        "Yala/App/Views/Chat/ComoPedir24/ComoPedir24Sheet.swift",
        "Yala/App/Views/Groups/MemberPickerView.swift",
        "Yala/App/Views/Compartido/PrestamosHojas.swift",
        "Yala/App/Views/Tutoriales24/Tutorial24CorreoNoLlegaView.swift",
        "Yala/App/Views/Onboarding/Importar24/Importar24Piezas.swift",
        "Yala/App/Views/Onboarding/PrimerosPasos/PracticeRecordsCleanupSheet.swift",
        "Yala/App/Views/Shared/BotonMas.swift",
        "Yala/App/Views/Profile/ProfileView.swift",
    ])
    func elTamanoDeLaHojaLoDecideLaVentana(_ path: String) throws {
        let code = try source(path)
        #expect(code.contains(".yalaSheetDetents("), "\(path) no pasa por .yalaSheetDetents.")
        // `.presentationDetents([.large])` a secas sí vale: ya es grande en todas partes (la contraseña del PDF).
        #expect(!code.replacing(".presentationDetents([.large])", with: "").contains(".presentationDetents("),
                "\(path) tiene un detent parcial que la ventana no decide.")
    }
}
