import SwiftUI
import SceneKit

struct ContentView: View {
    @StateObject private var engine = GameEngine()
    @State private var dragOffset: CGSize = .zero
    
    var body: some View {
        ZStack {
            // Pantalla 3D
            SceneView(
                scene: engine.scene,
                pointOfView: engine.cameraNode,
                delegate: engine
            )
            .ignoresSafeArea()
            
            // HUD Superior (Mensajes)
            VStack {
                Text(engine.statusMessage)
                    .font(.headline)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial)
                    .cornerRadius(12)
                    .padding(.top, 20)
                
                Spacer()
                
                // Controles Inferiores
                HStack {
                    // Joystick Virtual (Izquierda)
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.25))
                            .frame(width: 120, height: 120)
                        
                        Circle()
                            .fill(Color.white.opacity(0.8))
                            .frame(width: 50, height: 50)
                            .offset(dragOffset)
                            .gesture(
                                DragGesture()
                                    .onChanged { value in
                                        let maxRadius: CGFloat = 35
                                        let vector = CGVector(dx: value.translation.width, dy: value.translation.height)
                                        let distance = sqrt(vector.dx * vector.dx + vector.dy * vector.dy)
                                        
                                        if distance <= maxRadius {
                                            dragOffset = value.translation
                                        } else {
                                            let angle = atan2(vector.dy, vector.dx)
                                            dragOffset = CGSize(width: cos(angle) * maxRadius, height: sin(angle) * maxRadius)
                                        }
                                        
                                        // Normalizar de -1 a 1
                                        engine.moveDirection = CGPoint(
                                            x: dragOffset.width / maxRadius,
                                            y: dragOffset.height / maxRadius
                                        )
                                    }
                                    .onEnded { _ in
                                        dragOffset = .zero
                                        engine.moveDirection = .zero
                                    }
                            )
                    }
                    .padding(.leading, 30)
                    
                    Spacer()
                    
                    // Botón de Salto (Derecha)
                    Button(action: {
                        engine.jump()
                    }) {
                        Circle()
                            .fill(Color.white.opacity(0.35))
                            .frame(width: 80, height: 80)
                            .overlay(
                                Image(systemName: "arrow.up")
                                    .font(.title.bold())
                                    .foregroundColor(.white)
                            )
                    }
                    .padding(.trailing, 30)
                }
                .padding(.bottom, 30)
            }
        }
    }
}
