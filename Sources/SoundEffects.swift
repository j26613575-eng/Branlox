import AVFoundation

class SoundEffects {
    static let shared = SoundEffects()
    
    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let sampleRate: Double = 44100.0
    
    private init() {
        setupAudioSession()
        
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        engine.attach(playerNode)
        engine.connect(playerNode, to: engine.mainMixerNode, format: format)
        
        do {
            try engine.start()
        } catch {
            print("Error iniciando motor de audio: \(error)")
        }
    }
    
    private func setupAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Error configurando sesión de audio: \(error)")
        }
    }
    
    // 1. Sonido de Salto (barrido ascendente tipo "boing" retro)
    func playJump() {
        playSweep(startFreq: 220, endFreq: 580, duration: 0.16, waveType: .square)
    }
    
    // 2. Sonido de Moneda (doble tono agudo clásico)
    func playCoin() {
        playTone(freq: 987.77, duration: 0.08, waveType: .sine) // Nota Si5
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            self.playTone(freq: 1318.51, duration: 0.22, waveType: .sine) // Nota Mi6
        }
    }
    
    // 3. Sonido de Lava / Daño (barrido descendente grave)
    func playLava() {
        playSweep(startFreq: 260, endFreq: 55, duration: 0.35, waveType: .sawtooth)
    }
    
    // 4. Sonido de Meta / Victoria (arpegio alegre)
    func playWin() {
        let notes: [Double] = [523.25, 659.25, 783.99, 1046.50] // Do, Mi, Sol, Do alto
        for (index, freq) in notes.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.1) {
                self.playTone(freq: freq, duration: 0.18, waveType: .square)
            }
        }
    }
    
    // MARK: - Generador de Ondas
    private enum WaveType {
        case sine, square, sawtooth
    }
    
    private func playTone(freq: Double, duration: Double, waveType: WaveType) {
        playSweep(startFreq: freq, endFreq: freq, duration: duration, waveType: waveType)
    }
    
    private func playSweep(startFreq: Double, endFreq: Double, duration: Double, waveType: WaveType) {
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return }
        buffer.frameLength = frameCount
        
        let channelData = buffer.floatChannelData![0]
        var phase: Double = 0.0
        
        for frame in 0..<Int(frameCount) {
            let progress = Double(frame) / Double(frameCount)
            let currentFreq = startFreq + (endFreq - startFreq) * progress
            let envelope = Float(1.0 - progress) * 0.25 // Volumen suave con desvanecimiento
            
            let sample: Float
            switch waveType {
            case .sine:
                sample = sin(Float(phase))
            case .square:
                sample = sin(Float(phase)) >= 0 ? 1.0 : -1.0
            case .sawtooth:
                sample = Float(2.0 * (phase / (2.0 * .pi) - floor(phase / (2.0 * .pi) + 0.5)))
            }
            
            channelData[frame] = sample * envelope
            phase += (2.0 * .pi * currentFreq) / sampleRate
        }
        
        if !engine.isRunning {
            try? engine.start()
        }
        
        playerNode.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !playerNode.isPlaying {
            playerNode.play()
        }
    }
}
