//
//  leanring_buddyTests.swift
//  leanring-buddyTests
//
//  Created by thorfinn on 3/2/26.
//

import Carbon.HIToolbox
import Testing
@testable import TomLens

/// WindowPositionManager is MainActor-isolated. The test target does not
/// inherit the app target's default actor isolation, so these checks run
/// on the main actor explicitly.
@MainActor
struct leanring_buddyTests {

    @Test func firstPermissionRequestUsesSystemPromptOnly() async throws {
        let presentationDestination = WindowPositionManager.permissionRequestPresentationDestination(
            hasPermissionNow: false,
            hasAttemptedSystemPrompt: false
        )

        #expect(presentationDestination == .systemPrompt)
    }

    @Test func repeatedPermissionRequestOpensSystemSettings() async throws {
        let presentationDestination = WindowPositionManager.permissionRequestPresentationDestination(
            hasPermissionNow: false,
            hasAttemptedSystemPrompt: true
        )

        #expect(presentationDestination == .systemSettings)
    }

    @Test func knownGrantedScreenRecordingPermissionSkipsTheGate() async throws {
        let shouldTreatPermissionAsGranted = WindowPositionManager.shouldTreatScreenRecordingPermissionAsGrantedForSessionLaunch(
            hasScreenRecordingPermissionNow: false,
            hasPreviouslyConfirmedScreenRecordingPermission: true
        )

        #expect(shouldTreatPermissionAsGranted)
    }

    @Test func pushToTalkRawValuesMatchCarbonConstants() {
        #expect(BuddyPushToTalkShortcut.carbonVirtualKeyCode == UInt32(kVK_ANSI_Z))
        #expect(BuddyPushToTalkShortcut.carbonModifierFlags == UInt32(controlKey | optionKey))
    }

    @Test func escapeShortcutRawValuesMatchCarbonConstants() {
        #expect(TomLensEscapeShortcuts.turnDrawOffVirtualKeyCode == UInt32(kVK_Escape))
        #expect(TomLensEscapeShortcuts.openStatusVirtualKeyCode == UInt32(kVK_ANSI_O))
        #expect(TomLensEscapeShortcuts.quitVirtualKeyCode == UInt32(kVK_ANSI_Q))
        #expect(TomLensEscapeShortcuts.carbonModifierFlags == UInt32(controlKey | optionKey))
        #expect(TomLensEscapeShortcuts.turnDrawOffVirtualKeyCode != BuddyPushToTalkShortcut.carbonVirtualKeyCode)
    }
}
