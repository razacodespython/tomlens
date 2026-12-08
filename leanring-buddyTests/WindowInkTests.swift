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

    @Test func drawOffReleasesThePointerAndTheSwitchKeepsItOff() {
        #expect(WindowInkOverlayPolicy.isClickThrough(isDrawEnabled: false))
        #expect(!WindowInkOverlayPolicy.isClickThrough(isDrawEnabled: true))
        #expect(!WindowInkOverlayPolicy.drawEnabled(afterSwitchOn: false, currentDrawEnabled: true))
        #expect(!WindowInkOverlayPolicy.drawEnabled(afterSwitchOn: false, currentDrawEnabled: false))
        #expect(WindowInkOverlayPolicy.drawEnabled(afterSwitchOn: true, currentDrawEnabled: true))
        #expect(!WindowInkOverlayPolicy.drawEnabled(afterSwitchOn: true, currentDrawEnabled: false))
    }

    @Test func tomLensWindowsStayAboveTheInk() {
        #expect(TomLensWindowLevelPolicy.menuBarPanel > TomLensWindowLevelPolicy.statusWindow)
        #expect(TomLensWindowLevelPolicy.statusWindow > TomLensWindowLevelPolicy.inkOverlay)
        #expect(TomLensWindowLevelPolicy.interfaceStaysAboveInk(interfaceLevel: TomLensWindowLevelPolicy.menuBarPanel))
        #expect(TomLensWindowLevelPolicy.interfaceStaysAboveInk(interfaceLevel: TomLensWindowLevelPolicy.statusWindow))
        #expect(!TomLensWindowLevelPolicy.interfaceStaysAboveInk(interfaceLevel: TomLensWindowLevelPolicy.inkOverlay))
    }

    @Test func canvasPublishesAreCappedUntilThePenLifts() {
        #expect(!WindowInkRedrawPolicy.shouldPublishCanvas(secondsSinceLastPublish: 0.01, strokeJustEnded: false))
        #expect(WindowInkRedrawPolicy.shouldPublishCanvas(secondsSinceLastPublish: 0.01, strokeJustEnded: true))
        #expect(WindowInkRedrawPolicy.shouldPublishCanvas(secondsSinceLastPublish: 1, strokeJustEnded: false))
        #expect(WindowInkRedrawPolicy.minimumSecondsBetweenCanvasPublishes >= (1.0 / 30.0) - 0.000_1)
    }

    @Test func crosshairIsSetOnce() {
        #expect(WindowInkCursorPolicy.shouldChangeCursor(alreadyInstalled: false, shouldShowCrosshair: true))
        #expect(!WindowInkCursorPolicy.shouldChangeCursor(alreadyInstalled: true, shouldShowCrosshair: true))
        #expect(WindowInkCursorPolicy.shouldChangeCursor(alreadyInstalled: true, shouldShowCrosshair: false))
        #expect(!WindowInkCursorPolicy.shouldChangeCursor(alreadyInstalled: false, shouldShowCrosshair: false))
    }

    @Test func frameFollowSkipsCaptureDuringAStrokeAndOrdersFrontOnce() {
        #expect(!WindowInkFrameFollowPolicy.shouldQueryWindowFrame(isStrokeOpen: true))
        #expect(WindowInkFrameFollowPolicy.shouldQueryWindowFrame(isStrokeOpen: false))
        #expect(WindowInkFrameFollowPolicy.pollIntervalSeconds(isStrokeOpen: true) == WindowInkFrameFollowPolicy.whileStrokeOpenIntervalSeconds)
        #expect(WindowInkFrameFollowPolicy.idleIntervalSeconds >= 1)
        #expect(WindowInkFrameFollowPolicy.shouldOrderFront(hasOrderedFrontSinceShow: false))
        #expect(!WindowInkFrameFollowPolicy.shouldOrderFront(hasOrderedFrontSinceShow: true))
        let frame = CGRect(x: 10, y: 20, width: 300, height: 200)
        let nudged = CGRect(x: 10.2, y: 20, width: 300, height: 200)
        let moved = CGRect(x: 12, y: 20, width: 300, height: 200)
        #expect(!WindowInkFrameFollowPolicy.shouldMovePanel(currentFrame: frame, liveFrame: nudged))
        #expect(WindowInkFrameFollowPolicy.shouldMovePanel(currentFrame: frame, liveFrame: moved))
        #expect(WindowInkFrameFollowPolicy.shouldMovePanel(currentFrame: nil, liveFrame: frame))
    }

    @Test func escapeShortcutsArePressOnlyAndDoNotUseThePushToTalkKey() {
        #expect(TomLensEscapeShortcuts.action(forHotKeyIdentifier: TomLensEscapeShortcuts.turnDrawOffHotKeyIdentifier, eventIsPress: true) == .turnDrawOff)
        #expect(TomLensEscapeShortcuts.action(forHotKeyIdentifier: TomLensEscapeShortcuts.openStatusHotKeyIdentifier, eventIsPress: true) == .openStatusWindow)
        #expect(TomLensEscapeShortcuts.action(forHotKeyIdentifier: TomLensEscapeShortcuts.quitHotKeyIdentifier, eventIsPress: true) == .quitTomLens)
        #expect(TomLensEscapeShortcuts.action(forHotKeyIdentifier: TomLensEscapeShortcuts.quitHotKeyIdentifier, eventIsPress: false) == nil)
        #expect(TomLensEscapeShortcuts.action(forHotKeyIdentifier: 1, eventIsPress: true) == nil)
        #expect(TomLensEscapeShortcuts.turnDrawOffVirtualKeyCode != BuddyPushToTalkShortcut.carbonVirtualKeyCode)
        #expect(TomLensEscapeShortcuts.openStatusVirtualKeyCode != BuddyPushToTalkShortcut.carbonVirtualKeyCode)
        #expect(TomLensEscapeShortcuts.quitVirtualKeyCode != BuddyPushToTalkShortcut.carbonVirtualKeyCode)
        #expect(TomLensEscapeShortcuts.carbonModifierFlags == BuddyPushToTalkShortcut.carbonModifierFlags)
        #expect(TomLensEscapeShortcuts.turnDrawOffLabel == "Control+Option+Escape")
        #expect(TomLensEscapeShortcuts.openStatusLabel == "Control+Option+O")
        #expect(TomLensEscapeShortcuts.quitLabel == "Control+Option+Q")
    }

    @Test func twoPenColorsStayDistinct() {
        #expect(WindowInkColor.choices.count == 2)
        #expect(WindowInkColor.choices.map(\.name) == ["Amber", "Blue"])
        #expect(WindowInkColor.amber != WindowInkColor.blue)
    }
}
