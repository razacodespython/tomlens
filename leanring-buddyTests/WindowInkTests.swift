//
//  WindowInkTests.swift
//  leanring-buddyTests
//

import Foundation
import Testing
@testable import TomLens

struct WindowInkTests {

    @Test func unitSampleClampsToTheWindow() {
        let canvas = CGSize(width: 200, height: 100)
        let inside = WindowInkGeometry.unitSample(localPoint: CGPoint(x: 50, y: 25), canvasSize: canvas)
        #expect(inside == WindowInkSample(unitX: 0.25, unitY: 0.25))
        let outside = WindowInkGeometry.unitSample(localPoint: CGPoint(x: -10, y: 400), canvasSize: canvas)
        #expect(outside == WindowInkSample(unitX: 0, unitY: 1))
        #expect(WindowInkGeometry.unitSample(localPoint: .zero, canvasSize: .zero) == nil)
    }

    @Test func unitPointUsesATopLeftOrigin() {
        let sample = WindowInkSample(unitX: 0.5, unitY: 0.25)
        let point = WindowInkGeometry.unitPoint(sample, in: CGSize(width: 200, height: 80))
        #expect(point.x == 100)
        #expect(point.y == 20)
    }

    @Test func penWidthScalesFromWindowPointsToScreenshotPixels() {
        let width = WindowInkGeometry.lineWidthInPixels(windowWidthInPoints: 100, imageWidthInPixels: 250)
        #expect(width == WindowInkGeometry.penWidthInPoints * 2.5)
        #expect(WindowInkGeometry.lineWidthInPixels(windowWidthInPoints: 0, imageWidthInPixels: 250) == WindowInkGeometry.penWidthInPoints)
    }

    @Test func strokeBuilderDropsSamplesThatBarelyMoved() {
        let first = WindowInkSample(unitX: 0.1, unitY: 0.1)
        let tiny = WindowInkSample(unitX: 0.101, unitY: 0.1)
        let far = WindowInkSample(unitX: 0.2, unitY: 0.1)
        let afterTiny = WindowInkStrokeBuilder.appending(sample: tiny, to: [first])
        #expect(afterTiny == [first])
        let afterFar = WindowInkStrokeBuilder.appending(sample: far, to: afterTiny)
        #expect(afterFar == [first, far])
    }

    @Test func twoPenColorsStayDistinct() {
        #expect(WindowInkColor.choices.count == 2)
        #expect(WindowInkColor.choices.map(\.name) == ["Amber", "Blue"])
        #expect(WindowInkColor.amber != WindowInkColor.blue)
    }
}
