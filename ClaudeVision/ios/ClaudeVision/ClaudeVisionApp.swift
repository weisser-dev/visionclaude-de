import SwiftUI
import MWDATCore

/// Whether the Meta Wearables SDK could be configured. Accessing `Wearables.shared` without it is a fatal
/// error in the SDK, so glasses features stay off when configuration fails (idea from cesarmanza/visionclaude).
enum WearablesSupport {
    nonisolated(unsafe) static var isConfigured = false
}

@main
struct ClaudeVisionApp: App {
    init() {
        do {
            try Wearables.configure()
            WearablesSupport.isConfigured = true
            print("[App] DAT SDK configured")
            #if DEBUG
            if CommandLine.arguments.contains("--glasses-simulator") { GlassesSimulator.shared.start() }
            #endif
        } catch {
            print("[App] DAT SDK configuration failed: \(error) — glasses features disabled")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    // Handle Meta AI callback after registration/permission
                    guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
                          components.queryItems?.contains(where: { $0.name == "metaWearablesAction" }) == true
                    else {
                        return // Not a DAT SDK callback
                    }

                    guard WearablesSupport.isConfigured else { return }
                    print("[App] Received DAT SDK callback: \(url)")
                    Task {
                        do {
                            _ = try await Wearables.shared.handleUrl(url)
                            print("[App] DAT SDK URL handled successfully")
                        } catch {
                            print("[App] DAT SDK URL error: \(error)")
                        }
                    }
                }
        }
    }
}
