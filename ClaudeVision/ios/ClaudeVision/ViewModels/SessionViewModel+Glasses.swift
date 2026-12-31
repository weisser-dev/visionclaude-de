import Foundation
import Combine
import MWDATDisplay
import MWDATInputs

/// State of the glasses display that is not part of the session itself.
@MainActor
final class GlassesUIState {
    var pages: [String] = []
    var index = 0
    var showingAnswer = false
    var lastAnswer = ""
    var focus = 0
    var lastScreen: GlassesScreen?
    var lastFocus = -1
    var lastAction = Date.distantPast
}

// MARK: - Meta Ray-Ban Display and gestures
//
// Gestures (Neural Band, touchpad, action button) arrive from MWDATInputs:
//   swipe up / down     → move the focus between the buttons on the display
//   pinch (select)      → run the focused button; without a display: ask about what you see
//   swipe left / right  → previous / next mode on the home card, previous / next page on an answer
//   back                → interrupt Claude, close the answer, or stop listening
//   touchpad tap        → interrupt or start/stop listening (same as the media tap)
// The app keeps the focus itself, so the same gestures work whether or not the glasses move focus natively.
// Interaction ideas follow OpenGlassUI: decisions first, short pages, nothing sent without a gesture.

extension SessionViewModel {

    func setupGlassesUI() {
        rayBanManager.onInput = { [weak self] event in
            self?.handleGlassesInput(event)
        }

        Publishers.CombineLatest4($state, $currentTranscription, $transcript, $errorMessage)
            .debounce(for: .milliseconds(150), scheduler: RunLoop.main)
            .sink { [weak self] _, _, _, _ in self?.refreshGlasses() }
            .store(in: &cancellables)

        modeManager.$activeMode
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async { self?.refreshGlasses() }
            }
            .store(in: &cancellables)

