//
//  TomLensEscapeShortcutMonitor.swift
//  leanring-buddy
//
//  Registers the Draw-off, Open, and Quit hot keys for as long as TomLens
//  is running, including while the ink overlay has the pointer. Carbon
//  RegisterEventHotKey tells the app only about its own combos.
//

import Carbon.HIToolbox
import Foundation

final class TomLensEscapeShortcutMonitor {
    var onPressed: ((TomLensEscapeShortcutKind) -> Void)?

    /// Nil when every shortcut registered. The status window shows this
    /// when a combo is already taken.
    private(set) var registrationFailureMessage: String?

    private var registeredHotKeyReferences: [EventHotKeyRef] = []
    private var installedEventHandlerReference: EventHandlerRef?

    /// Same four-char code as push-to-talk ('TLNS'). Ids 2...4 are ours.
    private static let hotKeySignature: OSType = 0x544C_4E53

    var isRegistered: Bool {
        !registeredHotKeyReferences.isEmpty
    }

    deinit {
        stop()
    }

    func start() {
        guard registeredHotKeyReferences.isEmpty else { return }

        var hotKeyEventTypes = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
        ]

        let hotKeyEventHandler: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            let monitor = Unmanaged<TomLensEscapeShortcutMonitor>.fromOpaque(userData).takeUnretainedValue()
            return monitor.handleHotKeyEvent(event)
        }

        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            hotKeyEventHandler,
            hotKeyEventTypes.count,
            &hotKeyEventTypes,
            Unmanaged.passUnretained(self).toOpaque(),
            &installedEventHandlerReference
        )
        guard installStatus == noErr else {
            registrationFailureMessage = "TomLens couldn't install the Draw off, Open, and Quit shortcuts (status \(installStatus))."
            return
        }

        let registrations: [(UInt32, UInt32, String)] = [
            (TomLensEscapeShortcuts.turnDrawOffVirtualKeyCode, TomLensEscapeShortcuts.turnDrawOffHotKeyIdentifier, TomLensEscapeShortcuts.turnDrawOffLabel),
            (TomLensEscapeShortcuts.openStatusVirtualKeyCode, TomLensEscapeShortcuts.openStatusHotKeyIdentifier, TomLensEscapeShortcuts.openStatusLabel),
            (TomLensEscapeShortcuts.quitVirtualKeyCode, TomLensEscapeShortcuts.quitHotKeyIdentifier, TomLensEscapeShortcuts.quitLabel),
        ]
        var failures: [String] = []
        for (virtualKeyCode, identifier, label) in registrations {
            let status = register(virtualKeyCode: virtualKeyCode, identifier: identifier)
            if status != noErr {
                failures.append("\(label) didn't register (status \(status)).")
            }
        }
        if registeredHotKeyReferences.isEmpty {
            removeInstalledEventHandler()
        }
        registrationFailureMessage = failures.isEmpty ? nil : failures.joined(separator: " ")
    }

    func stop() {
        for hotKeyReference in registeredHotKeyReferences {
            UnregisterEventHotKey(hotKeyReference)
        }
        registeredHotKeyReferences = []
        removeInstalledEventHandler()
        registrationFailureMessage = nil
    }

    private func register(virtualKeyCode: UInt32, identifier: UInt32) -> OSStatus {
        let hotKeyID = EventHotKeyID(signature: Self.hotKeySignature, id: identifier)
        var hotKeyReference: EventHotKeyRef?
        let status = RegisterEventHotKey(
            virtualKeyCode,
            TomLensEscapeShortcuts.carbonModifierFlags,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyReference
        )
        if status == noErr, let hotKeyReference {
            registeredHotKeyReferences.append(hotKeyReference)
        }
        return status
    }

    private func removeInstalledEventHandler() {
        if let installedEventHandlerReference {
            RemoveEventHandler(installedEventHandlerReference)
            self.installedEventHandlerReference = nil
        }
    }

    private func handleHotKeyEvent(_ event: EventRef) -> OSStatus {
        var hotKeyID = EventHotKeyID()
        let parameterStatus = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotKeyID
        )
        guard parameterStatus == noErr, hotKeyID.signature == Self.hotKeySignature else {
            return OSStatus(eventNotHandledErr)
        }

        let eventIsPress: Bool
        switch GetEventKind(event) {
        case UInt32(kEventHotKeyPressed):
            eventIsPress = true
        case UInt32(kEventHotKeyReleased):
            eventIsPress = false
        default:
            return OSStatus(eventNotHandledErr)
        }

        guard let shortcut = TomLensEscapeShortcuts.action(forHotKeyIdentifier: hotKeyID.id, eventIsPress: eventIsPress) else {
            return OSStatus(eventNotHandledErr)
        }
        onPressed?(shortcut)
        return noErr
    }
}
