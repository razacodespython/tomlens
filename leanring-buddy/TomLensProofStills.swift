//
//  TomLensProofStills.swift
//  leanring-buddy
//
//  Off unless TOMLENS_PROOF_STILLS=1. Used by macOS CI to photograph the
//  real status window, menu-bar panel, and ink overlay. It does not run
//  for a normal launch, and it does not click, type, or warp the cursor.
//

import AppKit
import CoreGraphics
import Foundation
import QuartzCore

enum TomLensProofStills {
    private static let environmentFlag = "TOMLENS_PROOF_STILLS"

    static func chartFrame() -> CGRect? {
        guard ProcessInfo.processInfo.environment[environmentFlag] == "1" else { return nil }
        let path = ProcessInfo.processInfo.environment["TOMLENS_PROOF_CHART_FRAME"] ?? "/tmp/tomlens-proof-chart-frame"
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
        let parts = text.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        guard parts.count == 4, parts[2] > 20, parts[3] > 20 else { return nil }
        return CGRect(x: parts[0], y: parts[1], width: parts[2], height: parts[3])
    }

    static func start(companionManager: CompanionManager) {
        guard ProcessInfo.processInfo.environment[environmentFlag] == "1" else { return }
        Task { @MainActor in
            await run(companionManager: companionManager)
        }
    }

    private static func run(companionManager: CompanionManager) async {
        let directory = proofDirectory()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        await checkpoint("01-tutor-status", directory: directory)
        companionManager.setTomLensSwitchedOn(true)
        let pickResult = await pickChartWindow(companionManager)
        try? pickResult.write(to: directory.appendingPathComponent("pick-result.txt"), atomically: true, encoding: .utf8)
        parkStatusWindowBesideChart()
        companionManager.setTomLensMode(.basic)
        companionManager.sendWindowToTomForProof()
        await waitUntilSendSettles(companionManager)
        recordDeliveryMessage(companionManager, named: "02-basic-send", directory: directory)
        await checkpoint("02-basic-send", directory: directory)
        companionManager.setTomLensMode(.note)
        companionManager.sendTypedNoteToTom(text: "Watch the open.")
        await waitUntilSendSettles(companionManager)
        recordDeliveryMessage(companionManager, named: "03-note-send", directory: directory)
        await checkpoint("03-note-send", directory: directory)
        companionManager.setTomLensMode(.tutor)
        try? await Task.sleep(nanoseconds: 600_000_000)
        recordDeliveryMessage(companionManager, named: "04-tutor", directory: directory)
        await checkpoint("04-tutor", directory: directory)
        addVisibleChartStrokes(companionManager)
        companionManager.setDrawEnabled(true)
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        recordPointer(companionManager, named: "05-draw", directory: directory)
        NotificationCenter.default.post(name: .clickyDismissPanel, object: nil)
        NSApp.windows.first { $0.identifier?.rawValue == "TomLensMenuBarPanel" }?.orderOut(nil)
        parkStatusWindowBesideChart()
        await checkpoint("05-draw", directory: directory, ordersMenuFront: false)
        // Draw off is click-through. The marks stay; Clear is not called.
        companionManager.setDrawEnabled(false)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        NotificationCenter.default.post(name: .clickyDismissPanel, object: nil)
        NSApp.windows.first { $0.identifier?.rawValue == "TomLensMenuBarPanel" }?.orderOut(nil)
        parkStatusWindowBesideChart()
        recordPointer(companionManager, named: "06-draw-off", directory: directory)
        await checkpoint("06-draw-off", directory: directory, ordersMenuFront: false)
        parkStatusWindowBesideChart()
        recordPointer(companionManager, named: "07-shortcuts", directory: directory)
        await checkpoint("07-shortcuts", directory: directory, ordersMenuFront: true)
        try? "done".write(to: directory.appendingPathComponent("done.txt"), atomically: true, encoding: .utf8)
    }

    /// Lists shareable windows and picks the Chart helper when Screen Recording allows it.
    /// Returns a one-line result the CI log can keep. Does not grant permission itself.
    private static func pickChartWindow(_ companionManager: CompanionManager) async -> String {
        for _ in 0..<24 {
            companionManager.refreshPickableTradingWindows()
            try? await Task.sleep(nanoseconds: 250_000_000)
            let listedWindows = companionManager.pickableTradingWindows
            if let chart = listedWindows.first(where: { candidate in
                candidate.windowTitle == "Chart" || candidate.applicationName.localizedCaseInsensitiveContains("Chart")
            }) {
                companionManager.pickTradingWindow(chart)
                let watching = TomLensStatusPresentation.watchingLabel(
                    applicationName: companionManager.pickedTradingWindow?.applicationName,
                    windowTitle: companionManager.pickedTradingWindow?.windowTitle
                )
                return "picked \(watching)"
            }
        }
        let listed = companionManager.pickableTradingWindows.map(\.menuLabel).joined(separator: " | ")
        return "not-picked screenRecording=\(companionManager.hasScreenRecordingPermission) listed=\(listed)"
    }

    /// clickThrough is the overlay's ignores-mouse flag. Draw on is false.
    /// Draw off is true, and the stroke count stays so the marks are still there.
    private static func recordPointer(_ companionManager: CompanionManager, named name: String, directory: URL) {
        let inkWindow = NSApp.windows.first { $0.identifier?.rawValue == "TomLensInkOverlay" }
        let clickThrough = inkWindow?.ignoresMouseEvents ?? true
        let line = "clickThrough=\(clickThrough) drawEnabled=\(companionManager.isDrawEnabled) strokes=\(companionManager.windowInkModel.strokes.count)"
        try? line.write(to: directory.appendingPathComponent("\(name)-pointer.txt"), atomically: true, encoding: .utf8)
    }