        rayBanManager.$displayReady
            .removeDuplicates()
            .filter { $0 }
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.glassesUI.lastScreen = nil
                self?.refreshGlasses()
            }
            .store(in: &cancellables)
    }

    /// Switches to the glasses as camera source and starts the session (used by the debug simulator).
    func useGlassesNow() {
        if activeFrameSource != .rayBan {
            activeFrameSource = .rayBan
        } else if !rayBanManager.isRunning {
            try? rayBanManager.start()
        }
    }

    #if DEBUG
    /// Shows a made-up answer, so the answer card can be tried without a server (glasses simulator).
    func simulateGlassesReply() {
        speechManager.stopListening()
        errorMessage = nil
        transcript.append(TranscriptMessage(role: .user, text: String(localized: "What do you see?")))
        transcript.append(TranscriptMessage(role: .assistant, text: String(localized: "This is a German menu. The classic choice is the Wiener Schnitzel for 16.50 euros. If you want something vegetarian, take the Käsespätzle for 12.90 euros: egg noodles with melted cheese and fried onions. For dessert there is Apfelstrudel for 6.80 euros or Kaiserschmarrn for 8.40 euros, a torn, caramelised pancake with powdered sugar. Prices include VAT; tipping about ten percent is common.")))
        state = .idle
    }
    #endif

    /// The screen that matches the current session state.
    var currentGlassesScreen: GlassesScreen {
        let ui = glassesUI
        if let answer = transcript.last(where: { $0.role == .assistant })?.text, answer != ui.lastAnswer {
            ui.lastAnswer = answer
            ui.pages = GlassesDisplay.pages(for: answer)
            ui.index = 0
            ui.showingAnswer = true
        }
        switch state {
        case .listening:
            ui.showingAnswer = false
            return .listening(transcript: currentTranscription)
        case .thinking:
            ui.showingAnswer = false
            return .thinking(question: transcript.last(where: { $0.role == .user })?.text ?? "")
        default:
            if ui.showingAnswer, !ui.pages.isEmpty {
                return .answer(pages: ui.pages, index: ui.index)
            }
            if let errorMessage, state != .speaking {
                return .error(errorMessage)
            }
            return .home(mode: modeManager.activeMode.name, quickActions: modeManager.activeMode.quickActions)
        }
    }

    func refreshGlasses() {
        guard rayBanManager.displayReady else { return }
        let ui = glassesUI
        let screen = currentGlassesScreen
        if !sameKind(screen, ui.lastScreen) { ui.focus = 0 }
        ui.focus = min(ui.focus, max(GlassesDisplay.buttons(for: screen).count - 1, 0))
        guard screen != ui.lastScreen || ui.focus != ui.lastFocus else { return }
        ui.lastScreen = screen
        ui.lastFocus = ui.focus
        rayBanManager.show(GlassesDisplay.view(for: screen, focus: ui.focus) { [weak self] action in
            self?.perform(action)
        })
    }

    private func sameKind(_ a: GlassesScreen, _ b: GlassesScreen?) -> Bool {
        switch (a, b) {
        case let (.home(modeA, _), .home(modeB, _)?): return modeA == modeB
        case (.listening, .listening?), (.thinking, .thinking?), (.error, .error?): return true
        case let (.answer(pagesA, indexA), .answer(pagesB, indexB)?): return pagesA == pagesB && indexA == indexB
        default: return false
        }
    }

    // MARK: Actions

    /// Runs a display button. A pinch can reach us twice (as an input event and as the button's own click),
    /// so a second action right after the first is ignored.
    func perform(_ action: GlassesAction) {
        let now = Date()
        guard now.timeIntervalSince(glassesUI.lastAction) > 0.4 else { return }
        glassesUI.lastAction = now
        switch action {
        case let .ask(question): askFromGlasses(question)
        case .nextPage: turnPage(by: 1)
        case .askAgain:
            glassesUI.showingAnswer = false
            startListening()
        case .dismiss: dismissGlassesCard()
        }
    }

    func askFromGlasses(_ question: String) {
        glassesUI.showingAnswer = false
        if speechManager.isSpeaking { speechManager.stopSpeaking() }
        if speechManager.isListening { speechManager.stopListening() }
        Task { await sendText(question) }
    }

    private func turnPage(by delta: Int) {
        let ui = glassesUI
        guard ui.showingAnswer, !ui.pages.isEmpty else { return }
        ui.index = min(max(ui.index + delta, 0), ui.pages.count - 1)
        refreshGlasses()
    }

    private func moveFocus(by delta: Int) {
        let count = GlassesDisplay.buttons(for: currentGlassesScreen).count
        guard count > 1 else { return }
        glassesUI.focus = min(max(glassesUI.focus + delta, 0), count - 1)
        refreshGlasses()
    }

    func dismissGlassesCard() {
        glassesUI.showingAnswer = false
        errorMessage = nil
        refreshGlasses()
    }

    private func switchMode(by delta: Int) {
        let modes = modeManager.visibleModes
        guard !modes.isEmpty else { return }
        let current = modes.firstIndex(where: { $0.id == modeManager.activeMode.id }) ?? 0
        modeManager.setActiveMode(modes[(current + delta + modes.count) % modes.count])
    }

    // MARK: Gestures

    func handleGlassesInput(_ event: InputEvent) {
        switch event {
        case let .select(source, _):
            if source == .captouch {
                handleTap()
                return
            }
            let buttons = GlassesDisplay.buttons(for: currentGlassesScreen)
            if rayBanManager.displayReady, buttons.indices.contains(glassesUI.focus) {
                perform(buttons[glassesUI.focus].action)
            } else if !rayBanManager.displayReady {
                // No display: a pinch asks about what you see.
                perform(.ask(modeManager.activeMode.quickActions.first ?? String(localized: "What do you see?")))
            }

        case .back:
            if speechManager.isSpeaking {
                interruptSpeaking()
            } else if glassesUI.showingAnswer || errorMessage != nil {
                dismissGlassesCard()
            } else if speechManager.isListening {
                toggleListening()
            }

        case let .nav(direction, _, _):
            switch direction {
            case .up: moveFocus(by: -1)
            case .down: moveFocus(by: 1)
            case .left, .right:
                let delta = direction == .right ? 1 : -1
                if glassesUI.showingAnswer {
                    turnPage(by: delta)
                } else if state == .idle || state == .disconnected {
                    switchMode(by: delta)
                }
            @unknown default:
                break
            }

        case .button:
            handleTap()

        case .capture, .drag:
            break
        }
    }
}
