//
//  PickedWindowInkOverlay.swift
//  leanring-buddy
//
//  Pen layer over the one picked window. Draw off is click-through so
//  Tradovate stays usable. Draw on accepts the mouse Raza is already
//  moving; this app does not click, type, or warp the cursor. The
//  model-hint overlay stays a separate click-through panel.
//

import AppKit
import Combine
import CoreGraphics
import ScreenCaptureKit
import SwiftUI

@MainActor
final class WindowInkModel: ObservableObject {
    /// Not published on every sample. The canvas hears objectWillChange at
    /// most 30 times a second, and again when the pen lifts.
    private(set) var strokes: [WindowInkStroke] = []
    @Published var selectedColor: WindowInkColor = .amber
    /// Mirrors the Draw toggle so the canvas, created once, hears later changes.
    @Published var isOverlayAcceptingPen = false
    private(set) var isStrokeOpen = false
    private var lastCanvasPublishTime: TimeInterval = 0

    var hasInk: Bool { !strokes.isEmpty }

    func beginStroke(at sample: WindowInkSample, now: TimeInterval = Date().timeIntervalSinceReferenceDate) {
        let hadInk = hasInk
        strokes.append(WindowInkStroke(color: selectedColor, samples: [sample]))
        isStrokeOpen = true
        publishCanvas(now: now, strokeJustEnded: true)
        if !hadInk {
            objectWillChange.send()
        }
    }

    func extendStroke(at sample: WindowInkSample, now: TimeInterval = Date().timeIntervalSinceReferenceDate) {
        guard isStrokeOpen, !strokes.isEmpty else {
            beginStroke(at: sample, now: now)
            return
        }
        var stroke = strokes[strokes.count - 1]
        let updatedSamples = WindowInkStrokeBuilder.appending(sample: sample, to: stroke.samples)
        guard updatedSamples.count != stroke.samples.count else { return }
        stroke.samples = updatedSamples
        strokes[strokes.count - 1] = stroke
        publishCanvas(now: now, strokeJustEnded: false)
    }

    func endStroke(now: TimeInterval = Date().timeIntervalSinceReferenceDate) {
        guard isStrokeOpen else { return }
        isStrokeOpen = false
        publishCanvas(now: now, strokeJustEnded: true)
    }

    func clear() {
        let hadInk = hasInk
        strokes = []
        isStrokeOpen = false
        publishCanvas(now: Date().timeIntervalSinceReferenceDate, strokeJustEnded: true)
        if hadInk {
            objectWillChange.send()
        }
    }

    private func publishCanvas(now: TimeInterval, strokeJustEnded: Bool) {
        let secondsSinceLastPublish = now - lastCanvasPublishTime
        guard WindowInkRedrawPolicy.shouldPublishCanvas(
            secondsSinceLastPublish: secondsSinceLastPublish,
            strokeJustEnded: strokeJustEnded
        ) else { return }
        lastCanvasPublishTime = now
        objectWillChange.send()
    }
}

@MainActor
final class PickedWindowInkOverlayController {
    private let inkModel: WindowInkModel
    private var overlayPanel: InkDrawingPanel?
    private var frameFollowTask: Task<Void, Never>?
    private var pickedSelection: PickedTradingWindowSelection?
    private var isDrawEnabled = false
    private var hasOrderedFrontSinceShow = false
    private var lastLiveFrame: CGRect?

    init(inkModel: WindowInkModel) {
        self.inkModel = inkModel
    }

