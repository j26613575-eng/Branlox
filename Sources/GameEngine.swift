import SceneKit
import SwiftUI
import Combine

struct PhysicsCategory {
    static let player: Int = 1 << 0
    static let ground: Int = 1 << 1
    static let lava: Int   = 1 << 2
    static let goal: Int   = 1 << 3
    static let coin: Int   = 1 << 4
}

// Modelo para los artículos de la tienda
struct AvatarSkin: Identifiable {
    let id = UUID()
    let name: String
    let color: UIColor
    let swiftUIColor: Color
    let price: Int
    var isUnlocked: Bool
}

class GameEngine: NSObject, ObservableObject, SCNSceneRendererDelegate, SCNPhysicsContactDelegate {
    let scene = SCNScene()
    var playerNode: SCNNode!
    var torsoNode: SCNNode!
    var cameraNode: SCNNode!
    
    var moveDirection: CGPoint = .zero
    var isGrounded: Bool = false
    
    @Published var statusMessage: String = "¡Recoge monedas y llega a la meta!"
    @Published var coins: Int = 0
    @Published var skins: [AvatarSkin] = [
        AvatarSkin(name: "Clásico Azul", color: .systemBlue, swiftUIColor: .blue, price: 0, isUnlocked: true),
        AvatarSkin(name: "Fuego Rojo", color: .systemRed, swiftUIColor: .red, price: 2, isUnlocked: false),
        AvatarSkin(name: "Ninja Oscuro", color: .darkGray, swiftUIColor: .gray, price: 4, isUnlocked: false),
        AvatarSkin(name: "Rey Dorado", color: .systemYellow, swiftUIColor: .yellow, price: 6, isUnlocked: false)
    ]
    @Published var selectedSkinIndex: Int = 0
    
    override init() {
        super.init()
        setupWorld()
        setupAvatar()
        setupCamera()
        scene.physicsWorld.contactDelegate = self
    }
    
    // MARK: - Construcción del Mundo y Monedas
    private func setupWorld() {
        scene.background.contents = UIColor.systemCyan
        
        let sunNode = SCNNode()
        sunNode.light = SCNLight()
        sunNode.light?.type = .directional
        sunNode.light?.castsShadow = true
        sunNode.eulerAngles = SCNVector3(-Float.pi / 3, Float.pi / 4, 0)
        scene.rootNode.addChildNode(sunNode)
        
        let ambientLight = SCNNode()
        ambientLight.light = SCNLight()
        ambientLight.light?.type = .ambient
        ambientLight.light?.intensity = 400
        scene.rootNode.addChildNode(ambientLight)
        
        // Plataformas
        addBlock(size: SCNVector3(8, 1, 8), pos: SCNVector3(0, 0, 0), color: .systemGreen, category: PhysicsCategory.ground)
        addBlock(size: SCNVector3(4, 1, 4), pos: SCNVector3(0, 0.5, -8), color: .systemBlue, category: PhysicsCategory.ground)
        addBlock(size: SCNVector3(4, 1, 4), pos: SCNVector3(4, 1.0, -14), color: .systemBlue, category: PhysicsCategory.ground)
        
        // Lava
        addBlock(size: SCNVector3(3, 0.5, 3), pos: SCNVector3(0, 1.1, -8), color: .systemRed, category: PhysicsCategory.lava)
        
        // Meta
        addBlock(size: SCNVector3(6, 1, 6), pos: SCNVector3(0, 1.5, -21), color: .systemYellow, category: PhysicsCategory.goal)
        
        // Monedas repartidas por el mapa
        spawnCoins()
    }
    
    func spawnCoins() {
        let coinPositions = [
            SCNVector3(-2, 1.5, -2),
            SCNVector3(2, 1.5, -2),
            SCNVector3(0, 2.5, -8),  // Encima de la lava (salto arriesgado)
            SCNVector3(4, 2.5, -14),
            SCNVector3(0, 3.0, -19)
        ]
        
        for pos in coinPositions {
            addCoin(at: pos)
        }
    }
    
    private func addCoin(at pos: SCNVector3) {
        let cylinder = SCNCylinder(radius: 0.45, height: 0.15)
        cylinder.firstMaterial?.diffuse.contents = UIColor.systemYellow
        cylinder.firstMaterial?.specular.contents = UIColor.white
        
        let coinNode = SCNNode(geometry: cylinder)
        coinNode.name = "coin"
        coinNode.position = pos
        // Poner la moneda vertical
        coinNode.eulerAngles.x = Float.pi / 2
        
        // Animación de rotación infinita
        let rotate = SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 2.0)
        coinNode.runAction(SCNAction.repeatForever(rotate))
        
        // Física tipo sensor (no frena al jugador al tocarla)
        coinNode.physicsBody = SCNPhysicsBody(type: .kinematic, shape: nil)
        coinNode.physicsBody?.categoryBitMask = PhysicsCategory.coin
        coinNode.physicsBody?.contactTestBitMask = PhysicsCategory.player
        coinNode.physicsBody?.collisionBitMask = 0 // Evita choque físico
        
