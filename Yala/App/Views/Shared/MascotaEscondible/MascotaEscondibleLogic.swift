//
//  MascotaEscondibleLogic.swift
//  Yala
//
//  Cuándo un arrastre esconde la mascota del «+» en el borde derecho y cuándo la devuelve (card YAL-771; Jürgen,
//  27-dic-2026: «si se podía esconder al empujarla al borde derecho, quizá asomándose»). Pura, para poder probarla.
//

import CoreGraphics

enum MascotaEscondibleLogic {
    /// Dónde se guarda: una sola para todas las pantallas del teléfono. De fábrica, a la vista. «Vaciar mis datos» la
    /// borra con las demás preferencias de la mascota (`DataWipeService.removeUserPreferenceKeys`).
    static let clave = "mascotaEscondidaEnElBorde"

    /// Lo que se mueve el dedo antes de contar como arrastre: menos que eso es un toque.
    static let distanciaMinima: CGFloat = 10
    /// Lo que hay que empujarla (o traerla) para que cambie de sitio al soltar.
    static let umbral: CGFloat = 32
    /// Un gesto rápido y corto también vale si con su impulso llegaría hasta aquí.
    static let umbralDelImpulso: CGFloat = 90
    /// Hasta dónde sigue al dedo.
    static let recorrido: CGFloat = 80

    /// La pestaña: lo que asoma, y su zona de toque.
    static let pestana = CGSize(width: 26, height: 48)
    static let toque = CGSize(width: 44, height: GotaVivaSobreElMasLogic.lado)
    static let ladoGota: CGFloat = 42

    /// ¿Cambia de sitio al soltar? A la vista se esconde hacia la derecha; escondida, vuelve hacia la izquierda. Un
    /// arrastre más vertical que horizontal no hace nada.
    static func cambia(escondida: Bool, traslacion: CGSize, prevista: CGSize) -> Bool {
        let sentido: CGFloat = escondida ? -1 : 1
        let avance = traslacion.width * sentido
        guard avance >= distanciaMinima, avance > abs(traslacion.height) else { return false }
        return avance >= umbral || prevista.width * sentido >= umbralDelImpulso
    }

    /// Cuánto se mueve con el dedo puesto: solo hacia donde puede ir.
    static func desplazamiento(escondida: Bool, traslacion: CGFloat) -> CGFloat {
        escondida ? min(0, max(-recorrido, traslacion)) : max(0, min(recorrido, traslacion))
    }
}