    /// Shows ink while TomLens is on. An empty canvas with Draw off is hidden.
    func sync(isSwitchedOn: Bool, isDrawEnabled: Bool, pickedSelection: PickedTradingWindowSelection?) {
        self.isDrawEnabled = isDrawEnabled
        inkModel.isOverlayAcceptingPen = isDrawEnabled
        self.pickedSelection = pickedSelection
        let proofChartFrame = TomLensProofStills.chartFrame()
        let hasSomewhereToDraw = pickedSelection != nil || proofChartFrame != nil
        guard isSwitchedOn, hasSomewhereToDraw, isDrawEnabled || inkModel.hasInk else {
            hide()
            return
        }
        let panel = overlayPanel ?? makeOverlayPanel()
        overlayPanel = panel
        // Click-through while Draw is off, applied before the panel is ordered in.
        panel.acceptsKeyForDrawing = isDrawEnabled
        panel.ignoresMouseEvents = WindowInkOverlayPolicy.isClickThrough(isDrawEnabled: isDrawEnabled)
        if let immediateFrame = TomLensProofStills.chartFrame() ?? lastLiveFrame,
           WindowInkFrameFollowPolicy.shouldMovePanel(currentFrame: panel.frame, liveFrame: immediateFrame) {
            panel.setFrame(immediateFrame, display: true)
        }
        orderInkFrontIfNeeded(panel)
        if frameFollowTask == nil {
            startFollowing()
        }
    }

    /// Draw off and switch-off call this before any later teardown. The panel
    /// stops taking the pointer immediately. Marks stay until hide or clear.
    func releasePointer() {
        isDrawEnabled = false
        inkModel.isOverlayAcceptingPen = false
        inkModel.endStroke()
        guard let panel = overlayPanel else { return }
        panel.acceptsKeyForDrawing = false
        panel.ignoresMouseEvents = WindowInkOverlayPolicy.isClickThrough(isDrawEnabled: false)
        if panel.isKeyWindow {
            panel.resignKey()
        }
    }

    func hide() {
        frameFollowTask?.cancel()
        frameFollowTask = nil
        hasOrderedFrontSinceShow = false
        inkModel.isOverlayAcceptingPen = false
        inkModel.endStroke()
        overlayPanel?.acceptsKeyForDrawing = false
        overlayPanel?.ignoresMouseEvents = true
        if overlayPanel?.isKeyWindow == true {
            overlayPanel?.resignKey()
        }
        overlayPanel?.orderOut(nil)
    }

    private func orderInkFrontIfNeeded(_ panel: NSPanel) {
        guard WindowInkFrameFollowPolicy.shouldOrderFront(hasOrderedFrontSinceShow: hasOrderedFrontSinceShow) else { return }
        panel.orderFrontRegardless()
        hasOrderedFrontSinceShow = true
    }

    private func startFollowing() {
        frameFollowTask?.cancel()
        frameFollowTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                // A stroke owns the pointer, so the picked window cannot move.
                // Skip the ScreenCaptureKit listing until the pen lifts.
                if WindowInkFrameFollowPolicy.shouldQueryWindowFrame(isStrokeOpen: self.inkModel.isStrokeOpen) {
                    let liveFrame = await self.currentFrame()
                    guard !Task.isCancelled else { return }
                    guard let liveFrame else {
                        self.hide()
                        return
                    }
                    self.lastLiveFrame = liveFrame
                    self.overlayPanel?.ignoresMouseEvents = WindowInkOverlayPolicy.isClickThrough(isDrawEnabled: self.isDrawEnabled)
                    if let panel = self.overlayPanel,
                       WindowInkFrameFollowPolicy.shouldMovePanel(currentFrame: panel.frame, liveFrame: liveFrame) {
                        panel.setFrame(liveFrame, display: true)
                    }
                }
                let interval = WindowInkFrameFollowPolicy.pollIntervalSeconds(isStrokeOpen: self.inkModel.isStrokeOpen)
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            }
        }
    }

    private func currentFrame() async -> CGRect? {
        if let proofChartFrame = TomLensProofStills.chartFrame() {
            return proofChartFrame
        }
        return await Self.liveFrame(of: pickedSelection)
    }

    private static func liveFrame(of pickedSelection: PickedTradingWindowSelection?) async -> CGRect? {
        guard let pickedSelection,
              let liveWindows = try? await CompanionScreenCaptureUtility.shareableWindows(),
              let liveCandidate = TradingWindowCapturePolicy.resolvePickedWindow(pickedSelection, among: liveWindows.map(\.candidate)),
              let liveWindow = liveWindows.first(where: { $0.window.windowID == liveCandidate.windowID })?.window else {
            return nil
        }
        return CompanionScreenCaptureUtility.appKitFrame(fromScreenCaptureKitFrame: liveWindow.frame)
    }

    private func makeOverlayPanel() -> InkDrawingPanel {
        let panel = InkDrawingPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: TomLensWindowLevelPolicy.inkOverlay)
        // Readable by a desktop screenshot so the pen is visible on the chart.
        // The single-window capture still does not include this panel; ink is
        // composited onto that JPEG. The model-hint overlay stays excluded.
        panel.sharingType = .readOnly
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.identifier = NSUserInterfaceItemIdentifier("TomLensInkOverlay")
        panel.contentView = NSHostingView(rootView: PickedWindowInkCanvas(inkModel: inkModel))
        return panel
    }
}

