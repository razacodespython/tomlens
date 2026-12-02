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

    @Test func hotkeyHintUsesPressForBasicAndHoldForNoteAndTutor() {
        #expect(TomLensStatusPresentation.hotkeyHint(isSwitchedOn: true, mode: .basic, registrationFailureMessage: nil) == "Press Control+Option+Z to send the window to Tom.")
        #expect(!TomLensStatusPresentation.hotkeyHint(isSwitchedOn: true, mode: .basic, registrationFailureMessage: nil).localizedCaseInsensitiveContains("hold"))
        #expect(TomLensStatusPresentation.hotkeyHint(isSwitchedOn: false, mode: .basic, registrationFailureMessage: nil) == TomLensStatusPresentation.switchedOffPressHint)
        #expect(!TomLensStatusPresentation.switchedOffPressHint.localizedCaseInsensitiveContains("hold"))
        #expect(TomLensStatusPresentation.hotkeyHint(isSwitchedOn: true, mode: .note, registrationFailureMessage: nil).hasPrefix("Hold "))
        #expect(TomLensStatusPresentation.hotkeyHint(isSwitchedOn: true, mode: .tutor, registrationFailureMessage: nil) == "Hold Control+Option+Z")
        #expect(TomLensStatusPresentation.hotkeyHint(isSwitchedOn: false, mode: .tutor, registrationFailureMessage: nil) == TomLensStatusPresentation.switchedOffHint)
        #expect(TomLensStatusPresentation.hotkeyHint(isSwitchedOn: true, mode: .basic, registrationFailureMessage: "taken") == "taken")
    }

    @Test func destinationNamesChatGPTForTutorAndTomForTheOtherModes() {
        #expect(TomLensModePresentation.destinationLine(mode: .tutor) == "Sends to ChatGPT")
        #expect(TomLensModePresentation.destinationLine(mode: .basic) == "Sends to Tom")
        #expect(TomLensModePresentation.destinationLine(mode: .note) == "Sends to Tom")
        #expect(TomLensModePresentation.basicReviewLine.contains(TomLensModePolicy.basicWindowQuestion))
    }

    @Test func emptyNoteCopySaysItDoesNotSpendAnAsk() {
        #expect(TomLensModePresentation.emptyNoteAcknowledgement == "An empty note is acknowledged and does not spend an ask.")
    }

    @Test func preflightNamesTheBlockersWithoutASecret() {
        let watchingLabel = TomLensStatusPresentation.watchingLabel(applicationName: "ChartWindow", windowTitle: "Chart")
        let tutorRows = TomLensPreflight.rows(
            mode: .tutor,
            windowIsPicked: true,
            watchingLabel: watchingLabel,
            chatGPTIsSignedIn: false,
            screenContentIsGranted: false,
            tomHookupIsSet: false
        )
        #expect(tutorRows.map(\.title) == ["Window", "ChatGPT", "Screen Content", "Tom hookup"])
        #expect(tutorRows[0].detail == "Watching: ChartWindow – Chart")
        #expect(tutorRows[0].isReady)
        #expect(!tutorRows[0].blocksCurrentMode)
        #expect(tutorRows[1].detail == "Not signed in")
        #expect(tutorRows[1].scope == "Tutor")
        #expect(tutorRows[1].blocksCurrentMode)
        #expect(tutorRows[2].detail == "Not granted")
        #expect(tutorRows[2].showsGrantButton)
        #expect(tutorRows[2].blocksCurrentMode)
        #expect(tutorRows[3].detail == "Not set")
        #expect(tutorRows[3].scope == "Basic, Note, Ask Tom")
        #expect(!tutorRows[3].blocksCurrentMode)
        #expect(!tutorRows[3].detail.contains("http"))

        let basicRows = TomLensPreflight.rows(
            mode: .basic,
            windowIsPicked: false,
            watchingLabel: watchingLabel,
            chatGPTIsSignedIn: false,
            screenContentIsGranted: true,
            tomHookupIsSet: false
        )
        #expect(basicRows[0].detail == "Not picked")
        #expect(basicRows[0].blocksCurrentMode)
        #expect(!basicRows[1].blocksCurrentMode)
        #expect(basicRows[2].detail == "Granted")
        #expect(!basicRows[2].showsGrantButton)
        #expect(basicRows[3].blocksCurrentMode)

        let readyRows = TomLensPreflight.rows(
            mode: .note,
            windowIsPicked: true,
            watchingLabel: watchingLabel,
            chatGPTIsSignedIn: true,
            screenContentIsGranted: true,
            tomHookupIsSet: true
        )
        #expect(readyRows.count == 4)
        #expect(readyRows[0].isReady && readyRows[1].isReady && readyRows[2].isReady && readyRows[3].isReady)
        #expect(!readyRows[0].blocksCurrentMode && !readyRows[1].blocksCurrentMode && !readyRows[2].blocksCurrentMode && !readyRows[3].blocksCurrentMode)
        #expect(readyRows[1].detail == "Signed in")
        #expect(readyRows[3].detail == "Set")
    }

    @Test func tomHookupIsSetOnlyWhenBothPiecesAreStored() {
        #expect(!TomLensPreflight.tomHookupIsSet(hasDestination: false, hasKey: false))
        #expect(!TomLensPreflight.tomHookupIsSet(hasDestination: true, hasKey: false))
        #expect(!TomLensPreflight.tomHookupIsSet(hasDestination: false, hasKey: true))
        #expect(TomLensPreflight.tomHookupIsSet(hasDestination: true, hasKey: true))
    }

    @Test func switchingToTutorClearsATomHookupFailure() {
        let missingDestination = TomRelayStatusPresentation.askBlockedMessage(.missingWebhookURL)
        #expect(TomLensModePresentation.isTomHookupFailure(missingDestination))
        #expect(TomLensModePresentation.shouldClearDeliveryStatus(message: missingDestination, newMode: .tutor))
        #expect(!TomLensModePresentation.shouldClearDeliveryStatus(message: missingDestination, newMode: .basic))
        #expect(!TomLensModePresentation.shouldClearDeliveryStatus(message: missingDestination, newMode: .note))
        let qualified = TomLensModePresentation.visibleDeliveryStatus(message: missingDestination, mode: .tutor)
        #expect(qualified == "Tom hookup is not set, so nothing was sent. Tutor still talks to ChatGPT.")
        #expect(TomLensModePresentation.visibleDeliveryStatus(message: missingDestination, mode: .basic) == missingDestination)
        #expect(TomLensModePresentation.visibleDeliveryStatus(message: "   ", mode: .tutor) == nil)
        #expect(TomLensModePresentation.shouldClearDeliveryStatus(message: TomLensModePresentation.pickWindowBeforeSendingMessage, newMode: .tutor))
        #expect(!TomLensModePresentation.shouldClearDeliveryStatus(message: "Tom is thinking…", newMode: .tutor))
    }

    @Test func drawClickThroughIsOffOnlyWhileDrawing() {
        #expect(WindowInkOverlayPolicy.isClickThrough(isDrawEnabled: false))
        #expect(!WindowInkOverlayPolicy.isClickThrough(isDrawEnabled: true))
        #expect(TomLensModePresentation.drawDetail(isDrawEnabled: false) == TomLensModePresentation.drawOffDetail)
        #expect(TomLensModePresentation.drawDetail(isDrawEnabled: true) == TomLensModePresentation.drawOnDetail)
    }
}
