//
//  TomLensMode.swift
//  leanring-buddy
//
//  Basic, Note, and Tutor change what Control+Option+Z does. They do not
//  add a hotkey, a capture path, or a second relay. Tutor is the default
//  so a 0.1.8 install keeps push-to-talk until Raza picks something else.
//

import Foundation

nonisolated enum TomLensMode: String, CaseIterable, Equatable {
    case basic
    case note
    case tutor

    static let storageKey = "TomLensMode"
    static let defaultMode = TomLensMode.tutor

    var title: String {
        switch self {
        case .basic: return "Basic"
        case .note: return "Note"
        case .tutor: return "Tutor"
        }
    }

    /// Shown on the hotkey row when the Carbon hotkey registered.
    /// Tutor keeps the 0.1.8 wording.
    var hotkeyInstruction: String {
        switch self {
        case .basic:
            return "Press Control+Option+Z to send the window to Tom."
        case .note:
            return "Hold Control+Option+Z to record a note for Tom."
        case .tutor:
            return "Hold Control+Option+Z"
        }
    }

    var summary: String {
        switch self {
        case .basic:
            return "The hotkey sends the picked window to Tom. It does not start a live ChatGPT turn."
        case .note:
            return "Hold the hotkey for a voice note, or type one. Tom gets the note and the picked window."
        case .tutor:
            return "The hotkey talks to ChatGPT. Ask Tom and session-end reviews stay as they are."
        }
    }

    static func stored(_ rawValue: String?) -> TomLensMode {
        guard let rawValue, let mode = TomLensMode(rawValue: rawValue) else { return defaultMode }
        return mode
    }
}

/// What a hotkey press should start. Release handling stays with the caller.
nonisolated enum TomLensHotkeyPress: Equatable {
    case sendWindowToTom
    case recordNote
    case talkToChatGPT
}

nonisolated enum TomLensModePolicy {
    /// Basic has no spoken question. The ask still needs text so the cap check can run.
    static let basicWindowQuestion = "Review this window."

    static func pressAction(mode: TomLensMode, isSwitchedOn: Bool) -> TomLensHotkeyPress? {
        guard isSwitchedOn else { return nil }
        switch mode {
        case .basic: return .sendWindowToTom
        case .note: return .recordNote
        case .tutor: return .talkToChatGPT
        }
    }
}

nonisolated enum TomLensModePresentation {
    static let noteButtonTitle = "Send note"
    static let noteFieldPrompt = "Type a note to send with the window"
    static let askFieldPrompt = "Ask Tom about the plan, a rule, or this session"
    static let emptyNoteMessage = "No note to send. Hold Control+Option+Z and speak, or type a note."
    static let pickWindowBeforeSendingMessage = "Pick a window before sending it to Tom."
    static let sendingWindowMessage = "Sending the window to Tom…"
    static let couldNotCaptureWindowMessage = "Couldn't capture the picked window."
    static let drawOnDetail = "Draw is on. The pen stays on the picked window and does not pass through."
    static let drawOffDetail = "Draw is off. Marks stay visible and clicks pass through to the window."

    static func fieldPrompt(mode: TomLensMode) -> String {
        mode == .note ? noteFieldPrompt : askFieldPrompt
    }

    static func sendButtonTitle(mode: TomLensMode) -> String {
        mode == .note ? noteButtonTitle : TomRelayStatusPresentation.askButtonTitle
    }

    static func sendButtonHelp(mode: TomLensMode) -> String {
        switch mode {
        case .note:
            return "Sends this note and the picked window to Tom. At most 6 asks a session, 3 minutes apart."
        case .basic:
            return "Basic sends the window with Control+Option+Z. This box still asks Tom. At most 6 asks a session, 3 minutes apart."
        case .tutor:
            return "At most 6 asks a session, 3 minutes apart. ChatGPT keeps answering on the hotkey."
        }
    }

    static func advisoryNote(mode: TomLensMode) -> String {
        switch mode {
        case .tutor:
            return TomRelayStatusPresentation.advisoryNote
        case .basic, .note:
            return "Tom is advisory and has no in-trade role. Replies are labeled Tom (review)."
        }
    }

    static func drawDetail(isDrawEnabled: Bool) -> String {
        isDrawEnabled ? drawOnDetail : drawOffDetail
    }
}
