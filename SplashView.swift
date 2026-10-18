import SwiftUI

struct SplashView: View {

    var body: some View {
        ZStack {
            Theme.primaryGradient
            .ignoresSafeArea()

            VStack(spacing: 14) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.system(size: 54, weight: .semibold))
                    .foregroundStyle(.white)

                Text("ScribeSense")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)

                Text("Spot hidden commitments before you agree.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
            }
        }
    }
}