    private static func recordDeliveryMessage(_ companionManager: CompanionManager, named name: String, directory: URL) {
        let message = companionManager.tomRelayCoordinator.deliveryStatusMessage
        try? message.write(to: directory.appendingPathComponent("\(name)-message.txt"), atomically: true, encoding: .utf8)
    }

    private static func waitUntilSendSettles(_ companionManager: CompanionManager) async {
        for _ in 0..<20 {
            let message = companionManager.tomRelayCoordinator.deliveryStatusMessage
            if !message.isEmpty && message != TomLensModePresentation.sendingWindowMessage {
                return
            }
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
    }

    /// Long amber and blue marks in the chart content, below the title bar.
    private static func addVisibleChartStrokes(_ companionManager: CompanionManager) {
        let bands: [(WindowInkColor, Double, Double)] = [
            (.amber, 0.70, 0.30),
            (.amber, 0.74, 0.34),
            (.blue, 0.52, 0.52),
            (.blue, 0.56, 0.56),
        ]
        for (color, startY, endY) in bands {
            companionManager.windowInkModel.selectedColor = color
            companionManager.windowInkModel.beginStroke(at: WindowInkSample(unitX: 0.12, unitY: startY))
            companionManager.windowInkModel.extendStroke(at: WindowInkSample(unitX: 0.50, unitY: (startY + endY) / 2))
            companionManager.windowInkModel.extendStroke(at: WindowInkSample(unitX: 0.88, unitY: endY))
            companionManager.windowInkModel.endStroke()
        }
    }

    /// Keeps the status window off the Chart window so the title bar and ink stay in the desktop shot.
    private static func parkStatusWindowBesideChart() {
        guard let statusWindow = NSApp.windows.first(where: { $0.title == "TomLens" }) else { return }
        let screen = NSScreen.main?.visibleFrame ?? statusWindow.screen?.visibleFrame ?? statusWindow.frame
        let chart = chartFrame() ?? CGRect(x: screen.minX + 16, y: screen.minY + 20, width: 520, height: 430)
        let gap: CGFloat = 12
        let availableWidth = screen.maxX - chart.maxX - gap - 8
        let width = min(440, max(280, availableWidth))
        let height = min(840, max(320, screen.height - 16))
        let originX = min(chart.maxX + gap, screen.maxX - width - 4)
        let originY = screen.minY + 8
        statusWindow.setFrame(CGRect(x: originX, y: originY, width: width, height: height), display: true)
    }

    /// Writes the real windows, then waits until the CI script has photographed the screen.
    private static func checkpoint(_ name: String, directory: URL, ordersMenuFront: Bool = true) async {
        NSApp.activate(ignoringOtherApps: true)
        write(named: name, to: directory, ordersMenuFront: ordersMenuFront)
        // The menu png is already saved. Keep it off the desktop shot so it
        // does not cover the status window or the chart.
        if ordersMenuFront {
            NSApp.windows.first { $0.identifier?.rawValue == "TomLensMenuBarPanel" }?.orderOut(nil)
        }
        let stepURL = directory.appendingPathComponent("step.txt")
        let ackURL = directory.appendingPathComponent("ack.txt")
        try? name.write(to: stepURL, atomically: true, encoding: .utf8)
        for _ in 0..<80 {
            let acknowledgement = (try? String(contentsOf: ackURL, encoding: .utf8))?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if acknowledgement == name { return }
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
    }

    private static func proofDirectory() -> URL {
        let path = ProcessInfo.processInfo.environment["TOMLENS_PROOF_DIR"] ?? "/tmp/tomlens-proofs"
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    private static func write(named name: String, to directory: URL, ordersMenuFront: Bool) {
        let windows = NSApp.windows
        write(windows.first { $0.title == "TomLens" }, named: "\(name)-status", to: directory)
        if ordersMenuFront {
            write(windows.first { $0.identifier?.rawValue == "TomLensMenuBarPanel" }, named: "\(name)-menu", to: directory)
        }
        write(windows.first { $0.identifier?.rawValue == "TomLensInkOverlay" }, named: "\(name)-overlay", to: directory)
    }

    private static func write(_ window: NSWindow?, named name: String, to directory: URL) {
        guard let window, let view = window.contentView else { return }
        if window.identifier?.rawValue == "TomLensMenuBarPanel" {
            let fittingSize = view.fittingSize
            if fittingSize.width > 40, fittingSize.height > 40 {
                // Size the hosting view for the render. Leave the panel's
                // on-screen frame alone so the desktop shot stays readable.
                view.frame = NSRect(origin: .zero, size: fittingSize)
            }
        }
        window.orderFrontRegardless()
        window.displayIfNeeded()
        view.layoutSubtreeIfNeeded()
        let bounds = view.bounds
        guard bounds.width > 2, bounds.height > 2 else { return }
        let scale = max(window.backingScaleFactor, 1)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(bounds.width * scale),
            pixelsHigh: Int(bounds.height * scale),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return }
        rep.size = bounds.size
        if let graphicsContext = NSGraphicsContext(bitmapImageRep: rep), let layer = view.layer ?? view.superview?.layer {
            graphicsContext.cgContext.scaleBy(x: scale, y: scale)
            layer.render(in: graphicsContext.cgContext)
        } else {
            view.cacheDisplay(in: bounds, to: rep)
        }
        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: directory.appendingPathComponent("\(name).png"))
    }
}
