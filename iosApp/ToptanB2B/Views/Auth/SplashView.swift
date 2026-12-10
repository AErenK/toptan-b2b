import SwiftUI

struct SplashView: View {
    @EnvironmentObject var appState: AppState
    @State private var animate = false

    var body: some View {
        ZStack {
            RadialGradient(
                colors: [ToptanTheme.slateCard, Color(hex: 0x020617)],
                center: .center,
                startRadius: 20,
                endRadius: 420
            )
            .ignoresSafeArea()

            VStack(spacing: 28) {
                ZStack {
                    Circle()
                        .fill(ToptanTheme.primaryBlue.opacity(animate ? 0.0 : 0.4))
                        .frame(width: 140, height: 140)
                        .scaleEffect(animate ? 1.18 : 1.0)
                        .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: animate)

                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [ToptanTheme.primaryBlue, ToptanTheme.primaryBlueDark],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 100, height: 100)
                        .scaleEffect(animate ? 1.0 : 0.4)
                        .animation(.spring(response: 0.9, dampingFraction: 0.7), value: animate)

                    Image(systemName: "storefront.fill")
                        .font(.system(size: 44))
                        .foregroundColor(.white)
                }

                VStack(spacing: 8) {
                    Text("TOPTAN B2B")
                        .font(.system(size: 32, weight: .heavy))
                        .tracking(4)
                        .foregroundColor(.white)

                    Text("PREMIUM TİCARET PLATFORMU")
                        .font(.system(size: 12, weight: .semibold))
                        .tracking(2)
                        .foregroundColor(ToptanTheme.silver)
                }
                .opacity(animate ? 1 : 0)
                .offset(y: animate ? 0 : 30)
                .animation(.easeOut(duration: 0.8).delay(0.25), value: animate)
            }
        }
        .task {
            animate = true
            await appState.checkSessionOnLaunch()
        }
    }
}
