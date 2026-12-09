//
//  WindowInk.swift
//  leanring-buddy
//
//  Pen strokes Raza draws on the picked window. Coordinates are 0...1
//  across that window (top-left origin) so a screenshot can composite the
//  same ink the overlay shows. Nothing here posts a click or moves the cursor.
//

import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

nonisolated struct WindowInkColor: Equatable {
    var red: Double
    var green: Double
    var blue: Double
    var name: String

    static let amber = WindowInkColor(red: 1.0, green: 0.78, blue: 0.14, name: "Amber")
    static let blue = WindowInkColor(red: 0.20, green: 0.56, blue: 1.0, name: "Blue")
    static let choices = [WindowInkColor.amber, WindowInkColor.blue]
}

nonisolated struct WindowInkSample: Equatable {
    var unitX: Double
    var unitY: Double
}

nonisolated struct WindowInkStroke: Equatable {
    var color: WindowInkColor
    var samples: [WindowInkSample]
}

nonisolated enum WindowInkGeometry {
    /// Pen width in window points. Scaled into screenshot pixels at composite time.
    static let penWidthInPoints: CGFloat = 3

    static func unitSample(localPoint: CGPoint, canvasSize: CGSize) -> WindowInkSample? {
        guard canvasSize.width > 0, canvasSize.height > 0 else { return nil }
        let unitX = min(1, max(0, Double(localPoint.x / canvasSize.width)))
        let unitY = min(1, max(0, Double(localPoint.y / canvasSize.height)))
        return WindowInkSample(unitX: unitX, unitY: unitY)
    }

    /// Top-left origin, same as the overlay and the screenshot before a CGContext flip.
    static func unitPoint(_ sample: WindowInkSample, in size: CGSize) -> CGPoint {
        CGPoint(x: sample.unitX * size.width, y: sample.unitY * size.height)
    }

    static func lineWidthInPixels(windowWidthInPoints: CGFloat, imageWidthInPixels: CGFloat) -> CGFloat {
        guard windowWidthInPoints > 0, imageWidthInPixels > 0 else { return penWidthInPoints }
        return penWidthInPoints * imageWidthInPixels / windowWidthInPoints
    }
}

nonisolated enum WindowInkStrokeBuilder {
    /// Skip samples that barely moved so a slow drag does not store a point per event.
    static let minimumUnitStep = 0.004

    static func appending(sample: WindowInkSample, to samples: [WindowInkSample]) -> [WindowInkSample] {
        guard let lastSample = samples.last else { return [sample] }
        let deltaX = sample.unitX - lastSample.unitX
        let deltaY = sample.unitY - lastSample.unitY
        if (deltaX * deltaX + deltaY * deltaY) < minimumUnitStep * minimumUnitStep {
            return samples
        }
        return samples + [sample]
    }
}

nonisolated enum WindowInkOverlayPolicy {
    /// Draw off leaves the trading window usable. Draw on keeps the stroke
    /// in the overlay so it does not click through into the trade window.
    static func isClickThrough(isDrawEnabled: Bool) -> Bool {
        !isDrawEnabled
    }

    /// The visible on/off switch forces Draw off. Turning the switch back on
    /// must not recapture the pointer by itself.
    static func drawEnabled(afterSwitchOn isSwitchedOn: Bool, currentDrawEnabled: Bool) -> Bool {
        guard isSwitchedOn else { return false }
        return currentDrawEnabled
    }
}

/// TomLens windows that must stay clickable while the pen has the pointer.
/// Raw values match NSWindow.Level: ink is floating (above a normal trading
/// window), and the status window and menu bar sit above the ink.
nonisolated enum TomLensWindowLevelPolicy {
    static let inkOverlay = 3
    static let statusWindow = 4
    static let menuBarPanel = 5

    static func interfaceStaysAboveInk(interfaceLevel: Int, inkLevel: Int = inkOverlay) -> Bool {
        interfaceLevel > inkLevel
    }
}

nonisolated enum WindowInkRedrawPolicy {
    /// A drag must not rebuild the canvas on every pointer event.
    static let minimumSecondsBetweenCanvasPublishes = 1.0 / 30.0

    static func shouldPublishCanvas(secondsSinceLastPublish: TimeInterval, strokeJustEnded: Bool) -> Bool {
        if strokeJustEnded { return true }
        return secondsSinceLastPublish >= minimumSecondsBetweenCanvasPublishes
    }
}

nonisolated enum WindowInkCursorPolicy {
    /// The crosshair is set once when the pen turns on. Later moves must not
    /// set it again; that cursor churn is what made Draw feel stuck.
    static func shouldChangeCursor(alreadyInstalled: Bool, shouldShowCrosshair: Bool) -> Bool {
        alreadyInstalled != shouldShowCrosshair
    }
}

nonisolated enum WindowInkFrameFollowPolicy {
    /// The picked window is not dragged while a stroke owns the pointer.
    /// Polling ScreenCaptureKit, and ordering the panel front, on a tighter
    /// interval is what lagged the Mac.
    static let idleIntervalSeconds: TimeInterval = 1.5
    static let whileStrokeOpenIntervalSeconds: TimeInterval = 0.25

    static func shouldQueryWindowFrame(isStrokeOpen: Bool) -> Bool {
        !isStrokeOpen
    }

    static func pollIntervalSeconds(isStrokeOpen: Bool) -> TimeInterval {
        isStrokeOpen ? whileStrokeOpenIntervalSeconds : idleIntervalSeconds
    }

    static func shouldMovePanel(currentFrame: CGRect?, liveFrame: CGRect) -> Bool {
        guard let currentFrame else { return true }
        let originMoved = abs(currentFrame.origin.x - liveFrame.origin.x) >= 0.5
            || abs(currentFrame.origin.y - liveFrame.origin.y) >= 0.5
        let sizeChanged = abs(currentFrame.size.width - liveFrame.size.width) >= 0.5
            || abs(currentFrame.size.height - liveFrame.size.height) >= 0.5
        return originMoved || sizeChanged
    }

    /// One order-front when the panel is shown. Repeating it covers the menu.
    static func shouldOrderFront(hasOrderedFrontSinceShow: Bool) -> Bool {
        !hasOrderedFrontSinceShow
    }
}
