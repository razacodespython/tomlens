//
//  TomLensEscapeShortcuts.swift
//  leanring-buddy
//
//  Carbon hot keys that still work while Draw owns the pointer over the
//  picked window. Same mechanism as Control+Option+Z: RegisterEventHotKey,
//  no event tap, no Accessibility, no Input Monitoring. Press performs the
//  action once. Release does nothing, so a held key cannot quit twice.
//

import Foundation

nonisolated enum TomLensEscapeShortcutKind: Equatable {
    case turnDrawOff
    case openStatusWindow
    case quitTomLens
}

nonisolated enum TomLensEscapeShortcuts {
    /// controlKey | optionKey. Same modifiers as push-to-talk, different keys.
    /// Push-to-talk owns hot key id 1. These start at 2.
    static let carbonModifierFlags: UInt32 = 0x1000 | 0x0800
    /// kVK_Escape
    static let turnDrawOffVirtualKeyCode: UInt32 = 0x35
    static let turnDrawOffHotKeyIdentifier: UInt32 = 2
    /// kVK_ANSI_O
    static let openStatusVirtualKeyCode: UInt32 = 0x1F
    static let openStatusHotKeyIdentifier: UInt32 = 3
    /// kVK_ANSI_Q
    static let quitVirtualKeyCode: UInt32 = 0x0C
    static let quitHotKeyIdentifier: UInt32 = 4

    static let turnDrawOffLabel = "Control+Option+Escape"
    static let openStatusLabel = "Control+Option+O"
    static let quitLabel = "Control+Option+Q"

    static func kind(forHotKeyIdentifier identifier: UInt32) -> TomLensEscapeShortcutKind? {
        switch identifier {
        case turnDrawOffHotKeyIdentifier: return .turnDrawOff
        case openStatusHotKeyIdentifier: return .openStatusWindow
        case quitHotKeyIdentifier: return .quitTomLens
        default: return nil
        }
    }

    /// A press runs the shortcut once. A release, a repeat of an unknown id,
    /// and the push-to-talk id do nothing here.
    static func action(forHotKeyIdentifier identifier: UInt32, eventIsPress: Bool) -> TomLensEscapeShortcutKind? {
        guard eventIsPress else { return nil }
        return kind(forHotKeyIdentifier: identifier)
    }
}
