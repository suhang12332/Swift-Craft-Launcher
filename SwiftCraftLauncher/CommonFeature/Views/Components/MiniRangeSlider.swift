//
//  MiniRangeSlider.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import AppKit
import SwiftUI

/// A SwiftUI view that provides a compact range slider.
struct MiniRangeSlider: View {
    @Binding var range: ClosedRange<Double>
    var bounds: ClosedRange<Double>
    /// Overrides the ambient control size for the slider's inner controls.
    var controlSize: ControlSize?

    @Environment(\.controlSize)
    private var environmentControlSize

    init(
        range: Binding<ClosedRange<Double>>,
        bounds: ClosedRange<Double>,
        controlSize: ControlSize? = nil,
    ) {
        _range = range
        self.bounds = bounds
        self.controlSize = controlSize
    }

    private var resolvedControlSize: ControlSize {
        controlSize ?? environmentControlSize
    }

    var body: some View {
        Group {
            if #available(macOS 26.0, *) {
                NativeMiniRangeSlider(
                    range: $range,
                    bounds: bounds,
                    controlSize: resolvedControlSize,
                )
            } else {
                LegacyMiniRangeSlider(
                    range: $range,
                    bounds: bounds,
                    controlSize: resolvedControlSize,
                )
            }
        }
        .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
    }
}

extension ControlSize {
    /// Maps the SwiftUI control size to its AppKit counterpart.
    var nsControlSize: NSControl.ControlSize {
        switch self {
        case .mini: .mini
        case .small: .small
        case .regular: .regular
        case .large: .large
        default: .large
        }
    }
}

/// Hides the track, leaving only the native knob.
private final class InactiveRangeSliderCell: NSSliderCell {
    override func drawBar(inside _: NSRect, flipped _: Bool) { }
}

/// A range slider built from native sliders, for macOS 26 and later.
///
/// An interactive slider draws the track, its knob, and the filled portion via
/// `neutralValue`; an overlapping inactive slider draws the other knob.
@available(macOS 26.0, *)
final class NativeRangeSlider: NSControl {
    private enum ActiveKnob {
        case lower, upper
    }

    private let slider = NSSlider()
    private let inactiveSlider = NSSlider()
    private var activeKnob: ActiveKnob = .upper
    private var lowerValue: Double = 0
    private var upperValue: Double = 1

    var range: ClosedRange<Double> {
        lowerValue ... upperValue
    }

    override var controlSize: NSControl.ControlSize {
        didSet {
            guard controlSize != oldValue else { return }
            for control in [slider, inactiveSlider] {
                control.controlSize = controlSize
            }
            needsLayout = true
        }
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: slider.intrinsicContentSize.height)
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        commonInit()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        commonInit()
    }

    private func commonInit() {
        // Only the inactive knob uses cell drawing; the interactive slider keeps its native renderer.
        inactiveSlider.cell = InactiveRangeSliderCell()
        inactiveSlider.refusesFirstResponder = true
        inactiveSlider.setAccessibilityElement(false)
        slider.target = self
        slider.action = #selector(valueChanged(_:))
        addSubview(slider)
        addSubview(inactiveSlider)
    }

    func setRange(_ range: ClosedRange<Double>, bounds: ClosedRange<Double>) {
        for control in [slider, inactiveSlider] {
            control.minValue = bounds.lowerBound
            control.maxValue = bounds.upperBound
        }
        lowerValue = range.lowerBound
        upperValue = range.upperBound
        updateSliders()
    }

    override func layout() {
        super.layout()
        slider.frame = bounds
        inactiveSlider.frame = bounds
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let location = convert(point, from: superview)
        if NSApp.currentEvent?.type == .leftMouseDown {
            let midpoint = (lowerValue + upperValue) / 2
            let split = knobCenterX(for: midpoint)
            let selectedKnob: ActiveKnob = location.x < split ? .lower : .upper
            if selectedKnob != activeKnob {
                activeKnob = selectedKnob
                updateSliders()
            }
        }
        return slider.hitTest(location)
    }

    /// The horizontal center of the knob for a given value.
    private func knobCenterX(for value: Double) -> CGFloat {
        let knobWidth = slider.knobThickness
        let usableWidth = max(bounds.width - knobWidth, 0)
        let span = slider.maxValue - slider.minValue
        guard span > 0 else { return bounds.midX }
        let fraction = CGFloat((value - slider.minValue) / span)
        return bounds.minX + knobWidth / 2 + fraction * usableWidth
    }

    private func updateSliders() {
        let value = activeKnob == .lower ? lowerValue : upperValue
        let inactiveValue = activeKnob == .lower ? upperValue : lowerValue
        slider.neutralValue = inactiveValue
        slider.doubleValue = value
        inactiveSlider.doubleValue = inactiveValue
    }

    @objc private func valueChanged(_ sender: NSSlider) {
        let knobWidth = slider.knobThickness
        let usableWidth = max(bounds.width - knobWidth, 1)
        let valueSpan = slider.maxValue - slider.minValue
        let minimumGap = min(Double(knobWidth / usableWidth) * valueSpan, valueSpan)
        if activeKnob == .lower {
            lowerValue = min(sender.doubleValue, max(upperValue - minimumGap, slider.minValue))
        } else {
            upperValue = max(sender.doubleValue, min(lowerValue + minimumGap, slider.maxValue))
        }
        updateSliders()
        sendAction(action, to: target)
    }
}

