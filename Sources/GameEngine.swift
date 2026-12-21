import SceneKit
import SwiftUI
import Combine

// Categorías de colisión para detectar qué toca el jugador
struct PhysicsCategory {
    static let player: Int = 1 << 0
    static let ground: Int = 1 << 1
    static let lava: Int   = 1 << 2
    static let goal: Int   = 1 << 3
}

class GameEngine: NSObject, ObservableObject, SCNSceneRendererDelegate, SCNPhysicsContactDelegate {
    let scene = SCNScene()
    var playerNode: SCNNode!
    var cameraNode: SCNNode!
    
    // Estado del joystick (-1.0 a 1.0)
    var moveDirection: CGPoint = .zero
    var isGrounded: Bool = false
    
    @Published var statusMessage: String = "¡Llega a la plataforma dorada!"
    
    override init() {
        super.init()
        setupWorld()
        setupAvatar()
        setupCamera()
        scene.physicsWorld.contactDelegate = self
    }
    
    // MARK: - Construcción del Mundo (Obby)
    private func setupWorld() {
        scene.background.contents = UIColor.systemCyan // Cielo azul
        
        // Luz direccional (Sol)
        let sunNode = SCNNode()
        sunNode.light = SCNLight()
        sunNode.light?.type = .directional
        sunNode.light?.castsShadow = true
        sunNode.eulerAngles = SCNVector3(-Float.pi / 3, Float.pi / 4, 0)
        scene.rootNode.addChildNode(sunNode)
        
        // Luz ambiental
        let ambientLight = SCNNode()
        ambientLight.light = SCNLight()
        ambientLight.light?.type = .ambient
        ambientLight.light?.intensity = 400
        scene.rootNode.addChildNode(ambientLight)
        
        // Plataforma inicial
        addBlock(size: SCNVector3(8, 1, 8), pos: SCNVector3(0, 0, 0), color: .systemGreen, category: PhysicsCategory.ground)
        
        // Plataformas de salto (Obby)
        addBlock(size: SCNVector3(4, 1, 4), pos: SCNVector3(0, 0.5, -8), color: .systemBlue, category: PhysicsCategory.ground)
        addBlock(size: SCNVector3(4, 1, 4), pos: SCNVector3(4, 1.0, -14), color: .systemBlue, category: PhysicsCategory.ground)
        
        // Bloque de Lava (Te reinicia si lo tocas)
        addBlock(size: SCNVector3(3, 0.5, 3), pos: SCNVector3(0, 1.1, -8), color: .systemRed, category: PhysicsCategory.lava)
        
        // Meta
        addBlock(size: SCNVector3(6, 1, 6), pos: SCNVector3(0, 1.5, -21), color: .systemYellow, category: PhysicsCategory.goal)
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
    
    // MARK: - Avatar Estilo Bloques
    private func setupAvatar() {
        playerNode = SCNNode()
        playerNode.position = SCNVector3(0, 3, 0)
        
        // Torso
        let torso = createBodyPart(w: 1.0, h: 1.2, l: 0.5, color: .systemBlue, pos: SCNVector3(0, 0, 0))
        // Cabeza
        let head = createBodyPart(w: 0.7, h: 0.7, l: 0.7, color: .systemYellow, pos: SCNVector3(0, 1.0, 0))
        // Brazos
        let leftArm = createBodyPart(w: 0.4, h: 1.1, l: 0.4, color: .systemYellow, pos: SCNVector3(-0.75, 0, 0))
        let rightArm = createBodyPart(w: 0.4, h: 1.1, l: 0.4, color: .systemYellow, pos: SCNVector3(0.75, 0, 0))
        // Piernas
        let leftLeg = createBodyPart(w: 0.45, h: 1.1, l: 0.45, color: .systemGreen, pos: SCNVector3(-0.27, -1.15, 0))
        let rightLeg = createBodyPart(w: 0.45, h: 1.1, l: 0.45, color: .systemGreen, pos: SCNVector3(0.27, -1.15, 0))
        
        [torso, head, leftArm, rightArm, leftLeg, rightLeg].forEach { playerNode.addChildNode($0) }
        
        // Físicas del jugador (cápsula invisible para que no se trabe en bordes)
        let physicsShape = SCNPhysicsShape(geometry: SCNCapsule(capRadius: 0.6, height: 3.0), options: nil)
        playerNode.physicsBody = SCNPhysicsBody(type: .dynamic, shape: physicsShape)
        playerNode.physicsBody?.angularVelocityFactor = SCNVector3(0, 0, 0) // Evita que se caiga de lado
        playerNode.physicsBody?.categoryBitMask = PhysicsCategory.player
        playerNode.physicsBody?.contactTestBitMask = PhysicsCategory.ground | PhysicsCategory.lava | PhysicsCategory.goal
        
        scene.rootNode.addChildNode(playerNode)
    }
    
    private func createBodyPart(w: CGFloat, h: CGFloat, l: CGFloat, color: UIColor, pos: SCNVector3) -> SCNNode {
        let geo = SCNBox(width: w, height: h, length: l, chamferRadius: 0.05)
        geo.firstMaterial?.diffuse.contents = color
        let node = SCNNode(geometry: geo)
        node.position = pos
        return node
    }
    
    // MARK: - Cámara Tercera Persona
    private func setupCamera() {
        cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.position = SCNVector3(0, 6, 10)
        scene.rootNode.addChildNode(cameraNode)
    }
    
    // MARK: - Bucle del Juego (60 FPS)
    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        guard let body = playerNode.physicsBody else { return }
        
        // Movimiento desde el joystick
        let speed: Float = 6.0
        let velocityX = Float(moveDirection.x) * speed
        let velocityZ = Float(moveDirection.y) * speed
        
        body.velocity = SCNVector3(velocityX, body.velocity.y, velocityZ)
        
        // Rotar el avatar hacia donde camina
        if moveDirection != .zero {
            let angle = atan2(velocityX, velocityZ)
            playerNode.eulerAngles.y = angle
        }
        
        // Actualizar posición de cámara suavemente detrás del jugador
        let targetCamPos = SCNVector3(playerNode.position.x, playerNode.position.y + 5, playerNode.position.z + 9)
        cameraNode.position = targetCamPos
        cameraNode.look(at: playerNode.position)
        
        // Si cae al vacío, reiniciar
        if playerNode.position.y < -10 {
            respawnPlayer(message: "¡Te caíste! Inténtalo de nuevo.")
        }
    }
    
    // MARK: - Acciones y Colisiones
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
                self.statusMessage = "🏆 ¡GANASTE EL OBBY!"
            }
        }
    }
}