/// Can become key only while Draw is on, so a drag draws. Draw off resigns
/// key. It never becomes main, so it does not take over the desktop.
private final class InkDrawingPanel: NSPanel {
    var acceptsKeyForDrawing = false
    override var canBecomeKey: Bool { acceptsKeyForDrawing }
    override var canBecomeMain: Bool { false }
}

private struct PickedWindowInkCanvas: View {
    @ObservedObject var inkModel: WindowInkModel
    @State private var crosshairInstalled = false

    var body: some View {
        GeometryReader { geometry in
            Canvas { context, canvasSize in
                for stroke in inkModel.strokes {
                    guard let firstSample = stroke.samples.first else { continue }
                    let strokeColor = color(stroke.color)
                    if stroke.samples.count == 1 {
                        let center = WindowInkGeometry.unitPoint(firstSample, in: canvasSize)
                        let dot = CGRect(x: center.x - 2, y: center.y - 2, width: 4, height: 4)
                        context.fill(Path(ellipseIn: dot), with: .color(strokeColor))
                        continue
                    }
                    var path = Path()
                    path.move(to: WindowInkGeometry.unitPoint(firstSample, in: canvasSize))
                    for sample in stroke.samples.dropFirst() {
                        path.addLine(to: WindowInkGeometry.unitPoint(sample, in: canvasSize))
                    }
                    context.stroke(
                        path,
                        with: .color(strokeColor),
                        style: StrokeStyle(lineWidth: WindowInkGeometry.penWidthInPoints, lineCap: .round, lineJoin: .round)
                    )
                }
            }
            .gesture(drawGesture(canvasSize: geometry.size))
            .onContinuousHover { phase in
                switch phase {
                case .active:
                    updateCursor(shouldShowCrosshair: inkModel.isOverlayAcceptingPen)
                case .ended:
                    updateCursor(shouldShowCrosshair: false)
                }
            }
            .onChange(of: inkModel.isOverlayAcceptingPen) { _, isAcceptingPen in
                if !isAcceptingPen {
                    updateCursor(shouldShowCrosshair: false)
                }
            }
        }
        .allowsHitTesting(inkModel.isOverlayAcceptingPen)
    }

    /// Sets the crosshair once. Repeating it on every move churns the cursor.
    private func updateCursor(shouldShowCrosshair: Bool) {
        guard WindowInkCursorPolicy.shouldChangeCursor(
            alreadyInstalled: crosshairInstalled,
            shouldShowCrosshair: shouldShowCrosshair
        ) else { return }
        crosshairInstalled = shouldShowCrosshair
        if shouldShowCrosshair {
            NSCursor.crosshair.set()
        } else {
            NSCursor.arrow.set()
        }
    }

    private func drawGesture(canvasSize: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                guard inkModel.isOverlayAcceptingPen,
                      let sample = WindowInkGeometry.unitSample(localPoint: value.location, canvasSize: canvasSize) else { return }
                if inkModel.isStrokeOpen {
                    inkModel.extendStroke(at: sample)
                } else {
                    inkModel.beginStroke(at: sample)
                }
            }
            .onEnded { _ in
                inkModel.endStroke()
            }
    }

    private func color(_ inkColor: WindowInkColor) -> Color {
        Color(red: inkColor.red, green: inkColor.green, blue: inkColor.blue)
    }
}
