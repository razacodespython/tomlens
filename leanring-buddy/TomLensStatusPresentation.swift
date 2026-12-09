//
//  TomLensStatusPresentation.swift
//  leanring-buddy
//
//  Pure text and state mapping for the TomLens status window. No AppKit,
//  so the Linux tests can check what the window says without a Mac.
//

import Foundation

/// The phase of the voice pipeline, without the menu-bar on/off switch.
nonisolated enum TomLensVoicePhase: Equatable {
    case idle
    case listening
    case processing
    case responding
}

/// What the status window should say TomLens is doing right now.
nonisolated enum TomLensActivity: Equatable {
    case off
    case idle
    case listening
    case thinking
    case speaking

    var label: String {
        switch self {
        case .off: return "Off"
        case .idle: return "Idle"
        case .listening: return "Listening"
        case .thinking: return "Thinking"
        case .speaking: return "Speaking"
        }
    }

    /// Off wins over the voice pipeline: the hot key is unregistered until
    /// the switch is on, so a stale listening phase must not look active.
    static func resolve(isSwitchedOn: Bool, voicePhase: TomLensVoicePhase) -> TomLensActivity {
        guard isSwitchedOn else { return .off }
        switch voicePhase {
        case .idle: return .idle
        case .listening: return .listening
        case .processing: return .thinking
        case .responding: return .speaking
        }
    }
}

nonisolated enum TomLensStatusPresentation {
    static let testLookPrompt = "What do you see?"
    static let hotkeyName = "Control+Option+Z"
    static let switchedOffHint = "Switch on, then hold Control+Option+Z"
    static let switchedOffPressHint = "Switch on, then press Control+Option+Z"
    static let readyHotkeyStatus = "Hold Control+Option+Z"
    /// The menu-bar trust sentence, repeated in the status window.
    static let trustTitle = "TomLens: a view-only trading tutor."
    /// Note and Tutor hold the hotkey, so the trust line can say so.
    static let trustDetail = "It sees only the one window you pick, listens only while you hold the hotkey, and never clicks, types, or places orders."
    /// Basic sends on a press. This line sits next to Press copy, so it does not say hold or listen.
    static let basicTrustDetail = "It sees only the one window you pick, and never clicks, types, or places orders."

    static func trustDetail(mode: TomLensMode) -> String {
        switch mode {
        case .basic:
            return basicTrustDetail
        case .note, .tutor:
            return trustDetail
        }
    }
    static let drawOffShortcutLabel = "Draw off: Control+Option+Escape"
    static let openTomLensShortcutLabel = "Open TomLens: Control+Option+O"
    static let quitShortcutLabel = "Quit: Control+Option+Q"
    /// One line for the status window and the menu bar, so the way out is visible while Draw is on.
    static let escapeShortcutSummary = "Draw off: Control+Option+Escape. Open TomLens: Control+Option+O. Quit: Control+Option+Q."
    static let openTomLensButtonTitle = "Open TomLens (Control+Option+O)"
    static let quitTomLensButtonTitle = "Quit TomLens (Control+Option+Q)"
    static let permissionRevokedAfterUpdateNote = "If a permission shows revoked after an update, toggle TomLens off and on in System Settings, or click Reset."
    static let noWindowPickedLabel = "No window picked"

    static func watchingLabel(applicationName: String?, windowTitle: String?) -> String {
        guard let applicationName, !applicationName.isEmpty else { return noWindowPickedLabel }
        guard let windowTitle, !windowTitle.isEmpty else { return "Watching: \(applicationName)" }
        return "Watching: \(applicationName) – \(windowTitle)"
    }

    /// The registration error replaces the hold instruction so a taken
    /// shortcut is visible instead of looking like a silent success.
    static func hotkeyStatus(registrationFailureMessage: String?, mode: TomLensMode = .tutor) -> String {
        guard let registrationFailureMessage, !registrationFailureMessage.isEmpty else {
            if mode == .tutor { return readyHotkeyStatus }
            return mode.hotkeyInstruction
        }
        return registrationFailureMessage
    }

    /// One hint for the status window and the menu bar. Basic presses.
    /// Note and Tutor hold. A taken shortcut replaces either sentence.
    static func hotkeyHint(isSwitchedOn: Bool, mode: TomLensMode, registrationFailureMessage: String?) -> String {
        if let registrationFailureMessage, !registrationFailureMessage.isEmpty {
            return registrationFailureMessage
        }
        guard isSwitchedOn else {
            return mode == .basic ? switchedOffPressHint : switchedOffHint
        }
        return hotkeyStatus(registrationFailureMessage: nil, mode: mode)
    }

    static func callsUsedLabel(callsUsed: Int, hourlyCap: Int) -> String {
        "\(callsUsed) of \(hourlyCap) calls used this hour"
    }

    static func chatGPTStatusLabel(isSignedIn: Bool, email: String?) -> String {
        if isSignedIn, let email, !email.isEmpty {
            return "Signed in as \(email)"
        }
        return "Not signed in"
    }
}

/// What the Mac has decided about one privacy permission.
nonisolated enum TomLensPermissionStatus: Equatable {
    case notDetermined
    case granted
    case denied
}

/// What the status-window button should do for that decision.
nonisolated enum TomLensPermissionAction: Equatable {
    case allow
    case openSettings
    case none
}

nonisolated enum TomLensPermissionPresentation {
    static func action(for status: TomLensPermissionStatus) -> TomLensPermissionAction {
        switch status {
        case .notDetermined: return .allow
        case .granted: return .none
        case .denied: return .openSettings
        }
    }

    static func buttonTitle(for status: TomLensPermissionStatus) -> String? {
        switch action(for: status) {
        case .allow: return "Allow"
        case .openSettings: return "Open Settings"
        case .none: return nil
        }
    }

    /// Screen Recording has no notDetermined API. The first failed preflight
    /// this launch is still the system prompt; after that, open Settings.
    static func screenRecordingStatus(preflightGranted: Bool, hasAttemptedSystemPrompt: Bool) -> TomLensPermissionStatus {
        if preflightGranted { return .granted }
        return hasAttemptedSystemPrompt ? .denied : .notDetermined
    }

    static func authorizationStatus(isAuthorized: Bool, isNotDetermined: Bool) -> TomLensPermissionStatus {
        if isAuthorized { return .granted }
        return isNotDetermined ? .notDetermined : .denied
    }
}
