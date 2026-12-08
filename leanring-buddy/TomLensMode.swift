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
    static let emptyNoteAcknowledgement = "An empty note is acknowledged and does not spend an ask."
    static let pickWindowBeforeSendingMessage = "Pick a window before sending it to Tom."
    static let sendingWindowMessage = "Sending the window to Tom…"
    static let couldNotCaptureWindowMessage = "Couldn't capture the picked window."
    static let drawOnDetail = "Draw is on. The pen stays on the picked window and does not pass through. Control+Option+Escape turns Draw off."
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

    static func destinationLine(mode: TomLensMode) -> String {
        switch mode {
        case .tutor:
            return "Sends to ChatGPT"
        case .basic, .note:
            return "Sends to Tom"
        }
    }

    /// Basic has no spoken question. The line quotes the fixed ask.
    static var basicReviewLine: String {
        "Tom is asked to “\(TomLensModePolicy.basicWindowQuestion)”"
    }

    static func drawDetail(isDrawEnabled: Bool) -> String {
        isDrawEnabled ? drawOnDetail : drawOffDetail
    }

    /// A missing Tom hookup, including the saved-payload wording.
    static func isTomHookupFailure(_ message: String) -> Bool {
        let trimmedMessage = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedMessage.isEmpty else { return false }
        return trimmedMessage == TomRelayStatusPresentation.askBlockedMessage(.missingWebhookURL)
            || trimmedMessage == TomRelayStatusPresentation.askBlockedMessage(.missingWebhookKey)
            || trimmedMessage.hasPrefix("Saved the payload. No webhook URL")
            || trimmedMessage.hasPrefix("Saved the payload. No webhook key")
    }

    /// Tutor must not inherit a Basic or Note hookup failure.
    static func shouldClearDeliveryStatus(message: String, newMode: TomLensMode) -> Bool {
        guard newMode == .tutor else { return false }
        if isTomHookupFailure(message) { return true }
        return message == pickWindowBeforeSendingMessage
            || message == sendingWindowMessage
            || message == emptyNoteMessage
            || message == couldNotCaptureWindowMessage
    }

    /// Shown before a Basic, Note, or Ask Tom send when the hookup is missing.
    /// The cap policy uses the same sentence, and the ask is not spent.
    static let setTomHookupFirstMessage = "Set Tom hookup first."
    static let signInToChatGPTFirstMessage = "Sign in to ChatGPT first."

    /// Empty note, switch-off, and a missing window still win. A missing
    /// hookup stops the send before capture so the ask is not spent.
    static func messageBlockingWindowSend(
        question: String,
        isSwitchedOn: Bool,
        windowIsPicked: Bool,
        tomHookupIsSet: Bool
    ) -> String? {
        let trimmedQuestion = question.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedQuestion.isEmpty { return emptyNoteMessage }
        if !isSwitchedOn { return TomRelayStatusPresentation.askBlockedMessage(.switchedOff) }
        if !windowIsPicked { return pickWindowBeforeSendingMessage }
        return messageBlockingTomHookup(tomHookupIsSet: tomHookupIsSet)
    }

    /// An empty question falls through to the cap policy, which rejects it
    /// without spending an ask. A real question with no hookup stops here.
    static func messageBlockingAskTom(question: String, tomHookupIsSet: Bool) -> String? {
        let trimmedQuestion = question.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedQuestion.isEmpty { return nil }
        return messageBlockingTomHookup(tomHookupIsSet: tomHookupIsSet)
    }

    static func messageBlockingTomHookup(tomHookupIsSet: Bool) -> String? {
        tomHookupIsSet ? nil : setTomHookupFirstMessage
    }

    static func messageBlockingTutorHotkey(chatGPTIsSignedIn: Bool) -> String? {
        chatGPTIsSignedIn ? nil : signInToChatGPTFirstMessage
    }

    /// Hookup failures stay tied to Tom. In Tutor they are not a ChatGPT failure.
    static func visibleDeliveryStatus(message: String, mode: TomLensMode) -> String? {
        let trimmedMessage = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedMessage.isEmpty else { return nil }
        guard mode == .tutor, isTomHookupFailure(trimmedMessage) else { return trimmedMessage }
        if trimmedMessage == setTomHookupFirstMessage {
            return "Set Tom hookup first. Tutor still talks to ChatGPT."
        }
        return "Tom hookup is not set, so nothing was sent. Tutor still talks to ChatGPT."
    }
}

/// One setup list for the status window and the menu bar.
/// It names blockers before a send. It never includes a hookup secret.
nonisolated struct TomLensPreflightRow: Equatable, Identifiable {
    let id: String
    let title: String
    let detail: String
    let scope: String
    let isReady: Bool
    /// Not ready, and this mode cannot do its job until it is.
    let blocksCurrentMode: Bool
    /// Opens an existing path. Nil when the row is already ready.
    /// The title is a verb. It is never a stored address.
    let action: TomLensPreflightAction?
}

nonisolated enum TomLensPreflightAction: Equatable {
    case grantScreenContent
    case setTomHookup
    case signInToChatGPT

    var title: String {
        switch self {
        case .grantScreenContent: return "Grant"
        case .setTomHookup: return "Set"
        case .signInToChatGPT: return "Sign in"
        }
    }
}

nonisolated enum TomLensPreflight {
    /// Both pieces have to be stored before a send can leave the Mac.
    static func tomHookupIsSet(hasDestination: Bool, hasKey: Bool) -> Bool {
        hasDestination && hasKey
    }

    static func rows(
        mode: TomLensMode,
        windowIsPicked: Bool,
        watchingLabel: String,
        chatGPTIsSignedIn: Bool,
        screenContentIsGranted: Bool,
        tomHookupIsSet: Bool
    ) -> [TomLensPreflightRow] {
        [
            TomLensPreflightRow(
                id: "window",
                title: "Window",
                detail: windowIsPicked ? watchingLabel : "Not picked",
                scope: "",
                isReady: windowIsPicked,
                blocksCurrentMode: !windowIsPicked,
                action: nil
            ),
            TomLensPreflightRow(
                id: "chatgpt",
                title: "ChatGPT",
                detail: chatGPTIsSignedIn ? "Signed in" : "Not signed in",
                scope: "Tutor",
                isReady: chatGPTIsSignedIn,
                blocksCurrentMode: mode == .tutor && !chatGPTIsSignedIn,
                action: chatGPTIsSignedIn ? nil : .signInToChatGPT
            ),
            TomLensPreflightRow(
                id: "screen-content",
                title: "Screen Content",
                detail: screenContentIsGranted ? "Granted" : "Not granted",
                scope: "",
                isReady: screenContentIsGranted,
                blocksCurrentMode: !screenContentIsGranted,
                action: screenContentIsGranted ? nil : .grantScreenContent
            ),
            TomLensPreflightRow(
                id: "tom-hookup",
                title: "Tom hookup",
                detail: tomHookupIsSet ? "Set" : "Not set",
                scope: "Basic, Note, Ask Tom",
                isReady: tomHookupIsSet,
                blocksCurrentMode: (mode == .basic || mode == .note) && !tomHookupIsSet,
                action: tomHookupIsSet ? nil : .setTomHookup
            ),
        ]
    }
}
