//
//  TomSpeechVoicePolicyTests.swift
//  leanring-buddyTests
//

import Foundation
import Testing
@testable import TomLens

struct TomSpeechVoicePolicyTests {

    private let premiumUS = TomSpeechVoiceChoice(identifier: "premium-us", name: "Samantha", language: "en-US", qualityRank: 2)
    private let enhancedUS = TomSpeechVoiceChoice(identifier: "enhanced-us", name: "Samantha", language: "en-US", qualityRank: 1)
    private let premiumGB = TomSpeechVoiceChoice(identifier: "premium-gb", name: "Daniel", language: "en-GB", qualityRank: 2)
    private let standardUS = TomSpeechVoiceChoice(identifier: "standard-us", name: "Alex", language: "en-US", qualityRank: 0)
    private let french = TomSpeechVoiceChoice(identifier: "fr", name: "Thomas", language: "fr-FR", qualityRank: 2)

    @Test func rateStaysInsideTheClearFasterBand() {
        #expect(TomSpeechVoicePolicy.storedRateMultiplier(rawValue: nil) == 1.25)
        #expect(TomSpeechVoicePolicy.storedRateMultiplier(rawValue: 0) == 1.25)
        #expect(TomSpeechVoicePolicy.storedRateMultiplier(rawValue: 1.0) == 1.20)
        #expect(TomSpeechVoicePolicy.storedRateMultiplier(rawValue: 1.22) == 1.22)
        #expect(TomSpeechVoicePolicy.storedRateMultiplier(rawValue: 4) == 1.30)
        #expect(TomSpeechVoicePolicy.speedLabel(rateMultiplier: 1.25) == "Speech speed 1.25×")
    }

    @Test func premiumEnglishBeatsEnhancedAndOtherLanguages() {
        let choices = [enhancedUS, premiumGB, standardUS, french, premiumUS]
        #expect(TomSpeechVoicePolicy.preferredVoice(among: choices) == premiumUS)
        #expect(TomSpeechVoicePolicy.preferredVoice(among: [enhancedUS, premiumGB, french]) == premiumGB)
        #expect(TomSpeechVoicePolicy.preferredVoice(among: [french]) == nil)
        #expect(TomSpeechVoicePolicy.rankedEnglishVoices(among: [standardUS, enhancedUS]).first == enhancedUS)
    }

    @Test func storedVoiceWinsOnlyWhenThatEnglishVoiceIsInstalled() {
        let choices = [premiumUS, enhancedUS, french]
        #expect(TomSpeechVoicePolicy.selectedVoice(storedIdentifier: "enhanced-us", among: choices) == enhancedUS)
        #expect(TomSpeechVoicePolicy.selectedVoice(storedIdentifier: "fr", among: choices) == premiumUS)
        #expect(TomSpeechVoicePolicy.selectedVoice(storedIdentifier: nil, among: choices) == premiumUS)
        #expect(TomSpeechVoicePolicy.selectedVoice(storedIdentifier: "missing", among: choices) == premiumUS)
    }

    @Test func voiceLabelNamesTheQuality() {
        #expect(TomSpeechVoicePolicy.voiceLabel(name: "Samantha", qualityRank: 2) == "Voice: Samantha (Premium)")
        #expect(TomSpeechVoicePolicy.voiceLabel(name: "Alex", qualityRank: 0) == "Voice: Alex (System)")
        #expect(TomSpeechVoicePolicy.selectableVoices(among: [premiumUS, enhancedUS, standardUS]).count == 3)
    }
}
