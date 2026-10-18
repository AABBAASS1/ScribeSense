import SwiftUI

/// Draws hazardous regions over an image, with red intensity proportional to confidence.
struct HazardOverlay: View {

    var regions: [HazardRegion]

    var body: some View {
        Canvas { context, size in
            for region in regions {
                let rect = region.rect
                let scaled = CGRect(
                    x: rect.origin.x * size.width,
                    y: rect.origin.y * size.height,
                    width: rect.width * size.width,
                    height: rect.height * size.height
                )

                // Map confidence in [0.7, 1.0] -> normalized [0, 1]
                let c = max(0, min(1, region.confidence))
                let normalized = max(0, min(1, (c - 0.7) / 0.3))
                let fillAlpha = 0.01 + normalized * 0.7
                let strokeAlpha = 0.3 + normalized * 0.7

                let path = Path(roundedRect: scaled, cornerRadius: 4)
                context.fill(path, with: .color(Theme.error.opacity(fillAlpha)))
                context.stroke(path, with: .color(Theme.error.opacity(strokeAlpha)), lineWidth: 2 + normalized * 2)
            }
        }
        .allowsHitTesting(false)
    }
}

