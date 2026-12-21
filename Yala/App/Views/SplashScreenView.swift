//
//  SplashScreenView.swift
//  Yala
//
//  Animated splash screen with Yala branding.
//

import SwiftUI

struct SplashScreenView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Animation states
    // Logo starts at same size as launch screen (120px) then grows to 280px
    // 120/280 ≈ 0.43
    @State private var logoScale: CGFloat = 0.43
    @State private var logoOpacity: Double = 1  // Visible immediately for seamless transition
    @State private var glowOpacity: Double = 0
    @State private var glowScale: CGFloat = 0.8
    @State private var particles: [Particle] = []
    @State private var isPulsing = false
    /// La entrada de 800 ms y el temporizador de 20 Hz de las partículas, con su parada (card apsn y YAL-518). Vive en un
    /// objeto y no en dos `@State` sueltos: escribir un `@State` después de `onDisappear` no llega a nadie, y el
    /// temporizador creado ahí no lo invalidaba nadie.
    @State private var continuousAnimations = SplashContinuousAnimations()

    // Particle model
    struct Particle: Identifiable {
        let id = UUID()
        var x: CGFloat
        var y: CGFloat
        var size: CGFloat
        var opacity: Double
        var speed: CGFloat
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Solid background
                Color.electricIndigo
                    .ignoresSafeArea()

                // Floating particles
                ForEach(particles) { particle in
                    Circle()
                        .fill(Color.white.opacity(particle.opacity))
                        .frame(width: particle.size, height: particle.size)
                        .position(x: particle.x, y: particle.y)
                }

                // Glow effect behind logo
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.white.opacity(0.3),
                                Color.white.opacity(0.1),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 30,
                            endRadius: 160
                        )
                    )
                    .frame(width: 320, height: 320)
                    .scaleEffect(glowScale)
                    .opacity(glowOpacity)

                // Logo (3:1 aspect ratio)
                Image("YalaLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 280)
                    .scaleEffect(logoScale)
                    .opacity(logoOpacity)
                    .scaleEffect(isPulsing ? 1.05 : 1.0)
                    .accessibilityLabel("Yala")
            }
            .onAppear {
                // Generate initial particles
                generateParticles(in: geometry.size)

                // Smooth scale animation from launch size to full size
                dsWithAnimation(reduceMotion, .easeInOut(duration: 0.8)) {
                    logoScale = 1
                }

                // Glow fades in after logo grows
                dsWithAnimation(reduceMotion, .easeOut(duration: 0.6).delay(0.4)) {
                    glowOpacity = 1
                    glowScale = 1
                }

                // Start continuous animations after entrance
                continuousAnimations.begin()
                continuousAnimations.scheduleEntrance {
                    startPulseAnimation()
                    // Con Reducir movimiento las partículas se quedan quietas: el temporizador de 20 Hz las movía a
                    // saltos aunque la curva ya respetara el ajuste (card n3iq).
                    if !reduceMotion {
                        startParticleAnimation(in: geometry.size)
                    }
                }
            }
            .onDisappear {
                continuousAnimations.stop()
            }
        }
    }

    // MARK: - Animations

    private func startPulseAnimation() {
        dsWithAnimation(reduceMotion,
            .easeInOut(duration: 1.2)
            .repeatForever(autoreverses: true)
        ) {
            isPulsing = true
        }

        // Glow pulse
        dsWithAnimation(reduceMotion,
            .easeInOut(duration: 1.5)
            .repeatForever(autoreverses: true)
        ) {
            glowScale = 1.15
            glowOpacity = 0.7
        }
    }

    private func generateParticles(in size: CGSize) {
        particles = (0..<15).map { _ in
            Particle(
                x: CGFloat.random(in: 0...size.width),
                y: CGFloat.random(in: 0...size.height),
                size: CGFloat.random(in: 3...8),
                opacity: Double.random(in: 0.1...0.4),
                speed: CGFloat.random(in: 0.3...1.0)
            )
        }
    }

    private func startParticleAnimation(in size: CGSize) {
        // Animate particles floating upward
        continuousAnimations.startTicker(interval: 0.05) {
            dsWithAnimation(reduceMotion, .linear(duration: 0.05)) {
                for i in particles.indices {
                    particles[i].y -= particles[i].speed
                    particles[i].x += CGFloat.random(in: -0.5...0.5)

                    // Reset particle when it goes off screen
                    if particles[i].y < -20 {
                        particles[i].y = size.height + 20
                        particles[i].x = CGFloat.random(in: 0...size.width)
                        particles[i].opacity = Double.random(in: 0.1...0.4)
                    }
                }
            }
        }
    }
}

// MARK: - Animaciones continuas

/// La entrada y el temporizador de las partículas del splash, con una sola parada (YAL-518).
///
/// Medido en 5 de 24 aperturas: si la pantalla se cerraba justo al terminar la espera de 800 ms, la tarea ya había salido
/// del `sleep` y esperaba turno en el hilo principal; `onDisappear` la cancelaba tarde y ella seguía, creando un
/// temporizador de 20 Hz que nadie invalidaba. Las partículas seguían moviéndose con Yala abierta, gastando batería, y
/// cada toque de un XCUITest esperaba 60 s a que la app se quedara quieta. Ahora:
/// - tras la espera, la entrada mira la cancelación y la parada antes de arrancar nada;
/// - `startTicker` no crea temporizador con la parada puesta;
/// - el temporizador se invalida solo si encuentra la parada puesta (cinturón para un tick ya en cola).
@MainActor
final class SplashContinuousAnimations {
    /// La espera de la entrada antes de las animaciones continuas.
    static let entranceDelay: Duration = .milliseconds(800)

    private(set) var isStopped = false
    private(set) var timer: Timer?
    /// La entrada en vuelo (lectura para las pruebas).
    private(set) var entranceTask: Task<Void, Never>?

    /// `true` mientras haya un temporizador vivo.
    var isTicking: Bool { timer?.isValid == true }

    /// La vista aparece (otra vez): retira una parada anterior. La entrada vieja ya quedó cancelada en `stop()`.
    func begin() {
        isStopped = false
    }

    /// Programa la entrada. `wait` es la espera; se inyecta para que una prueba simule la carrera de YAL-518 (la espera
    /// que termina bien justo cuando la vista se va).
    func scheduleEntrance(
        wait: @escaping @MainActor () async throws -> Void = { try await Task.sleep(for: SplashContinuousAnimations.entranceDelay) },
        start: @escaping @MainActor () -> Void
    ) {
        entranceTask?.cancel()
        entranceTask = Task { @MainActor [weak self] in
            do {
                try await wait()
            } catch {
                return  // Cancelada durante la espera: la vista ya no está.
            }
            // La espera pudo terminar bien con la vista ya ida: la cancelación llegó mientras la tarea esperaba turno.
            guard let self, !Task.isCancelled, !self.isStopped else { return }
            start()
        }
    }

    /// Arranca el temporizador de las partículas. Con la parada puesta no crea nada.
    func startTicker(interval: TimeInterval, tick: @escaping @MainActor () -> Void) {
        guard !isStopped else { return }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] firing in
            MainActor.assumeIsolated {
                guard let self, !self.isStopped else {
                    firing.invalidate()
                    return
                }
                tick()
            }
        }
    }

    /// La vista se va: cancela la entrada e invalida el temporizador. Idempotente.
    func stop() {
        isStopped = true
        entranceTask?.cancel()
        entranceTask = nil
        timer?.invalidate()
        timer = nil
    }
}

// MARK: - Preview

#Preview {
    SplashScreenView()
}
