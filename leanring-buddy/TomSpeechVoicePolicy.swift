//
//  TomSpeechVoicePolicy.swift
//  leanring-buddy
//
//  Spoken replies stay on macOS system voices. The rate is a multiplier of
//  AVSpeechUtteranceDefaultSpeechRate, kept in the narrow band that still
//  sounds clear. No catalog, no paid voice, no network.
//

import Foundation

nonisolated struct TomSpeechVoiceChoice: Equatable {
    var identifier: String
    var name: String
    var language: String
    var qualityRank: Int
}

nonisolated enum TomSpeechVoicePolicy {
    static let defaultRateMultiplier = 1.25
    static let minimumRateMultiplier = 1.20
    static let maximumRateMultiplier = 1.30
    static let rateDefaultsKey = "TomLensSpeechRateMultiplier"
    static let voiceIdentifierDefaultsKey = "TomLensSpeechVoiceIdentifier"
    static let selectableVoiceLimit = 6

    static func clampedRateMultiplier(_ rateMultiplier: Double) -> Double {
        min(maximumRateMultiplier, max(minimumRateMultiplier, rateMultiplier))
    }

    /// Missing or nonsense values use the faster default, still inside the band.
    static func storedRateMultiplier(rawValue: Double?) -> Double {
        guard let rawValue, rawValue.isFinite, rawValue > 0 else { return defaultRateMultiplier }
        return clampedRateMultiplier(rawValue)
    }

    static func preferredVoice(among choices: [TomSpeechVoiceChoice]) -> TomSpeechVoiceChoice? {
        rankedEnglishVoices(among: choices).first
    }

    static func rankedEnglishVoices(among choices: [TomSpeechVoiceChoice]) -> [TomSpeechVoiceChoice] {
        choices
            .filter { $0.language.lowercased().hasPrefix("en") && !$0.identifier.isEmpty && !$0.name.isEmpty }
            .sorted { rank(of: $0) > rank(of: $1) }
    }

    static func selectableVoices(among choices: [TomSpeechVoiceChoice]) -> [TomSpeechVoiceChoice] {
        Array(rankedEnglishVoices(among: choices).prefix(selectableVoiceLimit))
    }

    /// A stored identifier wins when that English voice is still installed.
    static func selectedVoice(storedIdentifier: String?, among choices: [TomSpeechVoiceChoice]) -> TomSpeechVoiceChoice? {
        if let storedIdentifier {
            let trimmedIdentifier = storedIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
            if let storedVoice = rankedEnglishVoices(among: choices).first(where: { $0.identifier == trimmedIdentifier }) {
                return storedVoice
            }
        }
        return preferredVoice(among: choices)
    }

    static func speedLabel(rateMultiplier: Double) -> String {
        let hundredths = Int((clampedRateMultiplier(rateMultiplier) * 100).rounded())
        let whole = hundredths / 100
        let fraction = hundredths % 100
        let fractionText = fraction < 10 ? "0\(fraction)" : "\(fraction)"
        return "Speech speed \(whole).\(fractionText)×"
    }

    static func voiceLabel(name: String, qualityRank: Int) -> String {
        "Voice: \(name) (\(qualityName(qualityRank: qualityRank)))"
    }

    static func voiceMenuTitle(name: String, qualityRank: Int) -> String {
        "\(name) (\(qualityName(qualityRank: qualityRank)))"
    }

    static func qualityName(qualityRank: Int) -> String {
        switch qualityRank {
        case 2...: return "Premium"
        case 1: return "Enhanced"
        default: return "System"
        }
    }

    /// Premium outranks enhanced, enhanced outranks the default voice.
    /// Within one quality, en-US outranks en-GB, which outranks other English.
    static func rank(of choice: TomSpeechVoiceChoice) -> Int {
        let language = choice.language.lowercased()
        let languageBonus: Int
        if language == "en-us" {
            languageBonus = 30
        } else if language.hasPrefix("en-us") {
            languageBonus = 20
        } else if language.hasPrefix("en-gb") {
            languageBonus = 10
        } else {
            languageBonus = 0
        }
        return choice.qualityRank * 100 + languageBonus
    }
}
