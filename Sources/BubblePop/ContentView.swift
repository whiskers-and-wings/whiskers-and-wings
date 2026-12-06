import SwiftUI
#if canImport(BubbleCore)
import BubbleCore
#endif

public struct ContentView: View {
    public init() {}

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: "bubbles.and.sparkles.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)

                Text("Bubble Pop")
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)

                Text("Classic Bubble Shooter")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Text("Environment ready")
                    .font(.footnote)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.quaternary, in: Capsule())
            }
            .frame(maxWidth: .infinity)
            .padding(32)
        }
        .frame(minWidth: 320, minHeight: 480)
        .background(Self.canvasBackground.ignoresSafeArea())
    }

    private static var canvasBackground: Color {
        #if os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color(uiColor: .systemBackground)
        #endif
    }
}
