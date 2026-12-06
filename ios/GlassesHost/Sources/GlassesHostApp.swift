import GlassesDAT
import SwiftUI

/// A bare host app. It exists so Meta's toolkit finds its settings (the MWDAT entries in Info.plist) and so the Mock Device Kit tests
/// have a host to run in. The real app is the MuslimSalat iPhone app, which includes GlassesDAT in its Beta build.
@main
struct GlassesHostApp: App {
    init() {
        do { try GlassesDAT.configure() } catch { NSLog("[GlassesHost] Wearables.configure failed: \(error)") }
    }

    var body: some Scene {
        WindowGroup {
            VStack(spacing: 8) {
                Text("MuslimSalat glasses test host").font(.headline)
                Text("Run the GlassesHostTests scheme to exercise the Meta Mock Device Kit.").font(.footnote).foregroundStyle(.secondary)
            }
            .padding()
        }
    }
}
