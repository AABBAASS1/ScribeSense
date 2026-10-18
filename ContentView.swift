import SwiftUI
import UIKit

struct ContentView: View {

    @StateObject private var viewModel = DocumentViewModel()
    @State private var isShowingHazardousOverlay = false
    @State private var isShowingLocalPhotoPicker = false
    @State private var isShowingFilePicker = false
    @State private var isShowingStartOptions = false
    @State private var isShowingShareSheet = false
    @State private var isShowingFullText = false
    @State private var isShowingWelcomeAlert = true

    var body: some View {
        NavigationView {
            ZStack {
                VStack(spacing: 20) {
                    if !viewModel.extractedText.isEmpty {
                        resultSection
                    } else if viewModel.hasAnalyzed {
                        noTextFoundState
                    } else {
                        homeState
                    }
                    Spacer(minLength: 0)
                }
                .background(Theme.background)
                if viewModel.isProcessing {
                    analyzingOverlay
                }
            }
            .navigationTitle("ScribeSense")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack {
                        Button {
                            isShowingWelcomeAlert = true
                        } label: {
                            Image(systemName: "info.circle")
                                .foregroundStyle(Theme.primary)
                        }
                        .accessibilityLabel("Show help information")
                        
                        if !viewModel.extractedText.isEmpty || viewModel.hasAnalyzed {
                            Button("Home") {
                                viewModel.resetToHome()
                            }
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if !viewModel.extractedText.isEmpty {
                        Button {
                            isShowingShareSheet = true
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .accessibilityLabel("Share analysis and text")
                    }
                }
            }
            .fullScreenCover(isPresented: $viewModel.isShowingScanner) {
                DocumentScannerView(
                    onScanComplete: { scan in
                        viewModel.processScan(scan)
                        viewModel.dismissScanner()
                    },
                    onCancel: {
                        viewModel.dismissScanner()
                    }
                )
            }
            .fullScreenCover(isPresented: $viewModel.isShowingARScanner) {
                ARLegalScannerView(onDismiss: viewModel.dismissARScanner)
            }
            .alert(
                "AR unavailable",
                isPresented: Binding(
                    get: { viewModel.arErrorMessage != nil },
                    set: { if !$0 { viewModel.clearARError() } }
                )
            ) {
                Button("OK") { viewModel.clearARError() }
            } message: {
                if let message = viewModel.arErrorMessage {
                    Text(message)
                }
            }
            .alert(
                "Scan unavailable",
                isPresented: Binding(
                    get: { viewModel.errorMessage != nil },
                    set: { if !$0 { viewModel.clearError() } }
                )
            ) {
                Button("OK") { viewModel.clearError() }
            } message: {
                if let message = viewModel.errorMessage {
                    Text(message)
                }
            }
            .sheet(isPresented: $isShowingHazardousOverlay) {
                hazardousOverlaySheet
            }
            .sheet(
                isPresented: $isShowingLocalPhotoPicker,
                onDismiss: {
                    viewModel.dismissPhotoPicker()
                }
            ) {
                PhotoPickerView(
                    onImagePicked: { image in
                        viewModel.processImage(image)
                        isShowingLocalPhotoPicker = false
                    },
                    onCancel: {
                        isShowingLocalPhotoPicker = false
                    }
                )
            }
            .sheet(isPresented: $isShowingFilePicker) {
                DocumentPickerView(
                    onPick: { url in
                        viewModel.importFile(url: url)
                        isShowingFilePicker = false
                    },
                    onCancel: {
                        isShowingFilePicker = false
                    }
                )
            }
            .sheet(isPresented: $isShowingStartOptions) {
                if #available(iOS 16.0, *) {
                    NavigationView {
                        VStack(spacing: 0) {
                            // Header
                            VStack(spacing: 12) {
                                Image(systemName: "doc.text.viewfinder")
                                    .font(.system(size: 48))
                                    .foregroundStyle(Theme.actionButton)
                                    .accessibilityHidden(true)
                                
                                Text("Choose how to check")
                                    .font(.title2.weight(.semibold))
                                    .foregroundStyle(Theme.Text.primary)
                                
                                Text("Select an option to analyze your document for commitment language")
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.Text.secondary)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 24)
                            }
                            .padding(.top, 24)
                            .padding(.bottom, 20)
                            
                            // Options list
                            List {
                                Button {
                                    viewModel.showScanner()
                                    isShowingStartOptions = false
                                } label: {
                                    HStack(spacing: 16) {
                                        Image(systemName: "doc.viewfinder")
                                            .font(.title2.weight(.medium))
                                            .foregroundStyle(Theme.actionButton)
                                            .frame(width: 32, height: 32)
                                        
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("Scan document")
                                                .font(.body.weight(.medium))
                                                .foregroundStyle(Theme.Text.primary)
                                            
                                            Text("Use camera to scan a physical document")
                                                .font(.caption)
                                                .foregroundStyle(Theme.Text.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)
                                }
                                .buttonStyle(.plain)
                                
                                Button {
                                    viewModel.showARScanner()
                                    isShowingStartOptions = false
                                } label: {
                                    HStack(spacing: 16) {
                                        Image(systemName: "arkit")
                                            .font(.title2.weight(.medium))
                                            .foregroundStyle(Theme.warning)
                                            .frame(width: 32, height: 32)
                                        
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("Live AR scan")
                                                .font(.body.weight(.medium))
                                                .foregroundStyle(Theme.Text.primary)
                                            
                                            Text("Point camera at text to see highlights in real-time")
                                                .font(.caption)
                                                .foregroundStyle(Theme.Text.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)
                                }
                                .buttonStyle(.plain)
                                
                                Button {
                                    isShowingLocalPhotoPicker = true
                                    isShowingStartOptions = false
                                } label: {
                                    HStack(spacing: 16) {
                                        Image(systemName: "photo")
                                            .font(.title2.weight(.medium))
                                            .foregroundStyle(Theme.success)
                                            .frame(width: 32, height: 32)
                                        
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("Import from Photos")
                                                .font(.body.weight(.medium))
                                                .foregroundStyle(Theme.Text.primary)
                                            
                                            Text("Choose a photo from your photo library")
                                                .font(.caption)
                                                .foregroundStyle(Theme.Text.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)
                                }
                                .buttonStyle(.plain)
                                
                                Button {
                                    isShowingFilePicker = true
                                    isShowingStartOptions = false
                                } label: {
                                    HStack(spacing: 16) {
                                        Image(systemName: "doc")
                                            .font(.title2.weight(.medium))
                                            .foregroundStyle(Theme.accent)
                                            .frame(width: 32, height: 32)
                                        
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("Add a file")
                                                .font(.body.weight(.medium))
                                                .foregroundStyle(Theme.Text.primary)
                                            
                                            Text("Import a PDF or TXT file")
                                                .font(.caption)
                                                .foregroundStyle(Theme.Text.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)
                                }
                                .buttonStyle(.plain)
                            }
                            .listStyle(.plain)
                            .scrollContentBackground(.hidden)
                        }
                        .navigationTitle("Start")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .navigationBarTrailing) {
                                Button("Cancel") {
                                    isShowingStartOptions = false
                                }
                                .accessibilityLabel("Close options")
                            }
                        }
                        .background(Theme.background)
                    }
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
                } else {
                    // Fallback on earlier versions
                }
            }
            .alert(
                "Welcome to ScribeSense!",
                isPresented: $isShowingWelcomeAlert
            ) {
                Button("Got it!") {
                    isShowingWelcomeAlert = false
                }
            } message: {
                Text("""
                **How to use ScribeSense:**
                
                1. **Tap "Start checking"** to begin
                2. **Choose how to add your document:**
                   • **Scan with camera**
                   • **Live AR scan**
                   • **Import from Photos**
                   • **Add a PDF/TXT file**
                3. **Review analysis** for potential commitments
                4. **Share or save** your results
                
                ScribeSense helps you spot words that could lock you into obligations you didn't intend.
                """)
            }
            .sheet(isPresented: $isShowingShareSheet) {
                ShareSheet(items: [shareText])
            }
        }
    }

