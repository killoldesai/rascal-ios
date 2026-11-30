import SwiftUI

/// Screen 01 from the design canvas: the first thing a new user sees.
/// Phase 0 uses the still cut-out; the waving HEVC-alpha clip replaces it later.
struct WelcomeView: View {
    var onGo: () -> Void = {}
    @State private var tappedGo = 0

    var body: some View {
        VStack(spacing: 0) {
            Text("Rascal")
                .font(.rascal(24))
                .padding(.top, 8)

            Spacer(minLength: 12)

            Image("RascalMaster")
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 380)
                .accessibilityLabel("Rascal the raccoon")

            Text("Hey. I'm Rascal.")
                .font(.rascal(36))
                .padding(.top, 16)
                .accessibilityIdentifier("welcome.title")

            Text("I plan cheap dinners that don't taste cheap. Let's pull off a heist.")
                .font(.rascal(18, .semibold))
                .multilineTextAlignment(.center)
                .padding(.top, 10)
                .padding(.horizontal, 8)

            Spacer(minLength: 24)

            Button("Let's go") { tappedGo += 1; onGo() }
                .buttonStyle(ChunkyButtonStyle(shade: Theme.tealShade))
                .sensoryFeedback(.impact(weight: .medium), trigger: tappedGo)
                .accessibilityIdentifier("welcome.go")

            Text("Takes under a minute. No account needed.")
                .font(.rascal(15, .semibold))
                .padding(.top, 16)
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Decor lives in the background so its size never widens the layout.
        .background {
            ZStack {
                Theme.teal
                Circle()
                    .fill(.white.opacity(0.14))
                    .frame(width: 520, height: 520)
                    .offset(y: -90)
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }
    }
}

#Preview {
    WelcomeView()
}
