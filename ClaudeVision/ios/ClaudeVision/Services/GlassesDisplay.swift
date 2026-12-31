import Foundation
import MWDATDisplay

/// What the Meta Ray-Ban Display shows. Built from the session state by SessionViewModel.
enum GlassesScreen: Equatable {
    case home(mode: String, quickActions: [String])
    case listening(transcript: String)
    case thinking(question: String)
    case answer(pages: [String], index: Int)
    case error(String)
}

/// What a button on the display does.
enum GlassesAction: Equatable {
    case ask(String)
    case nextPage
    case askAgain
    case dismiss
}

struct GlassesButton: Equatable {
    let label: String
    let icon: IconName?
    let action: GlassesAction
}

enum GlassesDisplay {
    /// Splits a reply into pages that fit the small display, at sentence or word boundaries.
    /// Same idea as OpenGlassUI's splitWearableText: never cut a word in half.
    static func pages(for text: String, limit: Int = 220) -> [String] {
        var rest = text.trimmingCharacters(in: .whitespacesAndNewlines)
        var pages: [String] = []
        while rest.count > limit {
            let window = String(rest.prefix(limit))
            let sentenceEnd = window.lastIndex(where: { ".!?".contains($0) })
            let space = window.lastIndex(of: " ")
            let minCut = window.index(window.startIndex, offsetBy: limit / 3)
            let cut: String.Index
            if let end = sentenceEnd, end >= minCut {
                cut = window.index(after: end)
            } else if let space, space >= minCut {
                cut = space
            } else {
                cut = window.endIndex
            }
            pages.append(String(window[..<cut]).trimmingCharacters(in: .whitespaces))
            rest = String(rest[cut...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if !rest.isEmpty { pages.append(rest) }
        return pages.isEmpty ? [""] : pages
    }

    /// The buttons of a screen, top to bottom. Swiping up/down moves the focus, a pinch runs it.
    static func buttons(for screen: GlassesScreen) -> [GlassesButton] {
        switch screen {
        case let .home(_, quickActions):
            return quickActions.prefix(3).map { GlassesButton(label: $0, icon: nil, action: .ask($0)) }
        case .listening, .thinking:
            return []
        case let .answer(pages, index):
            if index + 1 < pages.count {
                return [GlassesButton(label: String(localized: "Next"), icon: .caretRight, action: .nextPage),
                        GlassesButton(label: String(localized: "Done"), icon: nil, action: .dismiss)]
            }
            return [GlassesButton(label: String(localized: "Ask again"), icon: .speechBubble, action: .askAgain),
                    GlassesButton(label: String(localized: "Done"), icon: nil, action: .dismiss)]
        case .error:
            return [GlassesButton(label: "OK", icon: nil, action: .dismiss)]
        }
    }

    static func view(for screen: GlassesScreen, focus: Int,
                     perform: @escaping @MainActor (GlassesAction) -> Void) -> FlexBox {
        let buttons = Self.buttons(for: screen).enumerated().map { index, item in
            let button = Button(label: item.label, style: index == focus ? .primary : .secondary,
                                iconName: item.icon,
                                onClick: { Task { @MainActor in perform(item.action) } })
            return index == focus ? button.actionRole(.primary) : button
        }

        switch screen {
        case let .home(mode, _):
            return FlexBox(direction: .column, spacing: 10, padding: EdgeInsets(all: 16)) {
                FlexBox(direction: .row, spacing: 8, crossAlignment: .center) {
                    Icon(name: .eye)
                    Text("VisionClaude", style: .heading)
                }
                Text(mode, style: .meta, color: .secondary)
                for button in buttons { button }
                Text(String(localized: "Pinch to ask · swipe sideways to change mode"), style: .meta, color: .secondary)
            }

        case let .listening(transcript):
            return FlexBox(direction: .column, spacing: 10, padding: EdgeInsets(all: 16)) {
                FlexBox(direction: .row, spacing: 8, crossAlignment: .center) {
                    Icon(name: .speakerWithThreeArcs)
                    Text(String(localized: "Listening…"), style: .heading)
                }
                Text(transcript.isEmpty ? String(localized: "Ask about what you see.") : String(transcript.suffix(160)),
                     color: transcript.isEmpty ? .secondary : .primary)
            }

        case let .thinking(question):
            return FlexBox(direction: .column, spacing: 10, padding: EdgeInsets(all: 16)) {
                FlexBox(direction: .row, spacing: 8, crossAlignment: .center) {
                    Icon(name: .starCircleTriangleAi)
                    Text(String(localized: "Claude is thinking…"), style: .heading)
                }
                Text(String(question.prefix(140)), style: .meta, color: .secondary)
            }

        case let .answer(pages, index):
            let page = pages.indices.contains(index) ? pages[index] : ""
            return FlexBox(direction: .column, spacing: 10, padding: EdgeInsets(all: 16)) {
                Text(pages.count > 1 ? "Claude · \(index + 1)/\(pages.count)" : "Claude", style: .meta, color: .secondary)
                FlexBox(direction: .column, padding: EdgeInsets(all: 12)) {
                    Text(page)
                }
                .background(.card)
                for button in buttons { button }
            }

        case let .error(message):
            return FlexBox(direction: .column, spacing: 10, padding: EdgeInsets(all: 16)) {
                FlexBox(direction: .row, spacing: 8, crossAlignment: .center) {
                    Icon(name: .exclamationTriangle)
                    Text(String(localized: "Something went wrong"), style: .heading)
                }
                Text(String(message.prefix(160)), color: .secondary)
                for button in buttons { button }
            }
        }
    }
}
