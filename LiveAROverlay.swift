import SwiftUI

/// A SwiftUI view that draws highlight boxes over recognized text areas using Canvas.
/// Bounding boxes are in normalized (0–1) coordinates relative to image size.
struct LiveAROverlay: View {

    /// Normalized rects: (x, y, width, height) in 0–1 range, origin top-left.
    var highlightBoxes: [CGRect]
    var boxColor: Color = Theme.arHighlight
    var borderColor: Color = Theme.arHighlightBorder
    var lineWidth: CGFloat = 2

    var body: some View {
        Canvas { context, size in
            for rect in highlightBoxes {
                let scaled = CGRect(
                    x: rect.origin.x * size.width,
                    y: rect.origin.y * size.height,
                    width: rect.width * size.width,
                    height: rect.height * size.height
                )
                let path = Path(roundedRect: scaled, cornerRadius: 4)
                context.fill(path, with: .color(boxColor))
                context.stroke(path, with: .color(borderColor), lineWidth: lineWidth)
            }
        }
        .allowsHitTesting(false)
    }
}
