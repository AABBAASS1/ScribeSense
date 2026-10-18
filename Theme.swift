import SwiftUI

// MARK: - Color Extension
extension Color {
    // Primary (Advocate Teal): Hex #005F73
    static let advocateTeal = Color(hex: "#005F73")
    
    // Background (Parchment Mint): Hex #E9F5F2
    static let parchmentMint = Color(hex: "#E9F5F2")
    
    // Accent (Alert Amber): Hex #E9C46A
    static let alertAmber = Color(hex: "#E9C46A")
    
    // Secondary (Steel Mist): Hex #94A3B8
    static let steelMint = Color(hex: "#94A3B8")
    
    // Initialize Color from hex string
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - Theme Colors
struct Theme {
    // MARK: - Core Colors
    static let background = Color.parchmentMint
    static let primary = Color.advocateTeal
    static let accent = Color.alertAmber
    static let secondary = Color.steelMint
    
    // MARK: - Functional Colors
    static let actionButton = Color.advocateTeal
    static let scanReticle = Color.advocateTeal
    static let titleText = Color.advocateTeal
    static let subtitleText = Color.steelMint
    static let bodyText = Color.primary
    static let cardBackground = Color.white
    static let overlayBackground = Color.black.opacity(0.35)
    
    // MARK: - Status Colors
    static let success = Color.green
    static let warning = Color.alertAmber
    static let error = Color.red
    static let highlight = Color.yellow.opacity(0.4)
    static let highlightBorder = Color.orange
    
    // MARK: - Glassmorphism
    static let glassmorphismBackground = Color.white.opacity(0.8)
    static let glassmorphismBorder = Color.advocateTeal.opacity(0.3)
    
    // MARK: - AR and Scan Colors
    static let arHighlight = Color.alertAmber.opacity(0.4)
    static let arHighlightBorder = Color.advocateTeal
    
    // MARK: - Gradients
    static let primaryGradient = LinearGradient(
        colors: [Color.advocateTeal.opacity(0.9), Color.advocateTeal.opacity(0.55)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    
    // MARK: - System Replacements
    static let systemGroupedBackground = Color.parchmentMint
    static let secondarySystemBackground = Color.white
    static let separator = Color.steelMint.opacity(0.3)
    
    // MARK: - Legacy Support (for backward compatibility)
    static let subtext = Theme.secondary
    static let inactiveIcon = Theme.secondary
    
    // MARK: - Glassmorphism Modifier
    struct Glass {
        static let background = Color.white.opacity(0.1)
        static let stroke = Theme.primary.opacity(0.3)
        static let blur: CGFloat = 20
    }
    
    // MARK: - Text Colors
    struct Text {
        static let primary = Theme.primary
        static let secondary = Theme.secondary
        static let onBackground = Theme.primary
        static let onGlass = Theme.primary
        static let warning = Theme.accent
    }
    
    // MARK: - Surface Colors
    struct Surface {
        static let card = Color.white
        static let modal = Color.white
        static let overlay = Theme.Glass.background
    }
}

// MARK: - Glassmorphism Modifier
extension View {
    func glassmorphism(cornerRadius: CGFloat = 16) -> some View {
        self
            .background(Theme.Glass.background, in: RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(Theme.Glass.stroke, lineWidth: 1)
            )
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
    }
}
