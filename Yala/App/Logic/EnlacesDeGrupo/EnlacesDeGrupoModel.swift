//
//  EnlacesDeGrupoModel.swift
//  Yala
//
//  Miembros › «Enlaces de invitación» (YAL-892, GRU-23): los enlaces que siguen sirviendo, con cuándo caducan y cuántas
//  veces se usaron, y revocar el que no quieres que siga circulando. Como en Yala web.
//
//  La lista la da `list_group_invites`. Mientras el servidor no la conozca, la sección no sale: ni error ni hueco.
//

import Foundation

/// Un enlace vivo del grupo.
struct EnlaceDeGrupo: Decodable, Equatable, Identifiable, Sendable {
    let token: String
    /// `nil`: no caduca.
    let caduca: Date?
    let usos: Int
    /// `nil`: sin tope.
    let maxUsos: Int?

    var id: String { token }

    enum CodingKeys: String, CodingKey {
        case token
        case caduca = "expires_at"
        case usos = "uses"
        case maxUsos = "max_uses"
    }

    init(token: String, caduca: Date?, usos: Int, maxUsos: Int?) {
        self.token = token
        self.caduca = caduca
        self.usos = usos
        self.maxUsos = maxUsos
    }

    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        token = try c.decode(String.self, forKey: .token)
        caduca = try c.decodeIfPresent(String.self, forKey: .caduca).flatMap(GroupsConsentStateResult.parseTimestamp)
        usos = try c.decodeIfPresent(Int.self, forKey: .usos) ?? 0
        maxUsos = try c.decodeIfPresent(Int.self, forKey: .maxUsos)
    }
}

@MainActor
@Observable
final class EnlacesDeGrupoModel {

    enum Estado: Equatable {
        /// Sin respuesta todavía, o el servidor aún no sabe listarlos: la sección no se pinta.
        case oculta
        case lista([EnlaceDeGrupo])
        case sinConexion
    }

    private(set) var estado: Estado = .oculta
    /// El token que se está revocando: su fila no admite otro toque.
    private(set) var revocando: String?

    private let grupo: String
    private let listar: @MainActor (String) async throws -> [EnlaceDeGrupo]
    private let revocarEnlace: @MainActor (String) async throws -> Void

    init(
        grupo: String,
        listar: @escaping @MainActor (String) async throws -> [EnlaceDeGrupo] = EnlacesDeGrupoRed.listar,
        revocar: @escaping @MainActor (String) async throws -> Void = EnlacesDeGrupoRed.revocar
    ) {
        self.grupo = grupo
        self.listar = listar
        self.revocarEnlace = revocar
    }

    func cargar() async {
        do {
            estado = .lista(try await listar(grupo))
        } catch {
            #if DEBUG
            print("EnlacesDeGrupoModel: Error: \(error)")
            #endif
            estado = Self.estado(trasFallar: error, antes: estado)
        }
    }

    /// `nil` si se revocó; si no, el error. Lo que ya no existe en el servidor cuenta como revocado. De uno en uno: con otra
    /// revocación en marcha no se llama al servidor, y eso es un error, nunca un «revocado».
    func revocar(_ enlace: EnlaceDeGrupo) async -> Error? {
        guard revocando == nil else { return GroupsRPCError.transient(status: 409) }
        revocando = enlace.token
        defer { revocando = nil }
        do {
            try await revocarEnlace(enlace.token)
        } catch {
            #if DEBUG
            print("EnlacesDeGrupoModel: Error revocando: \(error)")
            #endif
            return error
        }
        if case .lista(let enlaces) = estado {
            estado = .lista(enlaces.filter { $0.token != enlace.token })
        }
        return nil
    }

    /// Con la lista ya a la vista, un fallo de recarga no la quita. Sin ella, solo la falta de red se cuenta; lo demás
    /// (el servidor aún no la conoce, el canal apagado, sin permiso) deja la pantalla como estaba antes de esta función.
    static func estado(trasFallar error: Error, antes: Estado) -> Estado {
        if case .lista = antes { return antes }
        if case GroupsRPCError.transient(status: -1) = error { return .sinConexion }
        return .oculta
    }
}

/// La red de verdad, y la fingida de las pruebas de interfaz.
@MainActor
enum EnlacesDeGrupoRed {

    private static var servicio: GroupBackendMembershipService {
        GroupBackendMembershipService(client: GroupsMembershipClient(attestProvider: AttestSessionProvider.live))
    }

    static func listar(_ grupo: String) async throws -> [EnlaceDeGrupo] {
        #if DEBUG
        if UITestHooks.groupInviteLinksFake { return fingidos }
        #endif
        return try await servicio.listInvites(groupID: grupo)
    }

    static func revocar(_ token: String) async throws {
        #if DEBUG
        if UITestHooks.groupInviteLinksFake { return }
        #endif
        try await servicio.revokeInvite(token: token)
    }

    #if DEBUG
    private static var fingidos: [EnlaceDeGrupo] {
        let dia: TimeInterval = 86_400
        return [
            EnlaceDeGrupo(token: "fingido-uno", caduca: .now.addingTimeInterval(6 * dia), usos: 2, maxUsos: nil),
            EnlaceDeGrupo(token: "fingido-dos", caduca: .now.addingTimeInterval(2 * dia), usos: 0, maxUsos: 5),
        ]
    }
    #endif
}
