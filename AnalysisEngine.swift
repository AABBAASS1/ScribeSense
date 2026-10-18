import Foundation
import CoreML
import NaturalLanguage

/// Result of analyzing a sentence for predatory language.
struct ClauseAnalysisResult: Sendable {
    let isPredatory: Bool
    let simpleEnglishSummary: String
    let confidence: Double
}

/// Detailed analysis for a detected sentence including its position in the source text
struct SentenceAnalysis: Sendable {
    /// The exact sentence text as detected by NLTokenizer
    let sentence: String
    /// The sentence range in the original string (UTF-16 based, suitable for mapping to attributed text/vision results)
    let range: NSRange
    /// The analysis result for this sentence
    let result: ClauseAnalysisResult
}

/// On-device analysis engine combining keyword detection and ML model for commitment detection
final class AnalysisEngine: @unchecked Sendable {

    static let shared = AnalysisEngine()
    
    /// ML model for commitment detection
    private var commitmentModel: MLModel?
    
    /// Keywords and phrases treated as "dangerous," mapped to a risk weight (0.0 to 1.0)
    private let dangerKeywords: [String: Double] = [
        "irrevocable": 0.9,
        "waive": 0.85,
        "indemnify": 0.8,
        "sole discretion": 0.9,
        "non-refundable": 0.75,
        "liquidated damages": 0.8,
        "binding arbitration": 0.85,
        "limitation of liability": 0.7,
        "automatic renewal": 0.7,
        "termination fee": 0.8
    ]

    private init() {
        // Load ML model for commitment detection
        loadMLModel()
        print("test")
    }
    
    /// Load ML model from bundle
    private func loadMLModel() {
        do {
            // Use the auto-generated Scribesense class
            self.commitmentModel = try Scribesense(configuration: MLModelConfiguration()).model
            print("Successfully loaded ML model for commitment detection")
        } catch {
            print("Failed to load ML model: \(error)")
            self.commitmentModel = nil
        }
    }

    /// Debounce interval for AR scanner analysis (in seconds)
    let analysisDebounceInterval: TimeInterval = 1.0

    private func commitmentTriggers(in text: String) -> [String] {
        let lower = text.lowercased()
        return dangerKeywords.keys
            .filter { lower.contains($0.lowercased()) }
            .sorted()
    }
    
    /// Analyze a single sentence using keyword detection and ML model
    func analyzeSentence(_ sentence: String) -> ClauseAnalysisResult {
        let trimmed = sentence.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        guard !trimmed.isEmpty else {
            return ClauseAnalysisResult(
                isPredatory: false,
                simpleEnglishSummary: "No text to analyze.",
                confidence: 0.0
            )
        }

        // First check with ML model for commitment detection
        var mlConfidence: Double = 0.0
        var isCommitment = false
        
        if let model = commitmentModel {
            // Wrap the MLModel in an NLModel to access probabilities
            if let nlModel = try? NLModel(mlModel: model) {
                let hypotheses = nlModel.predictedLabelHypotheses(for: trimmed, maximumCount: 2)
                
                // This looks for the exact probability value for the "Commitment" class
                if let score = hypotheses["Commitment"] {
                    mlConfidence = score
                    isCommitment = score > 0.5
                    print("Exact ML Confidence: \(score)")
                }
            }
        }
        let triggers = commitmentTriggers(in: trimmed)

        // Calculate hazard based on keyword presence
        var bestDangerScore: Double = 0
        for (keyword, score) in dangerKeywords {
            if trimmed.contains(keyword.lowercased()) {
                bestDangerScore = max(bestDangerScore, score)
            }
        }
        
        // Combine ML model simulation and keyword analysis
        // If ML model detects commitment with >70% confidence, mark as predatory
        // Otherwise use keyword analysis
        let isPredatory = isCommitment || bestDangerScore >= 0.5
        let finalConfidence = isCommitment ? max(mlConfidence, bestDangerScore) : bestDangerScore

        let summary: String
        if isCommitment {
            if triggers.isEmpty {
                summary = "Potential commitment detected (\(String(format: "%.0f", mlConfidence * 100))% confidence)."
            } else {
                summary = "Potential commitment detected (\(String(format: "%.0f", mlConfidence * 100))% confidence). Spotted \(triggers.count) word\(triggers.count == 1 ? "" : "s"): \(triggers.joined(separator: ", "))."
            }
        } else if isPredatory {
            if triggers.isEmpty {
                summary = "This sentence may commit you to an obligation you didn't intend."
            } else {
                summary = "This sentence may commit you to an obligation you didn't intend. Spotted \(triggers.count) word\(triggers.count == 1 ? "" : "s"): \(triggers.joined(separator: ", "))."
            }
        } else {
            summary = "No obvious commitment language detected in this sentence."
        }

        return ClauseAnalysisResult(
            isPredatory: isPredatory,
            simpleEnglishSummary: summary,
            confidence: finalConfidence
        )
    }
    
    /// Async wrapper for analyzing a clause (used by AR scanner)
    func analyzeClause(text: String) async -> ClauseAnalysisResult {
        return await Task.detached(priority: .userInitiated) { [self] in
            self.analyzeSentence(text)
        }.value
    }
    
