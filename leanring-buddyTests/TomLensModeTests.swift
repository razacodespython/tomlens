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

    @Test func basicTrustLineDoesNotSayHoldOrListen() {
        let basicTrustLine = TomLensStatusPresentation.trustDetail(mode: .basic)
        #expect(basicTrustLine == TomLensStatusPresentation.basicTrustDetail)
        #expect(!basicTrustLine.localizedCaseInsensitiveContains("hold"))
        #expect(!basicTrustLine.localizedCaseInsensitiveContains("listen"))
        let noteTrustLine = TomLensStatusPresentation.trustDetail(mode: .note)
        let tutorTrustLine = TomLensStatusPresentation.trustDetail(mode: .tutor)
        #expect(noteTrustLine == TomLensStatusPresentation.trustDetail)
        #expect(tutorTrustLine == TomLensStatusPresentation.trustDetail)
        #expect(noteTrustLine.localizedCaseInsensitiveContains("hold"))
        #expect(noteTrustLine.localizedCaseInsensitiveContains("listens"))
        #expect(tutorTrustLine.localizedCaseInsensitiveContains("hold"))
        #expect(tutorTrustLine.localizedCaseInsensitiveContains("listens"))
    }

    @Test func windowSendStopsForAMissingHookupBeforeAnAsk() {
        let question = TomLensModePolicy.basicWindowQuestion
        #expect(TomLensModePresentation.messageBlockingWindowSend(
            question: "   ",
            isSwitchedOn: true,
            windowIsPicked: true,
            tomHookupIsSet: false
        ) == TomLensModePresentation.emptyNoteMessage)
        #expect(TomLensModePresentation.messageBlockingWindowSend(
            question: question,
            isSwitchedOn: false,
            windowIsPicked: true,
            tomHookupIsSet: false
        ) == TomRelayStatusPresentation.askBlockedMessage(.switchedOff))
        #expect(TomLensModePresentation.messageBlockingWindowSend(
            question: question,
            isSwitchedOn: true,
            windowIsPicked: false,
            tomHookupIsSet: false
        ) == TomLensModePresentation.pickWindowBeforeSendingMessage)
        let missingHookup = TomLensModePresentation.messageBlockingWindowSend(
            question: question,
            isSwitchedOn: true,
            windowIsPicked: true,
            tomHookupIsSet: false
        )
        #expect(missingHookup == TomLensModePresentation.setTomHookupFirstMessage)
        #expect(missingHookup == "Set Tom hookup first.")
        #expect(TomLensModePresentation.messageBlockingWindowSend(
            question: "Watch the open.",
            isSwitchedOn: true,
            windowIsPicked: true,
            tomHookupIsSet: false
        ) == TomLensModePresentation.setTomHookupFirstMessage)
        #expect(TomLensModePresentation.messageBlockingWindowSend(
            question: question,
            isSwitchedOn: true,
            windowIsPicked: true,
            tomHookupIsSet: true
        ) == nil)
        #expect(TomLensModePresentation.messageBlockingTomHookup(tomHookupIsSet: false) == TomLensModePresentation.setTomHookupFirstMessage)
        #expect(TomLensModePresentation.messageBlockingTomHookup(tomHookupIsSet: true) == nil)
    }

    @Test func askTomStopsForAMissingHookupWithoutReplacingAnEmptyQuestion() {
        #expect(TomLensModePresentation.messageBlockingAskTom(question: "   ", tomHookupIsSet: false) == nil)
        #expect(TomLensModePresentation.messageBlockingAskTom(question: "Review this window.", tomHookupIsSet: false) == "Set Tom hookup first.")
        #expect(TomLensModePresentation.messageBlockingAskTom(question: "Review this window.", tomHookupIsSet: true) == nil)
        let now = Date(timeIntervalSince1970: 10_000)
        let missingDestination = TomRelayCapsPolicy.askBlock(
            isSwitchedOn: true,
            hasWebhookURL: false,
            hasWebhookKey: false,
            asksAlreadySent: 2,
            lastAskAt: now.addingTimeInterval(-10),
            question: TomLensModePolicy.basicWindowQuestion,
            now: now
        )
        #expect(missingDestination == .missingWebhookURL)
        #expect(TomRelayStatusPresentation.askBlockedMessage(.missingWebhookURL) == TomLensModePresentation.setTomHookupFirstMessage)
        #expect(TomRelayStatusPresentation.askBlockedMessage(.missingWebhookKey) == TomLensModePresentation.setTomHookupFirstMessage)
        #expect(!TomLensModePresentation.setTomHookupFirstMessage.localizedCaseInsensitiveContains("nothing was sent"))
    }

    @Test func tutorHotkeyStopsUntilChatGPTIsSignedIn() {
        #expect(TomLensModePresentation.messageBlockingTutorHotkey(chatGPTIsSignedIn: false) == "Sign in to ChatGPT first.")
        #expect(TomLensModePresentation.messageBlockingTutorHotkey(chatGPTIsSignedIn: true) == nil)
        #expect(TomLensModePresentation.signInToChatGPTFirstMessage == "Sign in to ChatGPT first.")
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
        #expect(tutorRows[1].action == .signInToChatGPT)
        #expect(tutorRows[1].action?.title == "Sign in")
        #expect(tutorRows[2].detail == "Not granted")
        #expect(tutorRows[2].action == .grantScreenContent)
        #expect(tutorRows[2].action?.title == "Grant")
        #expect(tutorRows[2].blocksCurrentMode)
        #expect(tutorRows[3].detail == "Not set")
        #expect(tutorRows[3].scope == "Basic, Note, Ask Tom")
        #expect(!tutorRows[3].blocksCurrentMode)
        #expect(tutorRows[3].action == .setTomHookup)
        #expect(tutorRows[3].action?.title == "Set")
        #expect(!tutorRows[3].detail.contains("http"))
        #expect(!tutorRows[3].detail.contains("://"))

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
        #expect(basicRows[0].action == nil)
        #expect(!basicRows[1].blocksCurrentMode)
        #expect(basicRows[1].action == .signInToChatGPT)
        #expect(basicRows[2].detail == "Granted")
        #expect(basicRows[2].action == nil)
        #expect(basicRows[3].blocksCurrentMode)
        #expect(basicRows[3].action == .setTomHookup)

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
        #expect(readyRows[1].action == nil)
        #expect(readyRows[3].detail == "Set")
        #expect(readyRows[3].action == nil)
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
        #expect(qualified == "Set Tom hookup first. Tutor still talks to ChatGPT.")
        #expect(TomLensModePresentation.visibleDeliveryStatus(message: missingDestination, mode: .basic) == missingDestination)
        let savedPayload = "Saved the payload. No webhook URL, so nothing was sent."
        #expect(TomLensModePresentation.isTomHookupFailure(savedPayload))
        #expect(TomLensModePresentation.shouldClearDeliveryStatus(message: savedPayload, newMode: .tutor))
        #expect(TomLensModePresentation.visibleDeliveryStatus(message: savedPayload, mode: .tutor) == "Tom hookup is not set, so nothing was sent. Tutor still talks to ChatGPT.")
        #expect(TomLensModePresentation.visibleDeliveryStatus(message: "   ", mode: .tutor) == nil)
        #expect(TomLensModePresentation.shouldClearDeliveryStatus(message: TomLensModePresentation.pickWindowBeforeSendingMessage, newMode: .tutor))
        #expect(!TomLensModePresentation.shouldClearDeliveryStatus(message: "Tom is thinking…", newMode: .tutor))
    }

    @Test func drawClickThroughIsOffOnlyWhileDrawing() {
        #expect(WindowInkOverlayPolicy.isClickThrough(isDrawEnabled: false))
        #expect(!WindowInkOverlayPolicy.isClickThrough(isDrawEnabled: true))
        #expect(TomLensModePresentation.drawDetail(isDrawEnabled: false) == TomLensModePresentation.drawOffDetail)
        #expect(TomLensModePresentation.drawDetail(isDrawEnabled: true) == TomLensModePresentation.drawOnDetail)
        #expect(TomLensModePresentation.drawOffDetail.contains("clicks pass through"))
        #expect(TomLensModePresentation.drawOnDetail.contains("Control+Option+Escape"))
    }
}
