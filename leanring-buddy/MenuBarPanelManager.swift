//
//  MenuBarPanelManager.swift
//  leanring-buddy
//
//  Manages the NSStatusItem (menu bar icon) and a custom borderless NSPanel
//  that drops down below it when clicked. The panel hosts a SwiftUI view
//  (CompanionPanelView) via NSHostingView. Uses the same NSPanel pattern as
//  FloatingSessionButton and GlobalPushToTalkOverlay for consistency.
//
//  The panel is non-activating so it does not steal focus from the user's
//  current app, and auto-dismisses when the user clicks outside.
//

import AppKit
import Combine
import CoreGraphics
import Dispatch
import Foundation
import SwiftUI

extension Notification.Name {
    static let clickyDismissPanel = Notification.Name("clickyDismissPanel")
}

/// Custom NSPanel subclass that can become the key window even with
/// .nonactivatingPanel style, allowing text fields to receive focus.
private class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor
final class MenuBarPanelManager: NSObject {
    private var statusItem: NSStatusItem?
    private var panel: NSPanel?
    private var clickOutsideMonitor: Any?
    private var dismissPanelObserver: NSObjectProtocol?
    private var onOffSwitchCancellable: AnyCancellable?

    private let companionManager: CompanionManager
    private let panelWidth: CGFloat = 320
    private let panelHeight: CGFloat = 380

    init(companionManager: CompanionManager) {
        self.companionManager = companionManager
        super.init()
        createStatusItem()

        // Keep the menu bar icon in sync with the on/off switch so its state
        // is always visible: filled face = on, outlined face = off.
        onOffSwitchCancellable = companionManager.$isTomLensSwitchedOn
            .combineLatest(companionManager.$tomLensMode)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isTomLensSwitchedOn, _ in
                self?.updateStatusItemIcon(isTomLensSwitchedOn: isTomLensSwitchedOn)
                // SwiftUI applies the new mode on the next turn. Resize after that
                // so the Note field is not clipped by the previous panel height.
                DispatchQueue.main.async {
                    self?.positionPanelBelowStatusItem()
                }
            }

