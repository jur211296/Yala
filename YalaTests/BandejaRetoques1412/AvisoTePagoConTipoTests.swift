//
//  AvisoTePagoConTipoTests.swift
//  YalaTests
//
//  YAL-434 · Cuando alguien te paga en un grupo, el aviso «X te pagó S/ N» llega a Bandeja › Avisos como
//  `grupoTePagaron` (ámbar, «conviene saberlo»), el mismo tipo que el recordatorio de deuda saldada, y no como actividad
//  gris «Para tu registro».
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct AvisoTePagoConTipoTests {

    private static let enlace = "groups/8C2B1F0E-0000-4000-8000-000000000002"
    private static var cuerpo: String { L10n.Notifications.Group.settlement("Diego", "S/ 30.00") }

    /// Cómo lo guarda `NotificationService.sendNotification`: con `tipo` manda el emisor; sin él, el clasificador.
    private static func guardadoComo(tipo: TipoAviso24?) -> TipoAviso24 {
        tipo ?? Avisos24Envio.tipo(identificador: nil, enlace: enlace, userInfo: [:], cuerpo: cuerpo)
    }

    @Test func tePago_saleComoTePagaron() {
        #expect(GroupNoticeTypeLogic.tipo(.settlement) == .grupoTePagaron)
        #expect(Self.guardadoComo(tipo: GroupNoticeTypeLogic.tipo(.settlement)) == .grupoTePagaron)
    }

    /// El antes: sin tipo, el mismo texto caía en actividad. Si el clasificador lo reconociera un día por el texto, este
    /// caso avisa de que el emisor ya no es la única red.
    @Test func sinTipo_caiaEnActividad() {
        #expect(Self.guardadoComo(tipo: nil) == .grupoActividad)
    }

    /// Lo que cambia para quien lo recibe: deja el gris de «Para tu registro», se guarda en el chip Avisos y lo apaga el
    /// interruptor de Grupos. No suena, igual que el recordatorio de deuda saldada.
    @Test func tePagaron_seVeComoSaberYNoComoRegistro() {
        let tipo = GroupNoticeTypeLogic.tipo(.settlement)
        #expect(tipo.nivel == .saber)
        #expect(TipoAviso24.grupoActividad.nivel == .registro)
        #expect(tipo.seGuardaEnAvisos)
        #expect(!tipo.vaEnPendientes)
        #expect(tipo.interruptor == .grupos)
        #expect(!tipo.suena)
    }

    /// El resto de la actividad sin pedido no cambia con este arreglo.
    @Test func elRestoDeLaActividad_sigueIgual() {
        #expect(GroupNoticeTypeLogic.tipo(.severalChanges) == .grupoActividad)
        #expect(GroupNoticeTypeLogic.tipo(.newMember) == .grupoActividad)
        #expect(GroupNoticeTypeLogic.tipo(.expense(myShare: 0)) == .grupoActividad)
    }

    /// Cableado: la rama de la liquidación pasa `.settlement`, y `.settlement` da `grupoTePagaron`, emparejados enteros.
    @Test func cableado_laLiquidacionLlevaSuTipo() throws {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let fuente = try String(contentsOf: raiz.appendingPathComponent("Yala/Services/Groups/GroupNotificationService.swift"),
                                encoding: .utf8)
        let codigo = fuente.split(separator: "\n")
            .map { linea in linea.range(of: "//").map { String(linea[..<$0.lowerBound]) } ?? String(linea) }
            .joined()
            .filter { !$0.isWhitespace }
        #expect(codigo.contains("con(buildSettlementNotification(settlement:settlement,groupName:groupName),.settlement)"))
        #expect(codigo.contains("case.settlement:return.grupoTePagaron"))
    }
}
