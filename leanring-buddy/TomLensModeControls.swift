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
    @State private var typedNoteDraft = ""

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
            Text(TomLensModePresentation.destinationLine(mode: companionManager.tomLensMode))
                .font(usesMenuBarChrome ? .system(size: 12, weight: .semibold) : .callout)
                .foregroundStyle(usesMenuBarChrome ? DS.Colors.textPrimary : Color.primary)
                .fixedSize(horizontal: false, vertical: true)
            if companionManager.tomLensMode == .basic {
                Text(TomLensModePresentation.basicReviewLine)
                    .font(usesMenuBarChrome ? .system(size: 11) : .callout)
                    .foregroundStyle(usesMenuBarChrome ? DS.Colors.textTertiary : Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            TomLensPreflightSection(
                companionManager: companionManager,
                tomRelayCoordinator: tomRelayCoordinator,
                usesMenuBarChrome: usesMenuBarChrome
            )
            if companionManager.tomLensMode == .note {
                noteComposer
            }
            drawDetail
            WindowInkColorControls(inkModel: companionManager.windowInkModel, usesMenuBarChrome: usesMenuBarChrome) {
                companionManager.clearWindowInk()
            }
            if let deliveryStatus = TomLensModePresentation.visibleDeliveryStatus(
                message: tomRelayCoordinator.deliveryStatusMessage,
                mode: companionManager.tomLensMode
            ) {
                Text(deliveryStatus)
                    .font(usesMenuBarChrome ? .system(size: 11, weight: .medium) : .callout)
                    .foregroundStyle(Color.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var noteComposer: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Note")
                .font(usesMenuBarChrome ? .system(size: 12, weight: .semibold) : .headline)
                .foregroundStyle(usesMenuBarChrome ? DS.Colors.textSecondary : Color.primary)
            TextField(TomLensModePresentation.noteFieldPrompt, text: $typedNoteDraft)
                .textFieldStyle(.roundedBorder)
            Text(TomLensModePresentation.emptyNoteAcknowledgement)
                .font(usesMenuBarChrome ? .system(size: 11) : .callout)
                .foregroundStyle(usesMenuBarChrome ? DS.Colors.textTertiary : Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(TomLensModePresentation.noteButtonTitle) {
                let typedNote = typedNoteDraft
                typedNoteDraft = ""
                companionManager.sendTypedNoteToTom(text: typedNote)
            }
            .pointerCursor()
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

/// The same four setup rows in the status window and the menu bar.
private struct TomLensPreflightSection: View {
    @ObservedObject var companionManager: CompanionManager
    @ObservedObject var tomRelayCoordinator: TomRelayCoordinator
    @ObservedObject private var chatGPTSignInService = ChatGPTSignInService.shared
    var usesMenuBarChrome: Bool
    /// Set opens the secure entry under this list. The stored address is not copied into it.
    @State private var isShowingTomHookupEntry = false

    var body: some View {
        VStack(alignment: .leading, spacing: usesMenuBarChrome ? 4 : 6) {
            Text("Setup")
                .font(usesMenuBarChrome ? .system(size: 12, weight: .semibold) : .headline)
                .foregroundStyle(usesMenuBarChrome ? DS.Colors.textSecondary : Color.primary)
            ForEach(rows) { row in
                preflightRow(row)
            }
            if isShowingTomHookupEntry {
                TomHookupSecureEntry(
                    tomRelayCoordinator: tomRelayCoordinator,
                    usesMenuBarChrome: usesMenuBarChrome
                )
            }
        }
    }

    private var rows: [TomLensPreflightRow] {
        let watchingLabel = TomLensStatusPresentation.watchingLabel(
            applicationName: companionManager.pickedTradingWindow?.applicationName,
            windowTitle: companionManager.pickedTradingWindow?.windowTitle
        )
        return TomLensPreflight.rows(
            mode: companionManager.tomLensMode,
            windowIsPicked: companionManager.pickedTradingWindow != nil,
            watchingLabel: watchingLabel,
            chatGPTIsSignedIn: chatGPTSignInService.isSignedIn,
            screenContentIsGranted: companionManager.hasScreenContentPermission,
            tomHookupIsSet: TomLensPreflight.tomHookupIsSet(
                hasDestination: TomNetworkAllowlist.normalizedWebhookURL(tomRelayCoordinator.webhookURLString) != nil,
                hasKey: tomRelayCoordinator.webhookKeyIsStored
            )
        )
    }

    private func preflightRow(_ row: TomLensPreflightRow) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(row.title)
                    .font(usesMenuBarChrome ? .system(size: 12, weight: .medium) : .callout)
                    .foregroundStyle(usesMenuBarChrome ? DS.Colors.textSecondary : Color.primary)
                Spacer(minLength: 8)
                Text(row.detail)
                    .font(usesMenuBarChrome ? .system(size: 11, weight: .medium) : .callout)
                    .foregroundStyle(detailColor(blocksCurrentMode: row.blocksCurrentMode))
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                if let action = row.action {
                    Button(buttonTitle(for: action)) {
                        perform(action)
                    }
                    .font(usesMenuBarChrome ? .system(size: 11, weight: .semibold) : .callout)
                    .pointerCursor()
                }
            }
            if !row.scope.isEmpty {
                Text(row.scope)
                    .font(usesMenuBarChrome ? .system(size: 10) : .caption)
                    .foregroundStyle(usesMenuBarChrome ? DS.Colors.textTertiary : Color.secondary)
            }
        }
    }

    private func detailColor(blocksCurrentMode: Bool) -> Color {
        if blocksCurrentMode { return Color.orange }
        return usesMenuBarChrome ? DS.Colors.textPrimary : Color.primary
    }

    private func buttonTitle(for action: TomLensPreflightAction) -> String {
        if action == .signInToChatGPT && chatGPTSignInService.isSigningIn {
            return "Waiting for browser…"
        }
        return action.title
    }

    private func perform(_ action: TomLensPreflightAction) {
        switch action {
        case .grantScreenContent:
            companionManager.requestScreenContentPermission()
        case .setTomHookup:
            isShowingTomHookupEntry = true
        case .signInToChatGPT:
            if chatGPTSignInService.isSigningIn {
                chatGPTSignInService.cancelSignIn()
            } else {
                chatGPTSignInService.signIn()
            }
        }
    }
}

/// Address and sender key for the Tom hookup. The address draft starts empty
/// and is cleared after save, so the stored address is never shown.
private struct TomHookupSecureEntry: View {
    @ObservedObject var tomRelayCoordinator: TomRelayCoordinator
    var usesMenuBarChrome: Bool
    @State private var addressDraft = ""
    @State private var senderKeyDraft = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SecureField("Address", text: $addressDraft)
                .textFieldStyle(.roundedBorder)
                .privacySensitive()
            SecureField("Sender key", text: $senderKeyDraft)
                .textFieldStyle(.roundedBorder)
                .privacySensitive()
            Text(caption)
                .font(usesMenuBarChrome ? .system(size: 11) : .caption)
                .foregroundStyle(usesMenuBarChrome ? DS.Colors.textTertiary : Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(tomRelayCoordinator.webhookKeyIsStored
                 ? TomRelayStatusPresentation.webhookKeyCaptionStored
                 : TomRelayStatusPresentation.webhookKeyCaptionEmpty)
                .font(usesMenuBarChrome ? .system(size: 11) : .caption)
                .foregroundStyle(usesMenuBarChrome ? DS.Colors.textTertiary : Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Save") {
                    save()
                }
                .disabled(!canSave)
                .pointerCursor(isEnabled: canSave)
                Button("Remove key") {
                    tomRelayCoordinator.removeWebhookKey()
                    senderKeyDraft = ""
                }
                .disabled(!tomRelayCoordinator.webhookKeyIsStored)
                .pointerCursor(isEnabled: tomRelayCoordinator.webhookKeyIsStored)
                Button("Clear address") {
                    tomRelayCoordinator.webhookURLString = ""
                    addressDraft = ""
                }
                .disabled(!addressIsStored)
                .pointerCursor(isEnabled: addressIsStored)
            }
        }
    }

    private var addressIsStored: Bool {
        TomNetworkAllowlist.normalizedWebhookURL(tomRelayCoordinator.webhookURLString) != nil
    }

    private var caption: String {
        if addressIsStored && tomRelayCoordinator.webhookKeyIsStored {
            return "Saved. The address is not shown. The key stays in the Keychain."
        }
        return "Paste the address and the sender key. After you save, the address is not shown. The key stays in the Keychain."
    }

    private var canSave: Bool {
        !addressDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !senderKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func save() {
        let trimmedAddress = addressDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedAddress.isEmpty {
            tomRelayCoordinator.webhookURLString = trimmedAddress
        }
        let trimmedKey = senderKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedKey.isEmpty {
            tomRelayCoordinator.saveWebhookKey(trimmedKey)
        }
        addressDraft = ""
        senderKeyDraft = ""
    }
}
