//
//  TomLensModeControls.swift
//  leanring-buddy
//
//  Mode, Draw, and speech controls shared by the status window and, for
//  mode and Draw, the menu-bar panel. Speech stays in the status window.
//

import SwiftUI

struct TomLensModeControls: View {
    @ObservedObject var companionManager: CompanionManager
    @ObservedObject var tomRelayCoordinator: TomRelayCoordinator
    var usesMenuBarChrome: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: usesMenuBarChrome ? 6 : 8) {
            Text("Mode")
                .font(usesMenuBarChrome ? .system(size: 12, weight: .semibold) : .headline)
                .foregroundStyle(usesMenuBarChrome ? DS.Colors.textSecondary : Color.primary)
            Picker("Mode", selection: modeSelection) {
                ForEach(TomLensMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .pointerCursor()
            Text(companionManager.tomLensMode.summary)
                .font(usesMenuBarChrome ? .system(size: 11) : .callout)
                .foregroundStyle(usesMenuBarChrome ? DS.Colors.textTertiary : Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
            drawDetail
            WindowInkColorControls(inkModel: companionManager.windowInkModel, usesMenuBarChrome: usesMenuBarChrome) {
                companionManager.clearWindowInk()
            }
            if !tomRelayCoordinator.deliveryStatusMessage.isEmpty {
                Text(tomRelayCoordinator.deliveryStatusMessage)
                    .font(usesMenuBarChrome ? .system(size: 11, weight: .medium) : .callout)
                    .foregroundStyle(Color.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var modeSelection: Binding<TomLensMode> {
        Binding(
            get: { companionManager.tomLensMode },
            set: { companionManager.setTomLensMode($0) }
        )
    }

    private var drawDetail: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text("Draw")
                    .font(usesMenuBarChrome ? .system(size: 12, weight: .semibold) : .headline)
                    .foregroundStyle(usesMenuBarChrome ? DS.Colors.textSecondary : Color.primary)
                Spacer()
                Toggle("Draw", isOn: drawSelection)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .pointerCursor()
            }
            Text(TomLensModePresentation.drawDetail(isDrawEnabled: companionManager.isDrawEnabled))
                .font(usesMenuBarChrome ? .system(size: 11) : .callout)
                .foregroundStyle(usesMenuBarChrome ? DS.Colors.textTertiary : Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var drawSelection: Binding<Bool> {
        Binding(
            get: { companionManager.isDrawEnabled },
            set: { companionManager.setDrawEnabled($0) }
        )
    }
}

private struct WindowInkColorControls: View {
    @ObservedObject var inkModel: WindowInkModel
    var usesMenuBarChrome: Bool
    var clearInk: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(WindowInkColor.choices, id: \.name) { inkColor in
                Button {
                    inkModel.selectedColor = inkColor
                } label: {
                    Circle()
                        .fill(Color(red: inkColor.red, green: inkColor.green, blue: inkColor.blue))
                        .frame(width: 16, height: 16)
                        .overlay(
                            Circle()
                                .strokeBorder(inkModel.selectedColor == inkColor ? Color.primary : Color.clear, lineWidth: 2)
                                .padding(-3)
                        )
                }
                .buttonStyle(.plain)
                .pointerCursor()
                .accessibilityLabel(inkColor.name)
                .help(inkColor.name)
            }
            Button("Clear") {
                clearInk()
            }
            .disabled(!inkModel.hasInk)
            .pointerCursor(isEnabled: inkModel.hasInk)
            if usesMenuBarChrome {
                Spacer(minLength: 0)
            }
        }
    }
}

struct TomLensVoiceControls: View {
    @ObservedObject var companionManager: CompanionManager

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Voice")
                .font(.headline)
            Text(TomSpeechVoicePolicy.speedLabel(rateMultiplier: companionManager.speechRateMultiplier))
                .font(.callout)
            Slider(
                value: $companionManager.speechRateMultiplier,
                in: TomSpeechVoicePolicy.minimumRateMultiplier...TomSpeechVoicePolicy.maximumRateMultiplier,
                step: 0.01
            )
            .accessibilityLabel("Speech speed")
            if voiceChoices.count > 1 {
                Picker("Voice", selection: voiceSelection) {
                    ForEach(voiceChoices, id: \.identifier) { choice in
                        Text(TomSpeechVoicePolicy.voiceMenuTitle(name: choice.name, qualityRank: choice.qualityRank))
                            .tag(choice.identifier)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .pointerCursor()
            }
            Text(voiceCaption)
                .font(.callout)
                .foregroundStyle(Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var voiceChoices: [TomSpeechVoiceChoice] {
        TomSpeechVoiceCatalog.selectableChoices()
    }

    private var voiceCaption: String {
        guard let choice = TomSpeechVoiceCatalog.selectedChoice() else {
            return "Voice: best installed English system voice"
        }
        return TomSpeechVoicePolicy.voiceLabel(name: choice.name, qualityRank: choice.qualityRank)
    }

    private var voiceSelection: Binding<String> {
        Binding(
            get: { TomSpeechVoiceCatalog.selectedChoice()?.identifier ?? "" },
            set: { companionManager.speechVoiceIdentifier = $0 }
        )
    }
}
