//
//  AppleSpeechSynthesizerClient.swift
//  leanring-buddy
//
//  On-device text-to-speech via AVSpeechSynthesizer. Replaces the paid cloud
//  TTS client and keeps its call surface (speakText / stopPlayback /
//  isPlaying) so CompanionManager's pipeline is unchanged.
//

import AVFoundation
import Foundation

@MainActor
final class AppleSpeechSynthesizerClient {
    private let speechSynthesizer = AVSpeechSynthesizer()

    /// True while an utterance is being spoken. Used to delay the transient
    /// overlay hide until speech finishes.
    var isPlaying: Bool {
        speechSynthesizer.isSpeaking
    }

    /// Starts speaking immediately and returns; playback continues in the background.
    func speakText(_ text: String) throws {
        stopPlayback()
        enqueueText(text)
    }

    /// Queues speech without cutting off a ChatGPT reply already in progress.
    /// Tom's review is advisory and must not interrupt the live answer.
    func enqueueText(_ text: String) {
        let cleanedText = PushToTalkUtterancePolicy.cleanedTextForSpeech(text)
        guard !cleanedText.isEmpty else { return }
        let utterance = AVSpeechUtterance(string: cleanedText)
        utterance.voice = TomSpeechVoiceCatalog.selectedVoice()
        let rateMultiplier = TomSpeechVoicePolicy.storedRateMultiplier(
            rawValue: UserDefaults.standard.object(forKey: TomSpeechVoicePolicy.rateDefaultsKey) as? Double
        )
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * Float(rateMultiplier)
        speechSynthesizer.speak(utterance)
    }

    func stopPlayback() {
        guard speechSynthesizer.isSpeaking else { return }
        speechSynthesizer.stopSpeaking(at: .immediate)
    }
}

/// Installed system voices. Premium English wins, then enhanced, then any English.
enum TomSpeechVoiceCatalog {
    private static var cachedChoices: [TomSpeechVoiceChoice]?

    static func selectableChoices() -> [TomSpeechVoiceChoice] {
        TomSpeechVoicePolicy.selectableVoices(among: choices())
    }

    static func selectedChoice() -> TomSpeechVoiceChoice? {
        TomSpeechVoicePolicy.selectedVoice(
            storedIdentifier: UserDefaults.standard.string(forKey: TomSpeechVoicePolicy.voiceIdentifierDefaultsKey),
            among: choices()
        )
    }

    static func selectedVoice() -> AVSpeechSynthesisVoice? {
        if let choice = selectedChoice(), let voice = AVSpeechSynthesisVoice(identifier: choice.identifier) {
            return voice
        }
        return AVSpeechSynthesisVoice(language: "en-US")
    }

    private static func choices() -> [TomSpeechVoiceChoice] {
        if let cachedChoices { return cachedChoices }
        let loadedChoices = AVSpeechSynthesisVoice.speechVoices().map { voice in
            TomSpeechVoiceChoice(
                identifier: voice.identifier,
                name: voice.name,
                language: voice.language,
                qualityRank: qualityRank(of: voice.quality)
            )
        }
        cachedChoices = loadedChoices
        return loadedChoices
    }

    private static func qualityRank(of quality: AVSpeechSynthesisVoiceQuality) -> Int {
        switch quality {
        case .premium: return 2
        case .enhanced: return 1
        default: return 0
        }
    }
}