    private var shareText: String {
        var parts: [String] = []
        if !viewModel.summary.isEmpty {
            parts.append("Analysis\n\(viewModel.summary)")
        }
        if !viewModel.extractedText.isEmpty {
            parts.append("\nFull text\n\(viewModel.extractedText)")
        }
        return parts.joined(separator: "\n\n")
    }

    private var homeState: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.viewfinder")
                .font(.system(size: 64))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            Text("Check for hidden commitments")
                .font(.title3.weight(.medium))
                .foregroundStyle(Theme.Text.secondary)
            Text(
                "Scan a document, import a photo, or upload a PDF/TXT to spot words that could lock you into an obligation."
            )
            .font(.subheadline)
            .foregroundStyle(.tertiary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)

            Button {
                isShowingStartOptions = true
                print("test")
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "doc.text.viewfinder")
                        .font(.headline)
                    Text("Start checking")
                        .font(.headline.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.actionButton)
            .padding(.top, 6)
            .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var noTextFoundState: some View {
        VStack(spacing: 16) {
            Image(systemName: "text.magnifyingglass")
                .font(.system(size: 56))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            Text("No text found")
                .font(.title3.weight(.medium))
                .foregroundStyle(Theme.Text.secondary)
            Text("Try scanning again with better lighting, higher contrast, and a flatter page.")
                .font(.subheadline)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)

            Button {
                viewModel.showScanner()
            } label: {
                Label("Scan again", systemImage: "arrow.clockwise")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.actionButton)
            .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var analyzingOverlay: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
            VStack(spacing: 12) {
                ProgressView()
                    .progressViewStyle(.circular)
                Text("Analyzing…")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(Theme.Text.primary)
                Text("Looking for language that could create an obligation.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.Text.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            .padding(18)
            .glassmorphism(cornerRadius: 16)
            .padding(.horizontal, 28)
        }
    }

    private var resultSection: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let imageData = viewModel.scannedImageData,
                    let uiImage = UIImage(data: imageData)
                {
                    imageCard(uiImage)
                }
                if !viewModel.summary.isEmpty {
                    summaryCard
                }
                extractedTextCard
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(Theme.background)
    }

