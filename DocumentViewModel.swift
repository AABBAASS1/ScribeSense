import SwiftUI
import Vision
import VisionKit
import ARKit
import PDFKit

// UIKit import needed for UIImage processing with Vision framework
import UIKit

/// One hazardous region in the scanned page image (normalized rect + confidence 0–1).
struct HazardRegion: Sendable {
    let rect: CGRect
    let confidence: Double
}

/// MVVM ViewModel: coordinates document scanning, text recognition, and analysis.
@MainActor
final class DocumentViewModel: ObservableObject, @unchecked Sendable {

    @Published var extractedText: String = ""
    @Published var summary: String = ""
    @Published var highlightBoxes: [CGRect] = []
    /// Bounding boxes (normalized) for text blocks that contain predatory/hazardous language.
    @Published var hazardousHighlightBoxes: [CGRect] = []
    /// Bounding boxes with per-block hazard confidence (0–1), used for red-intensity overlay.
    @Published var hazardRegions: [HazardRegion] = []
    @Published var scannedImageData: Data?
    @Published var isShowingScanner: Bool = false
    @Published var isShowingARScanner: Bool = false
    @Published var isShowingPhotoPicker: Bool = false
    @Published var isProcessing: Bool = false
    @Published var hasAnalyzed: Bool = false
    @Published var errorMessage: String?
    @Published var arErrorMessage: String?

    private let analysisEngine = AnalysisEngine.shared

    func resetToHome() {
        extractedText = ""
        summary = ""
        highlightBoxes = []
        hazardousHighlightBoxes = []
        hazardRegions = []
        scannedImageData = nil
        errorMessage = nil
        arErrorMessage = nil
        hasAnalyzed = false
        isProcessing = false
        isShowingScanner = false
        isShowingARScanner = false
        isShowingPhotoPicker = false
    }

    /// Call when the user completes a scan. Runs text recognition and analysis.
    func processScan(_ scan: VNDocumentCameraScan) {
        isProcessing = true
        hasAnalyzed = true
        errorMessage = nil
        extractedText = ""
        summary = ""
        highlightBoxes = []
        hazardousHighlightBoxes = []
        hazardRegions = []
        scannedImageData = nil

        Task {
            var fullText: [String] = []
            var allBoxes: [CGRect] = []
            var allBlocks: [(text: String, box: CGRect)] = []

            for pageIndex in 0 ..< scan.pageCount {
                let image = scan.imageOfPage(at: pageIndex)
                if pageIndex == 0 {
                    await MainActor.run { 
                        if let imageData = image.pngData() {
                            scannedImageData = imageData
                        }
                    }
                }
                let (text, boxes, blocks) = await recognizeTextWithBlocks(in: image)
                fullText.append(text)
                allBoxes.append(contentsOf: boxes)
                allBlocks.append(contentsOf: blocks)
            }

            // Classify each recognized block individually using the AnalysisEngine hazard score.
            let scores: [Double] = allBlocks.map { analysisEngine.hazardScore(text: $0.text) }

            let hazardousBoxes: [CGRect] = scores.enumerated()
                .filter { $0.element >= 0.7 }
                .map { allBlocks[$0.offset].box }
            let regions: [HazardRegion] = scores.enumerated()
                .compactMap { (idx, score) in
                    score >= 0.7 ? HazardRegion(rect: allBlocks[idx].box, confidence: score) : nil
                }

            let combined = fullText.joined(separator: "\n\n")
            await MainActor.run {
                extractedText = combined
                highlightBoxes = allBoxes
                hazardousHighlightBoxes = hazardousBoxes
                hazardRegions = regions
                if !combined.isEmpty {
                    summary = analysisEngine.analyzeDocument(text: combined)
                    print("[ScribeSense] Extracted text:\n\(combined)")
                    print("[ScribeSense] Summary: \(summary)")
                    print("[ScribeSense] Hazardous regions: \(hazardousBoxes.count)")
                } else {
                    summary = analysisEngine.analyzeDocument(text: "")
                    print("[ScribeSense] No text extracted.")
                }
                isProcessing = false
            }
        }
    }

