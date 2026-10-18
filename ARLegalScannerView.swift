import SwiftUI

/// SwiftUI wrapper for real-time AR legal document scanner with Vision OCR and RealityKit predatory-clause highlights.
struct ARLegalScannerView: View {

    var onDismiss: () -> Void
    @State private var isDismissed = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            SwiftUIARView(isDismissed: $isDismissed)
            Button("Done") { 
                onDismiss()
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.actionButton)
            .padding()
        }
        .ignoresSafeArea()
        .onChange(of: isDismissed) { dismissed in
            if dismissed {
                onDismiss()
            }
        }
    }
}
