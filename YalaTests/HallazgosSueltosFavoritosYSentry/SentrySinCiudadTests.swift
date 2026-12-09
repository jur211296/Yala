//
//  SentrySinCiudadTests.swift
//  YalaTests
//
//  Hallazgo del 21-nov (encargo del 4-dic, «favoritos en el SE y la ciudad en Sentry»): los avisos de la app llegaban a
//  Sentry sin IP pero con la ciudad («Lima»). Medido con eventos de prueba al proyecto `yala-ios` el 4-dic: aunque el
//  evento pida `infer_ip: never`, Sentry geolocaliza la IP de quien envía si el evento no trae `user.geo`; con un
//  `user.geo` vacío (`{}`) no la busca y el evento queda sin ubicación. La limpieza manda siempre ese `geo` vacío.
//

import Foundation
import Sentry
import Testing

@testable import Yala

@Suite("Sentry · los avisos no llevan la ciudad")
struct SentrySinCiudadTests {

    @Test("con el id de la instalación, el usuario viaja con un geo vacío y sin IP")
    func withInstallID_userCarriesAnEmptyGeo() throws {
        let event = Event(level: .error)
        let user = User(userId: "instalacion-1")
        user.ipAddress = "{{auto}}"
        event.user = user

        let sent = try serializedUser(of: event)
        #expect(sent["id"] as? String == "instalacion-1")
        #expect(sent["ip_address"] == nil, "la IP no viaja")
        let geo = try #require(sent["geo"] as? [String: Any], "sin `geo`, Sentry lo rellena con la ciudad de la IP")
        #expect(geo.isEmpty, "el geo va vacío: ni ciudad, ni país, ni región (\(geo))")
    }

    @Test("sin id de la instalación también: el evento lleva usuario solo para el geo vacío")
    func withoutInstallID_userStillCarriesAnEmptyGeo() throws {
        let event = Event(level: .error)
        event.user = nil

        let sent = try serializedUser(of: event)
        #expect(sent["id"] == nil)
        let geo = try #require(sent["geo"] as? [String: Any], "un evento sin usuario también se geolocaliza")
        #expect(geo.isEmpty)
    }

    @Test("una ciudad que ya viniera en el evento no sobrevive a la limpieza")
    func aCityAlreadyInTheEvent_isDropped() throws {
        let event = Event(level: .error)
        let user = User(userId: "instalacion-1")
        let geo = Geo()
        geo.city = "Lima"
        geo.countryCode = "PE"
        geo.region = "Peru"
        user.geo = geo
        event.user = user

        let sentGeo = try #require(try serializedUser(of: event)["geo"] as? [String: Any])
        #expect(sentGeo.isEmpty, "quedó \(sentGeo)")
    }

    private func serializedUser(of event: Event) throws -> [String: Any] {
        let scrubbed = try #require(ErrorReportingService.scrub(event))
        return try #require(scrubbed.serialize()["user"] as? [String: Any], "el evento no lleva `user`")
    }
}
