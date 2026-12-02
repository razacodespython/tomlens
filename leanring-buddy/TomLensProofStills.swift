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
        companionManager.setTomLensMode(.basic)
        companionManager.sendWindowToTomForProof()
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        await checkpoint("02-basic-send", directory: directory)
        companionManager.setTomLensMode(.note)
        companionManager.sendTypedNoteToTom(text: "Watch the open.")
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        await checkpoint("03-note-send", directory: directory)
        companionManager.setTomLensMode(.tutor)
        try? await Task.sleep(nanoseconds: 600_000_000)
        await checkpoint("04-tutor", directory: directory)
        companionManager.windowInkModel.selectedColor = .amber
        companionManager.windowInkModel.beginStroke(at: WindowInkSample(unitX: 0.18, unitY: 0.62))
        companionManager.windowInkModel.extendStroke(at: WindowInkSample(unitX: 0.42, unitY: 0.40))
        companionManager.windowInkModel.extendStroke(at: WindowInkSample(unitX: 0.70, unitY: 0.28))
        companionManager.windowInkModel.endStroke()
        companionManager.windowInkModel.selectedColor = .blue
        companionManager.windowInkModel.beginStroke(at: WindowInkSample(unitX: 0.20, unitY: 0.74))
        companionManager.windowInkModel.extendStroke(at: WindowInkSample(unitX: 0.78, unitY: 0.74))
        companionManager.windowInkModel.endStroke()
        companionManager.setDrawEnabled(true)
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        await checkpoint("05-draw", directory: directory)
        try? "done".write(to: directory.appendingPathComponent("done.txt"), atomically: true, encoding: .utf8)
    }

    /// Writes the real windows, then waits until the CI script has photographed the screen.
    private static func checkpoint(_ name: String, directory: URL) async {
        NSApp.activate(ignoringOtherApps: true)
        write(named: name, to: directory)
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

    private static func write(named name: String, to directory: URL) {
        let windows = NSApp.windows
        write(windows.first { $0.title == "TomLens" }, named: "\(name)-status", to: directory)
        write(windows.first { $0.identifier?.rawValue == "TomLensMenuBarPanel" }, named: "\(name)-menu", to: directory)
        write(windows.first { $0.identifier?.rawValue == "TomLensInkOverlay" }, named: "\(name)-overlay", to: directory)
    }

    private static func write(_ window: NSWindow?, named name: String, to directory: URL) {
        guard let window, let view = window.contentView else { return }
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