        dismissPanelObserver = NotificationCenter.default.addObserver(
            forName: .clickyDismissPanel,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.hidePanel()
        }
    }

    deinit {
        if let monitor = clickOutsideMonitor {
            NSEvent.removeMonitor(monitor)
        }
        if let observer = dismissPanelObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    // MARK: - Status Item

    private func createStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        guard let button = statusItem?.button else { return }

        button.action = #selector(statusItemClicked)
        button.target = self
    }

    private func updateStatusItemIcon(isTomLensSwitchedOn: Bool) {
        guard let button = statusItem?.button else { return }
        button.image = makeTomLensMenuBarIcon(isTomLensSwitchedOn: isTomLensSwitchedOn)
        button.image?.isTemplate = true
        // Dims the icon while the button stays clickable, so off is obvious.
        button.appearsDisabled = !isTomLensSwitchedOn
        button.toolTip = isTomLensSwitchedOn
            ? "TomLens is on. \(TomLensStatusPresentation.hotkeyStatus(registrationFailureMessage: nil, mode: companionManager.tomLensMode))"
            : "TomLens is off. \(TomLensStatusPresentation.switchedOffHint)"
    }

    /// Template image of Tom's face. Filled when on, outlined with a slash
    /// when off, so the menu bar shows which state the hotkey is in.
    private func makeTomLensMenuBarIcon(isTomLensSwitchedOn: Bool) -> NSImage {
        let iconSize: CGFloat = 18
        let image = NSImage(size: NSSize(width: iconSize, height: iconSize), flipped: false) { rect in
            let diameter = min(rect.width, rect.height) * 0.86
            let faceRect = NSRect(
                x: rect.midX - diameter / 2,
                y: rect.midY - diameter / 2,
                width: diameter,
                height: diameter
            )
            let face = NSBezierPath(ovalIn: faceRect)
            NSColor.black.set()
            if isTomLensSwitchedOn {
                face.fill()
                Self.drawMenuBarEyes(in: faceRect, knockedOut: true)
            } else {
                face.lineWidth = 1.4
                face.stroke()
                Self.drawMenuBarEyes(in: faceRect, knockedOut: false)
                let slash = NSBezierPath()
                slash.move(to: CGPoint(x: rect.minX + 2, y: rect.minY + 2))
                slash.line(to: CGPoint(x: rect.maxX - 2, y: rect.maxY - 2))
                slash.lineWidth = 1.4
                slash.stroke()
            }
            return true
        }
        return image
    }

    /// Two vertical pills, slightly below the face center. Knocked-out eyes
    /// read correctly in a menu-bar template image.
    private static func drawMenuBarEyes(in faceRect: NSRect, knockedOut: Bool) {
        let eyeWidth = faceRect.width * CGFloat(TomFaceGeometry.eyeWidthFraction)
        let eyeHeight = faceRect.height * CGFloat(TomFaceGeometry.eyeHeightFraction)
        let eyeY = faceRect.midY - eyeHeight / 2 - faceRect.height * CGFloat(TomFaceGeometry.eyeCenterYFraction)
        let spacing = faceRect.width * CGFloat(TomFaceGeometry.eyeSpacingFraction)
        let leftX = faceRect.midX - spacing / 2 - eyeWidth
        let rightX = faceRect.midX + spacing / 2
        for eyeX in [leftX, rightX] {
            let eye = NSBezierPath(roundedRect: NSRect(x: eyeX, y: eyeY, width: eyeWidth, height: eyeHeight), xRadius: eyeWidth / 2, yRadius: eyeWidth / 2)
            if knockedOut {
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current?.compositingOperation = .destinationOut
                NSColor.black.setFill()
                eye.fill()
                NSGraphicsContext.restoreGraphicsState()
            } else {
                NSColor.black.setFill()
                eye.fill()
            }
        }
    }

    /// Opens the panel automatically on app launch so the user sees
    /// permissions and the start button right away.
    func showPanelOnLaunch() {
        // Small delay so the status item has time to appear in the menu bar
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.showPanel()
        }
    }

    @objc private func statusItemClicked() {
        if let panel, panel.isVisible {
            hidePanel()
        } else {
            showPanel()
        }
    }

    // MARK: - Panel Lifecycle

    private func showPanel() {
        if panel == nil {
            createPanel()
        }

        positionPanelBelowStatusItem()

        panel?.makeKeyAndOrderFront(nil)
        panel?.orderFrontRegardless()
        installClickOutsideMonitor()
    }

    private func hidePanel() {
        panel?.orderOut(nil)
        removeClickOutsideMonitor()
    }

    private func createPanel() {
        let companionPanelView = CompanionPanelView(companionManager: companionManager)
            .frame(width: panelWidth)

        let hostingView = NSHostingView(rootView: companionPanelView)
        hostingView.frame = NSRect(x: 0, y: 0, width: panelWidth, height: panelHeight)
        // Track the SwiftUI height so Note mode and the setup rows are not clipped.
        hostingView.sizingOptions = [.intrinsicContentSize]
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = .clear

        let menuBarPanel = KeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: panelWidth, height: panelHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        menuBarPanel.isFloatingPanel = true
        // Above the ink overlay, so Quit, Open, and the Draw switch stay clickable.
        menuBarPanel.level = NSWindow.Level(rawValue: TomLensWindowLevelPolicy.menuBarPanel)
        menuBarPanel.isOpaque = false
        menuBarPanel.backgroundColor = .clear
        menuBarPanel.hasShadow = false
        menuBarPanel.hidesOnDeactivate = false
        menuBarPanel.isExcludedFromWindowsMenu = true
        menuBarPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        menuBarPanel.identifier = NSUserInterfaceItemIdentifier("TomLensMenuBarPanel")
        menuBarPanel.isMovableByWindowBackground = false
        menuBarPanel.titleVisibility = .hidden
        menuBarPanel.titlebarAppearsTransparent = true

        menuBarPanel.contentView = hostingView
        panel = menuBarPanel
    }

    private func positionPanelBelowStatusItem() {
        guard let panel else { return }
        guard let buttonWindow = statusItem?.button?.window else { return }

        let statusItemFrame = buttonWindow.frame
        let gapBelowMenuBar: CGFloat = 4

        // Calculate the panel's content height from the hosting view's fitting size
        // so the panel snugly wraps the SwiftUI content instead of using a fixed height.
        let fittingSize = panel.contentView?.fittingSize ?? CGSize(width: panelWidth, height: panelHeight)
        let actualPanelHeight = fittingSize.height

        // Horizontally center the panel beneath the status item icon
        let panelOriginX = statusItemFrame.midX - (panelWidth / 2)
        let panelOriginY = statusItemFrame.minY - actualPanelHeight - gapBelowMenuBar

        panel.setFrame(
            NSRect(x: panelOriginX, y: panelOriginY, width: panelWidth, height: actualPanelHeight),
            display: true
        )
    }

    // MARK: - Click Outside Dismissal

    /// Installs a global event monitor that hides the panel when the user clicks
    /// anywhere outside it — the same transient dismissal behavior as NSPopover.
    /// Uses a short delay so that system permission dialogs (triggered by Grant
    /// buttons in the panel) don't immediately dismiss the panel when they appear.
    private func installClickOutsideMonitor() {
        removeClickOutsideMonitor()

        clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            guard let self, let panel = self.panel else { return }

            // Check if the click is inside the status item button — if so, the
            // statusItemClicked handler will toggle the panel, so don't also hide.
            let clickLocation = NSEvent.mouseLocation
            if panel.frame.contains(clickLocation) {
                return
            }

            // Delay dismissal slightly to avoid closing the panel when
            // a system permission dialog appears (e.g. microphone access).
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                guard panel.isVisible else { return }

                // If permissions aren't all granted yet, a system dialog
                // may have focus — don't dismiss during onboarding.
                if !self.companionManager.allPermissionsGranted && !NSApp.isActive {
                    return
                }

                self.hidePanel()
            }
        }
    }

    private func removeClickOutsideMonitor() {
        if let monitor = clickOutsideMonitor {
            NSEvent.removeMonitor(monitor)
            clickOutsideMonitor = nil
        }
    }
}
