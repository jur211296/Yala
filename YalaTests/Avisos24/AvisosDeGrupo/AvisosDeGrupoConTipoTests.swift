//
//  AvisosDeGrupoConTipoTests.swift
//  YalaTests
//
//  YAL-432 · Los tres avisos de grupo que piden algo («te toca», «quiere unirse», «te aprobaron») llegan a Bandeja ›
//  Avisos con su tipo, y no como actividad en gris. La actividad sin pedido, la deuda y el presupuesto de grupo siguen
//  igual.
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct AvisosDeGrupoConTipoTests {

    private static let enlace = "groups/8C2B1F0E-0000-4000-8000-000000000001"

    /// Cómo lo guarda `NotificationService.sendNotification`: con `tipo` manda el emisor; sin él, el clasificador.
    private static func guardadoComo(tipo: TipoAviso24?, cuerpo: String) -> TipoAviso24 {
        tipo ?? Avisos24Envio.tipo(identificador: nil, enlace: enlace, userInfo: [:], cuerpo: cuerpo)
    }

    private static var cuerpoTeToca: String {
        GroupNotificationService.expenseBody(isNew: true, memberName: "Pia", description: "sip",
                                             formattedShare: "S/ 510.00")
    }

    // MARK: - Cada uno de los tres sale con su tipo

    @Test func gastoQueTeToca_saleComoTeToca() {
        #expect(GroupNoticeTypeLogic.tipo(.expense(myShare: 510)) == .grupoTeToca)
        #expect(Self.guardadoComo(tipo: GroupNoticeTypeLogic.tipo(.expense(myShare: 510)), cuerpo: Self.cuerpoTeToca)
                == .grupoTeToca)
        // El editado que te toca también pide algo.
        let editado = GroupNotificationService.expenseBody(isNew: false, memberName: "Pia", description: "",
                                                           formattedShare: "S/ 12.50")
        #expect(Self.guardadoComo(tipo: GroupNoticeTypeLogic.tipo(.expense(myShare: 12.5)), cuerpo: editado)
                == .grupoTeToca)
    }

    @Test func solicitudDeUnirse_saleComoSolicitud() {
        let cuerpo = L10n.Groups.Notifications.newPendingRequestBody
        #expect(Self.guardadoComo(tipo: GroupNoticeTypeLogic.tipo(.pendingMember), cuerpo: cuerpo) == .grupoSolicitud)
    }

    @Test func teAprobaron_saleComoAprobado() {
        let cuerpo = L10n.UXD14.approvedBody
        #expect(Self.guardadoComo(tipo: GroupNoticeTypeLogic.tipo(.selfApproved), cuerpo: cuerpo) == .grupoAprobado)
    }

    /// El antes: sin `tipo`, esos mismos textos se guardaban como actividad. Si un día el clasificador los reconociera por
    /// el texto, este caso avisa de que el arreglo del emisor ya no es la única red.
    @Test func sinTipo_losTresCaianEnActividad() {
        for cuerpo in [Self.cuerpoTeToca, L10n.Groups.Notifications.newPendingRequestBody, L10n.UXD14.approvedBody] {
            #expect(Self.guardadoComo(tipo: nil, cuerpo: cuerpo) == .grupoActividad, "\(cuerpo)")
        }
    }

    /// El tipo viaja en el `userInfo` del aviso (`Avisos24Envio.aplicar`) y el clasificador lo respeta al releerlo.
    @Test func elTipoDelUserInfo_mandaSobreElTexto() {
        for tipo in [TipoAviso24.grupoTeToca, .grupoSolicitud, .grupoAprobado] {
            let entrada = ClasificadorAvisos24.Entrada(
                identificador: nil, enlace: Self.enlace, tipoUserInfo: tipo.rawValue, kindUserInfo: nil, pendiente: nil,
                cuerpo: Self.cuerpoTeToca)
            #expect(ClasificadorAvisos24.clasificar(entrada, formatos: Avisos24Envio.formatos()) == tipo)
        }
    }

    // MARK: - La actividad sin pedido sigue igual

    @Test func actividadSinPedido_sigueComoActividad() {
        #expect(GroupNoticeTypeLogic.tipo(.expense(myShare: 0)) == .grupoActividad)
        #expect(GroupNoticeTypeLogic.tipo(.expense(myShare: -3)) == .grupoActividad)
        #expect(GroupNoticeTypeLogic.tipo(.severalChanges) == .grupoActividad)
        #expect(GroupNoticeTypeLogic.tipo(.newMember) == .grupoActividad)
        // «X te pagó» dejó de ser actividad (YAL-434): lo fija `BandejaRetoques1412/AvisoTePagoConTipoTests`.
    }

    /// Los tres que piden algo suenan; la actividad sigue sin sonar. Es lo que cambia para quien los recibe.
    @Test func losTresSuenan_laActividadNo() {
        for tipo in [TipoAviso24.grupoTeToca, .grupoSolicitud, .grupoAprobado] {
            #expect(tipo.suena, "\(tipo)")
            #expect(tipo.interruptor == .grupos, "\(tipo)")
        }
        #expect(!TipoAviso24.grupoActividad.suena)
    }

    // MARK: - Deuda y presupuesto de grupo no cambian

    @Test func deudaYPresupuestoDeGrupo_noCambian() {
        let deuda = L10n.Notifications.Group.settlementReminder("S/ 85.00", "Carla")
        #expect(Self.guardadoComo(tipo: nil, cuerpo: deuda) == .deuda)
        #expect(Self.guardadoComo(tipo: nil, cuerpo: L10n.Notifications.Group.settlementReminderMultiple) == .deuda)
        for umbral in [50, 75, 90] {
            let cuerpo = L10n.Groups.Budget.alertBody(threshold: umbral) ?? ""
            #expect(!cuerpo.isEmpty)
            #expect(Self.guardadoComo(tipo: nil, cuerpo: cuerpo) == .grupoPresupuesto, "\(umbral)")
        }
        let al100 = L10n.Groups.Budget.alertBody(threshold: 100) ?? ""
        #expect(Self.guardadoComo(tipo: nil, cuerpo: al100) == .presupuestoSuperado)
    }

    // MARK: - Cableado (source-scan): la lógica pura no sirve si el emisor no la pasa

    private static func fuente() throws -> String {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent("Yala/Services/Groups/GroupNotificationService.swift"),
                          encoding: .utf8)
    }

    /// Sin comentarios y sin espacios: así se compara el emparejamiento entero, no la presencia.
    private static func compacta(_ s: String) -> String {
        s.split(separator: "\n")
            .map { linea in linea.range(of: "//").map { String(linea[..<$0.lowerBound]) } ?? String(linea) }
            .joined()
            .filter { !$0.isWhitespace }
    }

    @Test func cadaEnvioDeGrupo_llevaSuTipo() throws {
        let codigo = Self.compacta(try Self.fuente())
        let envios = codigo.components(separatedBy: "NotificationService.shared.sendNotification(").dropFirst()
        #expect(envios.count == 2)
        for envio in envios {
            let llamada = envio.prefix { $0 != ")" }
            #expect(llamada.contains("tipo:"), "\(llamada)")
        }
        #expect(codigo.contains("deepLink:deepLink,tipo:GroupNoticeTypeLogic.tipo(.selfApproved)"))
        #expect(codigo.contains("title:title,body:body,deepLink:deepLink,tipo:tipo"))
    }

    @Test func cadaRama_llevaSuClase() throws {
        let codigo = Self.compacta(try Self.fuente())
        let ramas = [
            "con((groupName,L10n.Notifications.Group.multipleChanges(totalChanges)),.severalChanges)",
            "isNew:true,myShare:first.myShare),.expense(myShare:first.myShare))",
            "isNew:false,myShare:first.myShare),.expense(myShare:first.myShare))",
            "con(buildSettlementNotification(settlement:settlement,groupName:groupName),.settlement)",
            "con(buildPendingMemberNotification(memberID:memberID,groupName:groupName),.pendingMember)",
            "con(buildMemberNotification(memberID:memberID,groupName:groupName),.newMember)",
        ]
        for rama in ramas {
            #expect(codigo.contains(rama), "\(rama)")
        }
    }
}