@available(macOS 26.0, *)
private struct NativeMiniRangeSlider: NSViewRepresentable {
    @Binding var range: ClosedRange<Double>
    var bounds: ClosedRange<Double>
    var controlSize: ControlSize

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NativeRangeSlider {
        let slider = NativeRangeSlider()
        slider.controlSize = controlSize.nsControlSize
        slider.setRange(range, bounds: bounds)
        slider.target = context.coordinator
        slider.action = #selector(Coordinator.valueChanged(_:))
        return slider
    }

    func updateNSView(_ nsView: NativeRangeSlider, context: Context) {
        context.coordinator.parent = self
        nsView.controlSize = controlSize.nsControlSize
        nsView.setRange(range, bounds: bounds)
    }

    @MainActor
    final class Coordinator: NSObject {
        var parent: NativeMiniRangeSlider

        init(_ parent: NativeMiniRangeSlider) {
            self.parent = parent
        }

        @objc func valueChanged(_ sender: NativeRangeSlider) {
            parent.range = sender.range
        }
    }
}

/// A range slider built from a single native slider, for macOS 15 and earlier.
/// The cell draws the native track and knobs, clipping the selected portion to
/// render the filled range.
private final class RangeSliderCell: NSSliderCell {
    enum ActiveKnob {
        case lower, upper
    }

    var lowerValue = 0.0 {
        didSet {
            let clamped = clampedLower(lowerValue)
            if clamped != lowerValue {
                lowerValue = clamped
            }
            if clamped != oldValue {
                controlView?.needsDisplay = true
            }
        }
    }

    var upperValue = 1.0 {
        didSet {
            let clamped = clampedUpper(upperValue)
            if clamped != upperValue {
                upperValue = clamped
            }
            if clamped != oldValue {
                controlView?.needsDisplay = true
            }
        }
    }

    private var activeKnob: ActiveKnob?
    /// Draws the knob that is not being dragged in its idle state.
    private lazy var idleKnobCell = NSSliderCell()

    private func withDoubleValue<T>(_ value: Double, _ body: () -> T) -> T {
        let saved = doubleValue
        doubleValue = value
        defer { doubleValue = saved }
        return body()
    }

    private func knobRect(for value: Double, flipped: Bool) -> NSRect {
        withDoubleValue(value) { super.knobRect(flipped: flipped) }
    }

    override func drawBar(inside barRect: NSRect, flipped: Bool) {
        withDoubleValue(minValue) {
            super.drawBar(inside: barRect, flipped: flipped)
        }

        let lowerKnobRect = knobRect(for: lowerValue, flipped: flipped)
        let upperKnobRect = knobRect(for: upperValue, flipped: flipped)

        let activeRect = NSRect(
            x: lowerKnobRect.midX,
            y: barRect.minY,
            width: upperKnobRect.midX - lowerKnobRect.midX,
            height: barRect.height,
        )

        guard activeRect.width > 0 else { return }

        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }

        let radius = barRect.height / 2
        NSBezierPath(roundedRect: activeRect, xRadius: radius, yRadius: radius).addClip()

