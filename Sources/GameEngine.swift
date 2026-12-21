import SceneKit
import SwiftUI
import Combine
import UIKit

struct PhysicsCategory {
    static let player: Int = 1 << 0
    static let ground: Int = 1 << 1
    static let lava: Int   = 1 << 2
    static let goal: Int   = 1 << 3
    static let coin: Int   = 1 << 4
}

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
    
    // Nodos pivote para las articulaciones
    var leftArmPivot: SCNNode!
    var rightArmPivot: SCNNode!
    var leftLegPivot: SCNNode!
    var rightLegPivot: SCNNode!
    
    // Controles de movimiento y cámara orbital
    var moveDirection: CGPoint = .zero
    var cameraYaw: Float = 0.0
    var cameraPitch: Float = 0.35
    let cameraDistance: Float = 10.5
    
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
        // Inicializar motor de sonido
        _ = SoundEffects.shared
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
        
        spawnCoins()
    }
    
    func spawnCoins() {
        let coinPositions = [
            SCNVector3(-2, 1.5, -2),
            SCNVector3(2, 1.5, -2),
            SCNVector3(0, 2.5, -8),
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
        coinNode.eulerAngles.x = Float.pi / 2
        
        let rotate = SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 2.0)
        coinNode.runAction(SCNAction.repeatForever(rotate))
        
        coinNode.physicsBody = SCNPhysicsBody(type: .kinematic, shape: nil)
        coinNode.physicsBody?.categoryBitMask = PhysicsCategory.coin
        coinNode.physicsBody?.contactTestBitMask = PhysicsCategory.player
        coinNode.physicsBody?.collisionBitMask = 0
        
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
    
    // MARK: - Avatar con Articulaciones
    private func setupAvatar() {
        playerNode = SCNNode()
        playerNode.position = SCNVector3(0, 3, 0)
        
        torsoNode = createBodyPart(w: 1.0, h: 1.2, l: 0.5, color: skins[selectedSkinIndex].color, pos: SCNVector3(0, 0, 0))
        let head = createBodyPart(w: 0.7, h: 0.7, l: 0.7, color: .systemYellow, pos: SCNVector3(0, 1.0, 0))
        
        playerNode.addChildNode(torsoNode)
        playerNode.addChildNode(head)
        
        leftArmPivot = createLimbWithPivot(w: 0.4, h: 1.1, l: 0.4, color: .systemYellow, pivotPos: SCNVector3(-0.75, 0.55, 0), meshOffset: SCNVector3(0, -0.55, 0))
        rightArmPivot = createLimbWithPivot(w: 0.4, h: 1.1, l: 0.4, color: .systemYellow, pivotPos: SCNVector3(0.75, 0.55, 0), meshOffset: SCNVector3(0, -0.55, 0))
        leftLegPivot = createLimbWithPivot(w: 0.45, h: 1.1, l: 0.45, color: .systemGreen, pivotPos: SCNVector3(-0.27, -0.6, 0), meshOffset: SCNVector3(0, -0.55, 0))
        rightLegPivot = createLimbWithPivot(w: 0.45, h: 1.1, l: 0.45, color: .systemGreen, pivotPos: SCNVector3(0.27, -0.6, 0), meshOffset: SCNVector3(0, -0.55, 0))
        
        [leftArmPivot, rightArmPivot, leftLegPivot, rightLegPivot].forEach { playerNode.addChildNode($0) }
        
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
    
    private func createLimbWithPivot(w: CGFloat, h: CGFloat, l: CGFloat, color: UIColor, pivotPos: SCNVector3, meshOffset: SCNVector3) -> SCNNode {
        let pivotNode = SCNNode()
        pivotNode.position = pivotPos
        let limbMesh = createBodyPart(w: w, h: h, l: l, color: color, pos: meshOffset)
        pivotNode.addChildNode(limbMesh)
        return pivotNode
    }
    
    func selectOrBuySkin(at index: Int) {
        if skins[index].isUnlocked {
            selectedSkinIndex = index
            torsoNode.geometry?.firstMaterial?.diffuse.contents = skins[index].color
            statusMessage = "Equipado: \(skins[index].name)"
            SoundEffects.shared.playCoin()
        } else if coins >= skins[index].price {
            coins -= skins[index].price
            skins[index].isUnlocked = true
            selectedSkinIndex = index
            torsoNode.geometry?.firstMaterial?.diffuse.contents = skins[index].color
            statusMessage = "¡Compraste \(skins[index].name)!"
            SoundEffects.shared.playWin()
        } else {
            statusMessage = "Te faltan monedas para \(skins[index].name)"
        }
    }
    
    // MARK: - Cámara Orbital y Bucle Principal
    private func setupCamera() {
        cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.position = SCNVector3(0, 6, 10)
        scene.rootNode.addChildNode(cameraNode)
    }
    
    func rotateCamera(deltaX: CGFloat, deltaY: CGFloat) {
        let sensitivity: Float = 0.008
        cameraYaw -= Float(deltaX) * sensitivity
        cameraPitch += Float(deltaY) * sensitivity
        cameraPitch = max(0.05, min(1.3, cameraPitch))
    }
    
    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        guard let body = playerNode.physicsBody else { return }
        
        let speed: Float = 6.0
        let inputX = Float(moveDirection.x)
        let inputZ = Float(moveDirection.y)
        
        let forwardX = -sin(cameraYaw)
        let forwardZ = -cos(cameraYaw)
        let rightX = cos(cameraYaw)
        let rightZ = -sin(cameraYaw)
        
        let worldMoveX = (rightX * inputX + forwardX * (-inputZ)) * speed
        let worldMoveZ = (rightZ * inputX + forwardZ * (-inputZ)) * speed
        
        body.velocity = SCNVector3(worldMoveX, body.velocity.y, worldMoveZ)
        
        let inputMagnitude = Float(hypot(moveDirection.x, moveDirection.y))
        
        if inputMagnitude > 0.05 {
            playerNode.eulerAngles.y = atan2(worldMoveX, worldMoveZ)
            
            if isGrounded {
                let walkFrequency: Float = 12.0
                let maxSwingAngle: Float = 0.75
                let swing = sin(Float(time) * walkFrequency) * maxSwingAngle * min(inputMagnitude, 1.0)
                
                leftLegPivot.eulerAngles.x = swing
                rightLegPivot.eulerAngles.x = -swing
                leftArmPivot.eulerAngles.x = -swing
                rightArmPivot.eulerAngles.x = swing
            } else {
                leftArmPivot.eulerAngles.x = -0.5
                rightArmPivot.eulerAngles.x = -0.5
                leftLegPivot.eulerAngles.x = 0.2
                rightLegPivot.eulerAngles.x = -0.2
            }
        } else {
            let damping: Float = 0.8
            leftLegPivot.eulerAngles.x *= damping
            rightLegPivot.eulerAngles.x *= damping
            leftArmPivot.eulerAngles.x *= damping
            rightArmPivot.eulerAngles.x *= damping
        }
        
        let targetPos = SCNVector3(playerNode.position.x, playerNode.position.y + 1.0, playerNode.position.z)
        let horizontalDistance = cameraDistance * cos(cameraPitch)
        let verticalOffset = cameraDistance * sin(cameraPitch)
        
        let camX = targetPos.x + horizontalDistance * sin(cameraYaw)
        let camZ = targetPos.z + horizontalDistance * cos(cameraYaw)
        let camY = targetPos.y + verticalOffset
        
        cameraNode.position = SCNVector3(camX, camY, camZ)
        cameraNode.look(at: targetPos)
        
        if playerNode.position.y < -10 {
            SoundEffects.shared.playLava()
            respawnPlayer(message: "¡Te caíste! Inténtalo de nuevo.")
        }
    }
    
    func jump() {
        if isGrounded {
            playerNode.physicsBody?.applyForce(SCNVector3(0, 8.5, 0), asImpulse: true)
            isGrounded = false
            SoundEffects.shared.playJump()
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
    
    func respawnPlayer(message: String) {
        DispatchQueue.main.async {
            self.statusMessage = message
        }
        playerNode.physicsBody?.velocity = SCNVector3Zero
        playerNode.position = SCNVector3(0, 3, 0)
    }
    
    // MARK: - Colisiones con Sonido y Vibración
    func physicsWorld(_ world: SCNPhysicsWorld, didBegin contact: SCNPhysicsContact) {
        let maskA = contact.nodeA.physicsBody?.categoryBitMask ?? 0
        let maskB = contact.nodeB.physicsBody?.categoryBitMask ?? 0
        let combined = maskA | maskB
        
        if combined & PhysicsCategory.ground != 0 {
            isGrounded = true
        }
        if combined & PhysicsCategory.lava != 0 {
            SoundEffects.shared.playLava()
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            respawnPlayer(message: "¡Tocaste la lava!")
        }
        if combined & PhysicsCategory.goal != 0 {
            SoundEffects.shared.playWin()
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            DispatchQueue.main.async {
                self.statusMessage = "🏆 ¡GANASTE! Reapareciendo monedas..."
                self.spawnCoins()
            }
            respawnPlayer(message: "🏆 ¡GANASTE! Más monedas disponibles.")
        }
        if combined & PhysicsCategory.coin != 0 {
            let coinNode = (maskA == PhysicsCategory.coin) ? contact.nodeA : contact.nodeB
            if coinNode.parent != nil {
                coinNode.removeFromParentNode()
                SoundEffects.shared.playCoin()
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                DispatchQueue.main.async {
                    self.coins += 1
                    self.statusMessage = "+1 Moneda recolectada"
                }
            }
        }
    }
}
