#if DEBUG
import SwiftUI
import UIKit
import MWDATMockDevice
import MWDATInputs

/// Simulated Meta Ray-Ban Display from the SDK's MockDeviceKit (debug builds only).
/// Shows what the app sends to the display and fakes Neural Band gestures, so the glasses UI can be
/// tried without hardware. The app's normal Ray-Ban flow connects to the simulated glasses.
@MainActor
final class GlassesSimulator: ObservableObject {
    static let shared = GlassesSimulator()

    @Published private(set) var isOn = false
    @Published private(set) var error: String?
    private var glasses: (any MockGlasses)?

    func start() {
        guard !isOn else { return }
        let kit = MockDeviceKit.shared
        kit.enable(config: MockDeviceKitConfig(initiallyRegistered: true, initialPermissionsGranted: true))
        do {
            let glasses = try kit.pairGlasses(model: .metaRayBanDisplay)
            glasses.powerOn()
            glasses.unfold()
            glasses.don()
            // A short clip of a menu as the glasses camera, so questions have a picture
            if let feed = Bundle.main.url(forResource: "glasses-sim-feed", withExtension: "mp4") {
                glasses.services.camera.setCameraFeed(fileURL: feed)
            }
            self.glasses = glasses
            isOn = true
            error = nil
        } catch {
            self.error = "\(error)"
        }
    }

    func stop() {
        if let glasses { MockDeviceKit.shared.unpairDevice(glasses) }
        MockDeviceKit.shared.disable()
        glasses = nil
        isOn = false
    }

    func makePreview() -> UIView? { glasses?.services.display.createPreviewView() }

    func send(_ gesture: Gesture) {
        guard let services = glasses?.services else { return }
        switch gesture {
        case .up: services.input.navUp(source: .neuralBand)
        case .down: services.input.navDown(source: .neuralBand)
        case .left: services.input.navLeft(source: .neuralBand)
        case .right: services.input.navRight(source: .neuralBand)
        case .pinch: services.input.select(source: .neuralBand)
        case .back: services.input.back(source: .neuralBand)
        case .tap: services.captouch.tap()
        }
    }

    enum Gesture { case up, down, left, right, pinch, back, tap }
}

private struct DisplayPreview: UIViewRepresentable {
    let simulator: GlassesSimulator
    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .black
        if let preview = simulator.makePreview() {
            preview.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(preview)
            NSLayoutConstraint.activate([
                preview.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                preview.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                preview.topAnchor.constraint(equalTo: container.topAnchor),
                preview.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            ])
        }
        return container
    }
    func updateUIView(_ uiView: UIView, context: Context) {}
}

/// Compact preview over the main screen, shown while the simulator is on (debug builds only).
/// Start the app with `--glasses-simulator` to turn it on at launch.
struct GlassesSimulatorOverlay: View {
    @ObservedObject var simulator = GlassesSimulator.shared
    let connect: () -> Void
    let demoReply: () -> Void

    var body: some View {
        if simulator.isOn {
            VStack(spacing: 6) {
                DisplayPreview(simulator: simulator)
                    .frame(width: 220, height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                HStack(spacing: 4) {
                    pad("chevron.left", .left)
                    pad("chevron.up", .up)
                    pad("hand.pinch.fill", .pinch)
                    pad("chevron.down", .down)
                    pad("chevron.right", .right)
                    pad("arrow.uturn.backward", .back)
                    pad("hand.tap.fill", .tap)
                    Button { demoReply() } label: {
                        Image(systemName: "text.bubble.fill").font(.footnote).frame(width: 26, height: 26)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
            .padding(8)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
            .task { connect() }
        }
    }

    private func pad(_ icon: String, _ gesture: GlassesSimulator.Gesture) -> some View {
        Button { simulator.send(gesture) } label: {
            Image(systemName: icon).font(.footnote).frame(width: 26, height: 26)
        }
        .buttonStyle(.bordered)
        .controlSize(.mini)
    }
}

struct GlassesSimulatorView: View {
    @ObservedObject var simulator = GlassesSimulator.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if simulator.isOn {
                    DisplayPreview(simulator: simulator)
                        .aspectRatio(1, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .frame(maxWidth: 320)

                    VStack(spacing: 8) {
                        gestureButton("chevron.up", .up)
                        HStack(spacing: 8) {
                            gestureButton("chevron.left", .left)
                            gestureButton("hand.pinch.fill", .pinch)
                            gestureButton("chevron.right", .right)
                        }
                        gestureButton("chevron.down", .down)
                        HStack(spacing: 8) {
                            Button { simulator.send(.back) } label: { Label("Back", systemImage: "arrow.uturn.backward") }
                            Button { simulator.send(.tap) } label: { Label("Touchpad", systemImage: "hand.tap.fill") }
                        }
                        .buttonStyle(.bordered)
                    }

                    Text("Switch the camera source to Meta Ray-Ban to connect the app to the simulated glasses.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    Button("Turn off simulator", role: .destructive) { simulator.stop() }
                } else {
                    Text("Simulates a Meta Ray-Ban Display with the Meta Wearables SDK mock device: what the app shows on the display, and Neural Band gestures.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                    Button("Turn on simulator") { simulator.start() }
                        .buttonStyle(.borderedProminent)
                    if let error = simulator.error {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }
                }
                Spacer()
            }
            .padding()
            .navigationTitle("Glasses Simulator")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } }
            }
        }
    }

    private func gestureButton(_ icon: String, _ gesture: GlassesSimulator.Gesture) -> some View {
        Button { simulator.send(gesture) } label: {
            Image(systemName: icon).font(.title2).frame(width: 56, height: 44)
        }
        .buttonStyle(.bordered)
    }
}
#endif