        withDoubleValue(upperValue) {
            super.drawBar(inside: barRect, flipped: flipped)
        }
    }

    override func drawKnob(_: NSRect) {
        let flipped = controlView?.isFlipped ?? false

        switch activeKnob {
        case .lower:
            drawIdleKnob(at: knobRect(for: upperValue, flipped: flipped))
            withDoubleValue(lowerValue) {
                super.drawKnob(super.knobRect(flipped: flipped))
            }
        case .upper:
            drawIdleKnob(at: knobRect(for: lowerValue, flipped: flipped))
            withDoubleValue(upperValue) {
                super.drawKnob(super.knobRect(flipped: flipped))
            }
        case nil:
            drawIdleKnob(at: knobRect(for: lowerValue, flipped: flipped))
            drawIdleKnob(at: knobRect(for: upperValue, flipped: flipped))
        }
    }

    /// A cell can only be in one pressed state, so the other knob is drawn by
    /// a separate idle cell to keep the two knobs visually independent.
    private func drawIdleKnob(at rect: NSRect) {
        idleKnobCell.controlView = controlView
        idleKnobCell.controlSize = controlSize
        idleKnobCell.isEnabled = isEnabled
        idleKnobCell.drawKnob(rect)
    }

    override func startTracking(at startPoint: NSPoint, in controlView: NSView) -> Bool {
        let flipped = controlView.isFlipped
        let lowerKnob = knobRect(for: lowerValue, flipped: flipped)
        let upperKnob = knobRect(for: upperValue, flipped: flipped)

        activeKnob = (lowerKnob.contains(startPoint) ||
            squaredDistance(from: startPoint, to: lowerKnob) <
            squaredDistance(from: startPoint, to: upperKnob)) ? .lower : .upper

        doubleValue = (activeKnob == .lower) ? lowerValue : upperValue
        _ = super.startTracking(at: startPoint, in: controlView)
        return true
    }

    override func continueTracking(last lastPoint: NSPoint, current currentPoint: NSPoint, in controlView: NSView) -> Bool {
        guard let activeKnob else { return false }

        doubleValue = (activeKnob == .lower) ? lowerValue : upperValue
        super.continueTracking(last: lastPoint, current: currentPoint, in: controlView)
        switch activeKnob {
        case .lower:
            lowerValue = doubleValue
        case .upper:
            upperValue = doubleValue
        }

        if let slider = controlView as? RangeNSSlider {
            slider.sendAction(slider.action, to: slider.target)
        }

        return true
    }

    override func stopTracking(last lastPoint: NSPoint, current stopPoint: NSPoint, in controlView: NSView, mouseIsUp flag: Bool) {
        super.stopTracking(last: lastPoint, current: stopPoint, in: controlView, mouseIsUp: flag)
        activeKnob = nil
    }

    private var minimumGap: Double {
        guard activeKnob != nil else { return 0 }
        let visualKnobSize = max(knobThickness - 3, 0)
        let usableWidth = max(trackRect.width - visualKnobSize, 1)
        return min(Double(visualKnobSize / usableWidth) * (maxValue - minValue), maxValue - minValue)
    }

    private func clampedLower(_ value: Double) -> Double {
        min(max(value, minValue), max(upperValue - minimumGap, minValue))
    }

    private func clampedUpper(_ value: Double) -> Double {
        max(min(value, maxValue), min(lowerValue + minimumGap, maxValue))
    }

    private func squaredDistance(from point: NSPoint, to rect: NSRect) -> CGFloat {
        let dx = point.x - rect.midX
        let dy = point.y - rect.midY
        return dx * dx + dy * dy
    }
}

/// An NSSlider subclass that supports a continuous range selection.
final class RangeNSSlider: NSSlider {
    private let rangeCell = RangeSliderCell()

    var lowerValue: Double {
        get { rangeCell.lowerValue }
        set { rangeCell.lowerValue = newValue }
    }

    var upperValue: Double {
        get { rangeCell.upperValue }
        set { rangeCell.upperValue = newValue }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        cell = rangeCell
        isContinuous = true
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        cell = rangeCell
        isContinuous = true
    }

    func setRange(_ range: ClosedRange<Double>, bounds: ClosedRange<Double>) {
        if minValue != bounds.lowerBound || maxValue != bounds.upperBound {
            minValue = bounds.lowerBound
            maxValue = bounds.upperBound
            needsDisplay = true
        }

        // Assign the moving end first so the old opposite value cannot clamp it.
        if range.upperBound > upperValue {
            upperValue = range.upperBound
            lowerValue = range.lowerBound
        } else {
            lowerValue = range.lowerBound
            upperValue = range.upperBound
        }
    }
}

private struct LegacyMiniRangeSlider: NSViewRepresentable {
    @Binding var range: ClosedRange<Double>
    var bounds: ClosedRange<Double>
    var controlSize: ControlSize

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> RangeNSSlider {
        let slider = RangeNSSlider()
        slider.controlSize = controlSize.nsControlSize
        slider.setRange(range, bounds: bounds)
        slider.target = context.coordinator
        slider.action = #selector(Coordinator.valueChanged(_:))
        return slider
    }

    func updateNSView(_ nsView: RangeNSSlider, context: Context) {
        context.coordinator.parent = self
        nsView.controlSize = controlSize.nsControlSize
        nsView.setRange(range, bounds: bounds)
    }

    @MainActor
    final class Coordinator: NSObject {
        var parent: LegacyMiniRangeSlider

        init(_ parent: LegacyMiniRangeSlider) {
            self.parent = parent
        }

        @objc func valueChanged(_ sender: RangeNSSlider) {
            parent.range = sender.lowerValue ... sender.upperValue
        }
    }
}