    private func imageCard(_ image: UIImage) -> some View {
        let aspect = image.size.width / image.size.height
        return VStack(alignment: .leading, spacing: 10) {
            Label("Scanned page", systemImage: "doc.richtext")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.Text.secondary)
            ZStack(alignment: .topLeading) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(aspect, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .accessibilityLabel("Scanned document page")
                LiveAROverlay(highlightBoxes: viewModel.highlightBoxes)
                    .aspectRatio(aspect, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)  // The visual overlay is redundant if summary is read
            }
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.Surface.card))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Theme.Glass.stroke, lineWidth: 1)
            )
            .glassmorphism()
        }
    }

    private var summaryCard: some View {
        let isWarning =
            viewModel.summary.contains("⚠️") || viewModel.summary.contains("limit your rights")
        let canShowHazardous =
            isWarning && !viewModel.hazardRegions.isEmpty && viewModel.scannedImageData != nil
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(
                    "Analysis",
                    systemImage: isWarning
                        ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isWarning ? Theme.warning : .secondary)
                Spacer()
                if canShowHazardous {
                    Text("Tap to see locations")
                        .font(.caption)
                        .foregroundStyle(Theme.warning)
                }
            }
            Text(viewModel.summary)
                .font(.subheadline)
                .foregroundStyle(Theme.Text.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.Surface.card))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(isWarning ? Theme.warning.opacity(0.4) : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            if canShowHazardous {
                isShowingHazardousOverlay = true
            }
        }
    }

    private var hazardousOverlaySheet: some View {
        NavigationView {
            ZStack(alignment: .topLeading) {
                Color.black
                if let imageData = viewModel.scannedImageData,
                    let uiImage = UIImage(data: imageData)
                {
                    let aspect = uiImage.size.width / uiImage.size.height
                    ZStack(alignment: .topLeading) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .aspectRatio(aspect, contentMode: .fit)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        HazardOverlay(regions: viewModel.hazardRegions)
                            .aspectRatio(aspect, contentMode: .fit)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black)
            .navigationTitle("Hazardous areas")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        isShowingHazardousOverlay = false
                    }
                }
            }
        }
    }

    private var extractedTextCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            DisclosureGroup(isExpanded: $isShowingFullText) {
                Text(viewModel.extractedText)
                    .font(.body)
                    .lineSpacing(6)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
            } label: {
                Label("Full text", systemImage: "text.alignleft")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.Text.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.Surface.card))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Theme.Glass.stroke, lineWidth: 1)
        )
    }

}

#Preview {
    ContentView()
}

