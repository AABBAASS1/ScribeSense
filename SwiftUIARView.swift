import SwiftUI
import ARKit
import RealityKit
import Vision

/// One detected text block with its normalized bounding box (Vision: origin bottom-left, 0–1).
public struct DetectedTextBlock: Sendable {
    let text: String
    let boundingBox: CGRect
}

/// SwiftUI-native AR view for real-time document scanning with Vision OCR and RealityKit overlays.
public struct SwiftUIARView: UIViewRepresentable {
    
    @Binding var isDismissed: Bool
    
    public init(isDismissed: Binding<Bool>) {
        self._isDismissed = isDismissed
    }
    
    public func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)
        arView.session.delegate = context.coordinator
        context.coordinator.setup(arView: arView)
        
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal, .vertical]
        arView.session.run(config)
        
        return arView
    }
    
    public func updateUIView(_ uiView: ARView, context: Context) {}
    
    public func makeCoordinator() -> Coordinator {
        Coordinator()
    }
    
    public class Coordinator: NSObject, ARSessionDelegate, @unchecked Sendable {
        private weak var arView: ARView?
        private let visionQueue = DispatchQueue(label: "com.scribesense.vision", qos: .userInitiated)
        private var debouncer: Debouncer?
        private var frameCount = 0
        private let throttleEvery = 15
        private var pendingBlocks: [DetectedTextBlock] = []
        private let pendingLock = NSLock()
        private var anchorEntities: [AnchorEntity] = []
        
        public func setup(arView: ARView) {
            self.arView = arView
            self.debouncer = Debouncer(interval: AnalysisEngine.shared.analysisDebounceInterval, queue: visionQueue)
        }
        
        public func session(_ session: ARSession, didUpdate frame: ARFrame) {
            frameCount += 1
            guard frameCount % throttleEvery == 0 else { return }
            
            let pixelBuffer = frame.capturedImage
            
            visionQueue.async { [weak self] in
                self?.processFrame(pixelBuffer: pixelBuffer)
            }
        }
        
        private func processFrame(pixelBuffer: CVPixelBuffer) {
            let request = VNRecognizeTextRequest { [weak self] request, error in
                guard let self = self else { return }
                
                guard let observations = request.results as? [VNRecognizedTextObservation] else { return }
                let blocks = observations.compactMap { obs -> DetectedTextBlock? in
                    guard let top = obs.topCandidates(1).first else { return nil }
                    return DetectedTextBlock(text: top.string, boundingBox: obs.boundingBox)
                }
                guard !blocks.isEmpty else { return }
                self.enqueueAndDebounce(blocks: blocks)
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
            do {
                try handler.perform([request])
            } catch {
                print("VNImageRequestHandler.perform failed: \(error)")
            }
        }
        
        private func enqueueAndDebounce(blocks: [DetectedTextBlock]) {
            pendingLock.withLock {
                pendingBlocks = blocks
            }
            debouncer?.schedule {
                Task { @MainActor [weak self] in
                    await self?.runAnalysis()
                }
            }
        }
        
        @MainActor
        private func runAnalysis() async {
            let blocks = pendingLock.withLock { pendingBlocks }
            guard !blocks.isEmpty else { return }
            guard let arView = self.arView else { return }
            let viewSize = arView.bounds.size
            
            for block in blocks {
                let result = await AnalysisEngine.shared.analyzeClause(text: block.text)
                guard result.isPredatory else { continue }
                await placeHighlight(for: block, in: arView, viewSize: viewSize)
            }
        }
        
        @MainActor
        private func placeHighlight(for block: DetectedTextBlock, in arView: ARView, viewSize: CGSize) async {
            let box = block.boundingBox
            let centerNormX = box.midX
            let centerNormY = box.midY
            let viewX = centerNormX * viewSize.width
            let viewY = (1 - centerNormY) * viewSize.height
            let point = CGPoint(x: viewX, y: viewY)
            
            let query = arView.makeRaycastQuery(from: point, allowing: .estimatedPlane, alignment: .any)
            guard let query = query else { return }
            let results = arView.session.raycast(query)
            guard let first = results.first else { return }
            
            let anchor = AnchorEntity(world: first.worldTransform)
            let entity = makeRedHighlightEntity()
            anchor.addChild(entity)
            arView.scene.addAnchor(anchor)
            anchorEntities.append(anchor)
        }
        
        @MainActor
        private func makeRedHighlightEntity() -> ModelEntity {
            let mesh = MeshResource.generatePlane(width: 0.15, height: 0.04)
            let material = SimpleMaterial(color: UIColor(Theme.error).withAlphaComponent(0.5), roughness: 0.2, isMetallic: false)
            let entity = ModelEntity(mesh: mesh, materials: [material])
            return entity
        }
        
        @MainActor
        private func clearAnchors() {
            guard let arView = self.arView else { return }
            for anchor in anchorEntities {
                arView.scene.removeAnchor(anchor)
            }
            anchorEntities.removeAll()
        }
        
        deinit {
            // Clean up resources
            arView?.session.pause()
            debouncer?.cancel()
        }
    }
}

