//
//  TomLensModeTests.swift
//  leanring-buddyTests
//

import Foundation
import Testing
@testable import TomLens

struct TomLensModeTests {

    @Test func missingOrUnknownModeStaysOnTutor() {
        #expect(TomLensMode.stored(nil) == .tutor)
        #expect(TomLensMode.stored("") == .tutor)
        #expect(TomLensMode.stored("coach") == .tutor)
        #expect(TomLensMode.stored("tutor") == .tutor)
        #expect(TomLensMode.stored("basic") == .basic)
        #expect(TomLensMode.stored("note") == .note)
        #expect(TomLensMode.defaultMode == .tutor)
    }

    @Test func hotkeyPressFollowsTheModeAndDoesNothingWhileOff() {
        #expect(TomLensModePolicy.pressAction(mode: .basic, isSwitchedOn: false) == nil)
        #expect(TomLensModePolicy.pressAction(mode: .note, isSwitchedOn: false) == nil)
        #expect(TomLensModePolicy.pressAction(mode: .tutor, isSwitchedOn: false) == nil)
        #expect(TomLensModePolicy.pressAction(mode: .basic, isSwitchedOn: true) == .sendWindowToTom)
        #expect(TomLensModePolicy.pressAction(mode: .note, isSwitchedOn: true) == .recordNote)
        #expect(TomLensModePolicy.pressAction(mode: .tutor, isSwitchedOn: true) == .talkToChatGPT)
    }

    @Test func basicQuestionIsNonEmptySoTheAskCapCanApply() {
        let question = TomLensModePolicy.basicWindowQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        #expect(!question.isEmpty)
        #expect(TomRelayCapsPolicy.askBlock(
            isSwitchedOn: true,
            hasWebhookURL: true,
            hasWebhookKey: true,
            asksAlreadySent: 0,
            lastAskAt: nil,
            question: question,
            now: Date(timeIntervalSince1970: 1_000)
        ) == nil)
    }

    @Test func tutorHotkeyWordingStaysThePreviousSentence() {
        #expect(TomLensMode.tutor.hotkeyInstruction == TomLensStatusPresentation.readyHotkeyStatus)
        #expect(TomLensStatusPresentation.hotkeyStatus(registrationFailureMessage: nil, mode: .tutor) == "Hold Control+Option+Z")
        #expect(TomLensStatusPresentation.hotkeyStatus(registrationFailureMessage: nil, mode: .basic) == TomLensMode.basic.hotkeyInstruction)
        #expect(TomLensStatusPresentation.hotkeyStatus(registrationFailureMessage: "taken", mode: .note) == "taken")
    }

    @Test func blockedAskCopyIsTheStatusMessage() {
        #expect(TomRelayStatusPresentation.askBlockedMessage(.askCapReached) == "6 asks already used this session.")
        #expect(TomRelayStatusPresentation.askBlockedMessage(.tooSoon(secondsRemaining: 90)) == "Wait 90s before the next ask.")
        #expect(TomLensModePresentation.emptyNoteMessage.contains("Control+Option+Z"))
        #expect(TomLensModePresentation.advisoryNote(mode: .tutor) == TomRelayStatusPresentation.advisoryNote)
        #expect(TomLensModePresentation.sendButtonTitle(mode: .note) == "Send note")
        #expect(TomLensModePresentation.sendButtonTitle(mode: .tutor) == "Ask Tom")
    }

    @Test func drawClickThroughIsOffOnlyWhileDrawing() {
        #expect(WindowInkOverlayPolicy.isClickThrough(isDrawEnabled: false))
        #expect(!WindowInkOverlayPolicy.isClickThrough(isDrawEnabled: true))
        #expect(TomLensModePresentation.drawDetail(isDrawEnabled: false) == TomLensModePresentation.drawOffDetail)
        #expect(TomLensModePresentation.drawDetail(isDrawEnabled: true) == TomLensModePresentation.drawOnDetail)
    }
}
