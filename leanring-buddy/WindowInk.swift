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
}
