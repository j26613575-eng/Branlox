import SwiftUI
import SceneKit

struct ContentView: View {
    @StateObject private var engine = GameEngine()
    @State private var dragOffset: CGSize = .zero
    @State private var lastCameraDrag: CGSize = .zero
    @State private var showShop: Bool = false
    
    var body: some View {
        ZStack {
            // 1. Vista 3D a pantalla completa
            SceneView(
                scene: engine.scene,
                pointOfView: engine.cameraNode,
                delegate: engine
            )
            .ignoresSafeArea()
            
            // 2. Capa táctil transparente para girar la cámara
            Color.clear
                .contentShape(Rectangle())
                .ignoresSafeArea()
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let deltaX = value.translation.width - lastCameraDrag.width
                            let deltaY = value.translation.height - lastCameraDrag.height
                            engine.rotateCamera(deltaX: deltaX, deltaY: deltaY)
                            lastCameraDrag = value.translation
                        }
                        .onEnded { _ in
                            lastCameraDrag = .zero
                        }
                )
            
            // 3. Interfaz optimizada para modo horizontal (Landscape)
            VStack {
                // Barra Superior compacta en una sola línea
                HStack {
                    // Contador de Monedas
                    HStack(spacing: 6) {
                        Image(systemName: "dollarsign.circle.fill")
                            .foregroundColor(.yellow)
                            .font(.title3)
                        Text("\(engine.coins)")
                            .font(.headline.bold())
                            .foregroundColor(.primary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial)
                    .cornerRadius(16)
                    
                    Spacer()
                    
                    // Mensaje de estado en el centro
                    Text(engine.statusMessage)
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial)
                        .cornerRadius(12)
                    
                    Spacer()
                    
                    // Botón de Tienda
                    Button(action: {
                        showShop = true
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "bag.fill")
                            Text("Tienda")
                                .font(.subheadline.bold())
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.orange)
                        .foregroundColor(.white)
                        .cornerRadius(16)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                
                Spacer()
                
                // Controles Inferiores (Joystick izquierda + Salto derecha)
                HStack(alignment: .bottom) {
                    // Joystick Virtual
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.25))
                            .frame(width: 110, height: 110)
                        
                        Circle()
                            .fill(Color.white.opacity(0.8))
                            .frame(width: 46, height: 46)
                            .offset(dragOffset)
                    }
                    .frame(width: 110, height: 110)
                    .contentShape(Circle())
                    .highPriorityGesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let maxRadius: CGFloat = 32
                                let vector = CGVector(dx: value.translation.width, dy: value.translation.height)
                                let distance = sqrt(vector.dx * vector.dx + vector.dy * vector.dy)
                                
                                if distance <= maxRadius {
                                    dragOffset = value.translation
                                } else {
                                    let angle = atan2(vector.dy, vector.dx)
                                    dragOffset = CGSize(width: cos(angle) * maxRadius, height: sin(angle) * maxRadius)
                                }
                                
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
                    
                    Spacer()
                    
                    // Botón de Salto
                    Button(action: {
                        engine.jump()
                    }) {
                        Circle()
                            .fill(Color.white.opacity(0.35))
                            .frame(width: 75, height: 75)
                            .overlay(
                                Image(systemName: "arrow.up")
                                    .font(.title2.bold())
                                    .foregroundColor(.white)
                            )
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
        }
        .sheet(isPresented: $showShop) {
            ShopView(engine: engine, isPresented: $showShop)
        }
    }
}

struct ShopView: View {
    @ObservedObject var engine: GameEngine
    @Binding var isPresented: Bool
    
    var body: some View {
        NavigationView {
            List {
                ForEach(0..<engine.skins.count, id: \.self) { index in
                    let skin = engine.skins[index]
                    HStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(skin.swiftUIColor)
                            .frame(width: 40, height: 40)
                        
                        VStack(alignment: .leading) {
                            Text(skin.name)
                                .font(.headline)
                            Text(skin.isUnlocked ? "Desbloqueado" : "Precio: \(skin.price) monedas")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        Button(action: {
                            engine.selectOrBuySkin(at: index)
                        }) {
                            if engine.selectedSkinIndex == index {
                                Text("Equipado")
                                    .font(.subheadline.bold())
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Color.green.opacity(0.2))
                                    .foregroundColor(.green)
                                    .cornerRadius(8)
                            } else if skin.isUnlocked {
                                Text("Equipar")
                                    .font(.subheadline.bold())
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Color.blue)
                                    .foregroundColor(.white)
                                    .cornerRadius(8)
                            } else {
                                Text("Comprar (\(skin.price))")
                                    .font(.subheadline.bold())
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(engine.coins >= skin.price ? Color.orange : Color.gray.opacity(0.4))
                                    .foregroundColor(.white)
                                    .cornerRadius(8)
                            }
                        }
                        .disabled(!skin.isUnlocked && engine.coins < skin.price)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Tienda de Avatar (Monedas: \(engine.coins))")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cerrar") {
                        isPresented = false
                    }
                }
            }
        }
    }
}
