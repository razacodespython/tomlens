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
    @Published private(set) var strokes: [WindowInkStroke] = []
    @Published var selectedColor: WindowInkColor = .amber
    /// Mirrors the Draw toggle so the canvas, created once, hears later changes.
    @Published var isOverlayAcceptingPen = false
    private(set) var isStrokeOpen = false

    var hasInk: Bool { !strokes.isEmpty }

    func beginStroke(at sample: WindowInkSample) {
        strokes.append(WindowInkStroke(color: selectedColor, samples: [sample]))
        isStrokeOpen = true
    }

    func extendStroke(at sample: WindowInkSample) {
        guard isStrokeOpen, !strokes.isEmpty else {
            beginStroke(at: sample)
            return
        }
        var stroke = strokes[strokes.count - 1]
        let updatedSamples = WindowInkStrokeBuilder.appending(sample: sample, to: stroke.samples)
        guard updatedSamples.count != stroke.samples.count else { return }
        stroke.samples = updatedSamples
        strokes[strokes.count - 1] = stroke
    }

    func endStroke() {
        isStrokeOpen = false
    }

    func clear() {
        strokes = []
        isStrokeOpen = false
    }
}

@MainActor
final class PickedWindowInkOverlayController {
    static let frameFollowIntervalSeconds: TimeInterval = 0.5

    private let inkModel: WindowInkModel
    private var overlayPanel: NSPanel?
    private var frameFollowTask: Task<Void, Never>?
    private var pickedSelection: PickedTradingWindowSelection?
    private var isDrawEnabled = false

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
        // True while Draw is off. Draw on passes false so the stroke cannot fall through.
        panel.ignoresMouseEvents = WindowInkOverlayPolicy.isClickThrough(isDrawEnabled: isDrawEnabled)
        if frameFollowTask == nil {
            startFollowing()
        }
    }

    func hide() {
        frameFollowTask?.cancel()
        frameFollowTask = nil
        inkModel.isOverlayAcceptingPen = false
        overlayPanel?.ignoresMouseEvents = true
        overlayPanel?.orderOut(nil)
    }

    private func startFollowing() {
        frameFollowTask?.cancel()
        frameFollowTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let liveFrame = await self.currentFrame()
                guard !Task.isCancelled else { return }
                guard let liveFrame else {
                    self.hide()
                    return
                }
                self.overlayPanel?.ignoresMouseEvents = WindowInkOverlayPolicy.isClickThrough(isDrawEnabled: self.isDrawEnabled)
                if self.overlayPanel?.frame != liveFrame {
                    self.overlayPanel?.setFrame(liveFrame, display: true)
                }
                self.overlayPanel?.orderFrontRegardless()
                try? await Task.sleep(nanoseconds: UInt64(Self.frameFollowIntervalSeconds * 1_000_000_000))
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

    private func makeOverlayPanel() -> NSPanel {
        let panel = InkDrawingPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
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

/// Can become key so a drag draws, and never becomes main, so it does not take over the desktop.
private final class InkDrawingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private struct PickedWindowInkCanvas: View {
    @ObservedObject var inkModel: WindowInkModel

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
                guard inkModel.isOverlayAcceptingPen else { return }
                switch phase {
                case .active:
                    NSCursor.crosshair.set()
                case .ended:
                    NSCursor.arrow.set()
                }
            }
        }
        .allowsHitTesting(inkModel.isOverlayAcceptingPen)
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