    /// Analyze a block of text by detecting sentences and evaluating each with the ML model and keyword logic
    func analyzeTextIntoSentences(_ text: String) -> [ClauseAnalysisResult] {
        let detected = sentences(in: text)
        guard !detected.isEmpty else { return [] }
        return detected.map { analyzeSentence($0) }
    }
    
    /// Async wrapper for analyzing a block of text into sentence results
    func analyzeTextIntoSentencesAsync(_ text: String) async -> [ClauseAnalysisResult] {
        return await Task.detached(priority: .userInitiated) { [self] in
            let detected = sentences(in: text)
            guard !detected.isEmpty else { return [] }
            return detected.map { analyzeSentence($0) }
        }.value
    }
    
    /// Analyze a block of text, printing each detected sentence and returning results with source ranges for mapping back to the original image/scan
    func analyzeTextWithRanges(_ text: String) -> [SentenceAnalysis] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        // Use NLTokenizer to get sentence ranges so results are locatable
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = trimmed
        tokenizer.setLanguage(.english)

        var analyses: [SentenceAnalysis] = []
        tokenizer.enumerateTokens(in: trimmed.startIndex..<trimmed.endIndex) { range, _ in
            let sentence = String(trimmed[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !sentence.isEmpty else { return true }

            // Print each sentence to console for debugging/visibility
            print("[AnalysisEngine] Detected sentence: \(sentence)")

            // Ensure each sentence is analyzed with the ML model and keyword logic
            let result = analyzeSentence(sentence)

            // Compute NSRange for mapping back to original string (UTF-16 based)
            let utf16LowerBound = range.lowerBound.samePosition(in: trimmed.utf16)!
            let utf16UpperBound = range.upperBound.samePosition(in: trimmed.utf16)!
            let location = trimmed.utf16.distance(from: trimmed.utf16.startIndex, to: utf16LowerBound)
            let length = trimmed.utf16.distance(from: utf16LowerBound, to: utf16UpperBound)
            let nsRange = NSRange(location: location, length: length)

            analyses.append(SentenceAnalysis(sentence: sentence, range: nsRange, result: result))
            return true
        }

        return analyses
    }
    
    /// Calculate hazard score for a text block (0.0 to 1.0)
    func hazardScore(text: String) -> Double {
        let result = analyzeSentence(text)
        return result.confidence
    }
    
    /// Split text into sentences using NaturalLanguage to better handle punctuation and locales
    private func sentences(in text: String) -> [String] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        var results: [String] = []
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = trimmed
        tokenizer.setLanguage(.english) // Adjust if you plan to support more locales
        tokenizer.enumerateTokens(in: trimmed.startIndex..<trimmed.endIndex) { range, _ in
            let sentence = String(trimmed[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !sentence.isEmpty { results.append(sentence) }
            
            return true
        }
        print(results)

        return results
    }
    
    /// Analyze an entire document and provide a summary
    func analyzeDocument(text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return "No text found. Try scanning again with better lighting and a flatter page."
        }
        
        let sentences = sentences(in: trimmed)
        
        guard !sentences.isEmpty else {
            return "No text found. Try scanning again with better lighting and a flatter page."
        }
        
        // Iterate over NL-detected sentences and evaluate each with existing hazard/ML logic
        var predatoryCount = 0
        var totalConfidence: Double = 0
        var highConfidenceIssues: [String] = []
        var triggerCounts: [String: Int] = [:]
        
        for sentence in sentences {
            let score = hazardScore(text: sentence)
            print(score)
            print("  ")
            if score >= 0.5 {
                predatoryCount += 1
                totalConfidence += score

                for trigger in commitmentTriggers(in: sentence) {
                    triggerCounts[trigger, default: 0] += 1
                }
                
                if score >= 0.85 && highConfidenceIssues.count < 3 {
                    let preview = sentence.prefix(60)
                    highConfidenceIssues.append(String(preview))
                }
            }
        }
        
        if predatoryCount == 0 {
            return "✓ No obvious commitment language detected."
        } else {
            let avgConfidence = totalConfidence / Double(predatoryCount)
            let percentage = (Double(predatoryCount) / Double(sentences.count)) * 100

            let totalTriggerHits = triggerCounts.values.reduce(0, +)
            let topTriggers = triggerCounts
                .sorted { $0.value > $1.value }
                .prefix(6)
                .map { "\($0.key) (\($0.value))" }

            var summary = "⚠️ Potential commitment language detected.\n"
            summary += "Clauses flagged: \(predatoryCount) (\(String(format: "%.0f", percentage))% of sentences).\n"
            summary += "Words/phrases spotted: \(totalTriggerHits)."
            if !topTriggers.isEmpty {
                summary += "\nTop words: \(topTriggers.joined(separator: ", "))."
            }

            if avgConfidence >= 0.85 {
                summary += "\nThese clauses may lock you into obligations you didn't intend."
            } else {
                summary += "\nReview these clauses before you agree or sign."
            }
            
            if !highConfidenceIssues.isEmpty {
                summary += "\nExamples: "
                summary += highConfidenceIssues.map { "'\($0)...'" }.joined(separator: ", ")
                summary += "."
            }

            summary += "\nIf you're unsure, consider getting a second opinion."
            
            return summary
        }
    }
}