    /// Recognizes text in an image; returns combined text, all boxes, and per-block (text, box) for hazardous analysis.
    private func recognizeTextWithBlocks(in image: UIImage) async -> (String, [CGRect], [(text: String, box: CGRect)]) {
        guard let cgImage = image.cgImage else { return ("", [], []) }
        return await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                return ("", [], [])
            }
            let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
            var blocks: [(text: String, box: CGRect)] = []
            var strings: [String] = []
            for obs in observations {
                let box = Self.normalizedRectTopLeft(obs.boundingBox)
                guard let str = obs.topCandidates(1).first?.string else { continue }
                strings.append(str)
                blocks.append((str, box))
            }
            let text = strings.joined(separator: " ")
            let boxes = blocks.map { $0.box }
            return (text, boxes, blocks)
        }.value
    }

    /// Converts Vision bounding box (origin bottom-left, normalized) to top-left normalized rect.
    /// Marked nonisolated so it can be called from Task.detached (background) context.
    private nonisolated static func normalizedRectTopLeft(_ visionBox: CGRect) -> CGRect {
        let y = 1 - visionBox.origin.y - visionBox.height
        return CGRect(x: visionBox.origin.x, y: y, width: visionBox.width, height: visionBox.height)
    }

    /// Presents the document scanner only when supported (e.g. on a real device). On Simulator, never present (avoids crash).
    func showScanner() {
        #if targetEnvironment(simulator)
        errorMessage = "Document scanning isn't available in the Simulator. Use a real iPhone or iPad to scan."
        return
        #endif
        guard VNDocumentCameraViewController.isSupported else {
            errorMessage = "Document scanning isn't available here. Use a real iPhone or iPad to scan—the Simulator has no camera."
            return
        }
        errorMessage = nil
        isShowingScanner = true
    }

    func dismissScanner() { isShowingScanner = false }

    /// Presents the live AR legal scanner (Vision + RealityKit). Requires ARKit support. Never present on Simulator (avoids crash).
    func showARScanner() {
        #if targetEnvironment(simulator)
        arErrorMessage = "AR scanning isn't available in the Simulator. Use a real iPhone or iPad."
        return
        #endif
        guard ARWorldTrackingConfiguration.isSupported else {
            arErrorMessage = "AR isn't available on this device. Use a supported iPhone or iPad."
            return
        }
        arErrorMessage = nil
        isShowingARScanner = true
    }

    func dismissARScanner() { isShowingARScanner = false }
    func clearARError() { arErrorMessage = nil }

    func clearError() { errorMessage = nil }

    /// Shows the photo picker to import an existing document image from the Photos library.
    func showPhotoPicker() {
        isShowingPhotoPicker = true
    }

    func dismissPhotoPicker() {
        isShowingPhotoPicker = false
    }

    /// Processes a single still image (e.g. from the photo library) using the same OCR + hazard pipeline as a scanned page.
    func processImage(_ image: UIImage) {
        isProcessing = true
        hasAnalyzed = true
        errorMessage = nil
        extractedText = ""
        summary = ""
        highlightBoxes = []
        hazardousHighlightBoxes = []
        hazardRegions = []
        scannedImageData = image.pngData()

        Task {
            let (text, boxes, blocks) = await recognizeTextWithBlocks(in: image)

            // Classify each recognized block individually using the AnalysisEngine hazard score.
            let scores: [Double] = blocks.map { analysisEngine.hazardScore(text: $0.text) }

            let hazardousBoxes: [CGRect] = scores.enumerated()
                .filter { $0.element >= 0.7 }
                .map { blocks[$0.offset].box }
            let regions: [HazardRegion] = scores.enumerated()
                .compactMap { (idx, score) in
                    score >= 0.7 ? HazardRegion(rect: blocks[idx].box, confidence: score) : nil
                }

            await MainActor.run {
                extractedText = text
                highlightBoxes = boxes
                hazardousHighlightBoxes = hazardousBoxes
                hazardRegions = regions
                if !text.isEmpty {
                    summary = analysisEngine.analyzeDocument(text: text)
                    print("[ScribeSense] Imported image text:\n\(text)")
                    print("[ScribeSense] Summary: \(summary)")
                    print("[ScribeSense] Hazardous regions (photo): \(hazardousBoxes.count)")
                } else {
                    summary = analysisEngine.analyzeDocument(text: "")
                    print("[ScribeSense] No text extracted from imported photo.")
                }
                isProcessing = false
            }
        }
    }

    func processImportedText(_ text: String) {
        isProcessing = true
        hasAnalyzed = true
        errorMessage = nil
        extractedText = ""
        summary = ""
        highlightBoxes = []
        hazardousHighlightBoxes = []
        hazardRegions = []
        scannedImageData = nil

        Task {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            await MainActor.run {
                extractedText = trimmed
                summary = analysisEngine.analyzeDocument(text: trimmed)
                isProcessing = false
            }
        }
    }

    func importFile(url: URL) {
        isProcessing = true
        hasAnalyzed = true
        errorMessage = nil
        extractedText = ""
        summary = ""
        highlightBoxes = []
        hazardousHighlightBoxes = []
        hazardRegions = []
        scannedImageData = nil

        Task {
            let didStart = url.startAccessingSecurityScopedResource()
            defer {
                if didStart {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            let text: String
            if url.pathExtension.lowercased() == "txt" {
                text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
            } else if url.pathExtension.lowercased() == "pdf" {
                text = PDFDocument(url: url)?.string ?? ""
            } else {
                text = ""
            }

            await MainActor.run {
                extractedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
                summary = analysisEngine.analyzeDocument(text: extractedText)
                isProcessing = false
            }
        }
    }
}