        scene.rootNode.addChildNode(coinNode)
    }
    
    private func addBlock(size: SCNVector3, pos: SCNVector3, color: UIColor, category: Int) {
        let box = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y), length: CGFloat(size.z), chamferRadius: 0.05)
        box.firstMaterial?.diffuse.contents = color
        
        let node = SCNNode(geometry: box)
        node.position = pos
        node.physicsBody = SCNPhysicsBody(type: .static, shape: nil)
        node.physicsBody?.categoryBitMask = category
        node.physicsBody?.contactTestBitMask = PhysicsCategory.player
        scene.rootNode.addChildNode(node)
    }
    
    // MARK: - Avatar y Tienda
    private func setupAvatar() {
        playerNode = SCNNode()
        playerNode.position = SCNVector3(0, 3, 0)
        
        torsoNode = createBodyPart(w: 1.0, h: 1.2, l: 0.5, color: skins[selectedSkinIndex].color, pos: SCNVector3(0, 0, 0))
        let head = createBodyPart(w: 0.7, h: 0.7, l: 0.7, color: .systemYellow, pos: SCNVector3(0, 1.0, 0))
        let leftArm = createBodyPart(w: 0.4, h: 1.1, l: 0.4, color: .systemYellow, pos: SCNVector3(-0.75, 0, 0))
        let rightArm = createBodyPart(w: 0.4, h: 1.1, l: 0.4, color: .systemYellow, pos: SCNVector3(0.75, 0, 0))
        let leftLeg = createBodyPart(w: 0.45, h: 1.1, l: 0.45, color: .systemGreen, pos: SCNVector3(-0.27, -1.15, 0))
        let rightLeg = createBodyPart(w: 0.45, h: 1.1, l: 0.45, color: .systemGreen, pos: SCNVector3(0.27, -1.15, 0))
        
        [torsoNode, head, leftArm, rightArm, leftLeg, rightLeg].forEach { playerNode.addChildNode($0) }
        
        let physicsShape = SCNPhysicsShape(geometry: SCNCapsule(capRadius: 0.6, height: 3.0), options: nil)
        playerNode.physicsBody = SCNPhysicsBody(type: .dynamic, shape: physicsShape)
        playerNode.physicsBody?.angularVelocityFactor = SCNVector3(0, 0, 0)
        playerNode.physicsBody?.categoryBitMask = PhysicsCategory.player
        playerNode.physicsBody?.contactTestBitMask = PhysicsCategory.ground | PhysicsCategory.lava | PhysicsCategory.goal | PhysicsCategory.coin
        
        scene.rootNode.addChildNode(playerNode)
    }
    
    private func createBodyPart(w: CGFloat, h: CGFloat, l: CGFloat, color: UIColor, pos: SCNVector3) -> SCNNode {
        let geo = SCNBox(width: w, height: h, length: l, chamferRadius: 0.05)
        geo.firstMaterial?.diffuse.contents = color
        let node = SCNNode(geometry: geo)
        node.position = pos
        return node
    }
    
    func selectOrBuySkin(at index: Int) {
        if skins[index].isUnlocked {
            selectedSkinIndex = index
            torsoNode.geometry?.firstMaterial?.diffuse.contents = skins[index].color
            statusMessage = "Equipado: \(skins[index].name)"
        } else if coins >= skins[index].price {
            coins -= skins[index].price
            skins[index].isUnlocked = true
            selectedSkinIndex = index
            torsoNode.geometry?.firstMaterial?.diffuse.contents = skins[index].color
            statusMessage = "¡Compraste \(skins[index].name)!"
        } else {
            statusMessage = "Te faltan monedas para \(skins[index].name)"
        }
    }
    
    // MARK: - Cámara y Bucle Principal
    private func setupCamera() {
        cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.position = SCNVector3(0, 6, 10)
        scene.rootNode.addChildNode(cameraNode)
    }
    
    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        guard let body = playerNode.physicsBody else { return }
        
        let speed: Float = 6.0
        let velocityX = Float(moveDirection.x) * speed
        let velocityZ = Float(moveDirection.y) * speed
        
        body.velocity = SCNVector3(velocityX, body.velocity.y, velocityZ)
        
        if moveDirection != .zero {
            playerNode.eulerAngles.y = atan2(velocityX, velocityZ)
        }
        
        cameraNode.position = SCNVector3(playerNode.position.x, playerNode.position.y + 5, playerNode.position.z + 9)
        cameraNode.look(at: playerNode.position)
        
        if playerNode.position.y < -10 {
            respawnPlayer(message: "¡Te caíste! Inténtalo de nuevo.")
        }
    }
    
    func jump() {
        if isGrounded {
            playerNode.physicsBody?.applyForce(SCNVector3(0, 8.5, 0), asImpulse: true)
            isGrounded = false
        }
    }
    
    func respawnPlayer(message: String) {
        DispatchQueue.main.async {
            self.statusMessage = message
        }
        playerNode.physicsBody?.velocity = SCNVector3Zero
        playerNode.position = SCNVector3(0, 3, 0)
    }
    
    // MARK: - Colisiones
    func physicsWorld(_ world: SCNPhysicsWorld, didBegin contact: SCNPhysicsContact) {
        let maskA = contact.nodeA.physicsBody?.categoryBitMask ?? 0
        let maskB = contact.nodeB.physicsBody?.categoryBitMask ?? 0
        let combined = maskA | maskB
        
        if combined & PhysicsCategory.ground != 0 {
            isGrounded = true
        }
        if combined & PhysicsCategory.lava != 0 {
            respawnPlayer(message: "¡Tocaste la lava!")
        }
        if combined & PhysicsCategory.goal != 0 {
            DispatchQueue.main.async {
                self.statusMessage = "🏆 ¡GANASTE! Reapareciendo monedas..."
                self.spawnCoins() // Vuelve a poner monedas para seguir jugando
            }
            respawnPlayer(message: "🏆 ¡GANASTE! Más monedas disponibles.")
        }
        if combined & PhysicsCategory.coin != 0 {
            let coinNode = (maskA == PhysicsCategory.coin) ? contact.nodeA : contact.nodeB
            // Evitar contar la misma moneda dos veces
            if coinNode.parent != nil {
                coinNode.removeFromParentNode()
                DispatchQueue.main.async {
                    self.coins += 1
                    self.statusMessage = "+1 Moneda recolectada"
                }
            }
        }
    }
}
