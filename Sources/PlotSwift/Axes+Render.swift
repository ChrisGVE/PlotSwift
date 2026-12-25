//
//  Axes+Render.swift
//  PlotSwift
//
//  Rendering logic for the Axes class.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - Axes rendering

extension Axes {

  // MARK: Public entry point

  /// Renders everything — background, grid, axes frame, data series, labels, legend —
  /// followed by any axes created with ``twinx()`` and the colorbars.
  /// - Parameter context: The drawing context that receives all drawing commands.
  public func render(to context: DrawingContext) {
    renderLayers(context, asTwin: false)
    for twin in twins { twin.renderLayers(context, asTwin: true) }
    for (colorbar, rect) in place.colorbars { colorbar.render(to: context, in: rect, style: style) }
  }

  /// Draws this axes back to front.
  ///
  /// A twin leaves out what its parent has already drawn (background, frame,
  /// x-axis) and puts its y-axis on the right.
  private func renderLayers(_ context: DrawingContext, asTwin: Bool) {
    let (plotArea, limits) = view
    let rect = plotArea.plotRect
    let area = DrawingArea(
      context: context, limits: limits, rect: rect, style: style,
      xScale: xScale, yScale: yScale)
    let xTicks = asTwin ? [] : xScale.ticks(in: limits.xRange)
    let yTicks = yScale.ticks(in: limits.yRange)

    if !asTwin, showsAxis { renderBackground(context, rect: rect) }
    area.draw(
      artists.leaves,
      around: [
        (Zorder.grid, {
          if self.showGrid, self.showsAxis {
            self.renderGrid(area, xTicks: xTicks, yTicks: yTicks)
          }
        }),
        (Zorder.frame, {
          guard self.showsAxis else { return }
          if !asTwin {
            self.renderAxesFrame(context, rect: rect)
            self.renderXTicks(area, ticks: xTicks)
          }
          self.renderYTicks(area, ticks: yTicks, onRight: asTwin)
        }),
        (Zorder.labels, {
          if !asTwin { self.renderTitleAndXLabel(context, in: plotArea) }
          if self.showsAxis { self.renderYLabel(context, in: plotArea, onRight: asTwin) }
        }),
      ],
      clipping: true)
    if showLegend { renderLegend(in: area) }
  }

  // MARK: Background

  private func renderBackground(_ context: DrawingContext, rect: CGRect) {
    context.saveState()
    context.setFillColor(style.backgroundColor)
    context.rect(
      Double(rect.minX), Double(rect.minY),
      Double(rect.width), Double(rect.height))
    context.fillPath()
    context.restoreState()
  }

  // MARK: Axes frame

  private func renderAxesFrame(_ context: DrawingContext, rect: CGRect) {
    context.saveState()
    context.setStrokeColor(style.axesColor)
    context.setStrokeWidth(style.axesLineWidth)
    context.rect(
      Double(rect.minX), Double(rect.minY),
      Double(rect.width), Double(rect.height))
    context.strokePath()
    context.restoreState()
  }

  // MARK: Grid

  private func renderGrid(_ area: DrawingArea, xTicks: [Double], yTicks: [Double]) {
    let (context, rect) = (area.context, area.rect)
    context.saveState()
    context.setStrokeColor(gridColor)
    context.setStrokeWidth(gridLineWidth)
    context.setStrokeStyle(gridLineStyle)
    for tick in xTicks {
      let px = area.point(tick, 0).x
      context.moveTo(px, Double(rect.minY))
      context.lineTo(px, Double(rect.maxY))
      context.strokePath()
    }
    for tick in yTicks {
      let py = area.point(0, tick).y
      context.moveTo(Double(rect.minX), py)
      context.lineTo(Double(rect.maxX), py)
      context.strokePath()
    }
    context.restoreState()
  }

  // MARK: Ticks

  private func renderXTicks(_ area: DrawingArea, ticks: [Double]) {
    let (context, rect) = (area.context, area.rect)
    let formatter = xScale.tickFormatter
    let tickLen: Double = 5
    context.saveState()
    context.setStrokeColor(style.axesColor)
    context.setStrokeWidth(style.axesLineWidth)
    let labelStyle = tickLabelStyle(anchor: .middle)
    for tick in ticks {
      let px = area.point(tick, 0).x
      let base = Double(rect.maxY)
      context.moveTo(px, base)
      context.lineTo(px, base + tickLen)
      context.strokePath()
      context.text(formatter.format(tick), x: px, y: base + tickLen + 12, style: labelStyle)
    }
    context.restoreState()
  }

  private func renderYTicks(_ area: DrawingArea, ticks: [Double], onRight: Bool) {
    let (context, rect) = (area.context, area.rect)
    let formatter = yScale.tickFormatter
    let tickLen: Double = 5
    context.saveState()
    context.setStrokeColor(style.axesColor)
    context.setStrokeWidth(style.axesLineWidth)
    let labelStyle = tickLabelStyle(anchor: onRight ? .start : .end)
    let base = Double(onRight ? rect.maxX : rect.minX)
    let outward: Double = onRight ? 1 : -1
    for tick in ticks {
      let py = area.point(0, tick).y
      context.moveTo(base, py)
      context.lineTo(base + outward * tickLen, py)
      context.strokePath()
      context.text(formatter.format(tick), x: base + outward * (tickLen + 4), y: py, style: labelStyle)
    }
    context.restoreState()
  }

  private func tickLabelStyle(anchor: TextStyle.TextAnchor) -> TextStyle {
    TextStyle(
      fontFamily: style.fontFamily, fontSize: style.tickFontSize,
      color: style.axesColor, anchor: anchor)
  }

  // MARK: Labels

  /// Draws the title and x-axis label, which belong to the shared x-axis: one set
  /// on a twin is used when this axes has none of its own.
  private func renderTitleAndXLabel(_ context: DrawingContext, in area: PlotArea) {
    let (rect, bounds) = (area.plotRect, area.bounds)
    let cx = Double(rect.minX) + Double(rect.width) / 2
    let candidates = [self] + twins
    if let owner = candidates.first(where: { $0.title != nil }), let t = owner.title {
      let textStyle =
        owner.titleStyle
        ?? TextStyle(
          fontFamily: style.fontFamily, fontSize: style.titleFontSize,
          fontWeight: .bold, anchor: .middle)
      context.text(t, x: cx, y: Double(bounds.minY) + 20, style: textStyle)
    }
    guard showsAxis else { return }
    if let owner = candidates.first(where: { $0.xLabel != nil }), let xl = owner.xLabel {
      let textStyle = owner.xLabelStyle ?? axisLabelStyle
      context.text(xl, x: cx, y: Double(bounds.maxY) - 8, style: textStyle)
    }
  }

  private func renderYLabel(_ context: DrawingContext, in area: PlotArea, onRight: Bool) {
    guard let yl = yLabel else { return }
    let (rect, bounds) = (area.plotRect, area.bounds)
    let x = onRight ? Double(bounds.maxX) - 14 : Double(bounds.minX) + 14
    let cy = Double(rect.midY)
    // A quarter turn about the label's own position, so that it reads upwards.
    context.pushTransform(
      CGAffineTransform(translationX: x, y: cy).rotated(by: -.pi / 2).translatedBy(x: -x, y: -cy))
    context.text(yl, x: x, y: cy, style: yLabelStyle ?? axisLabelStyle)
    context.popTransform()
  }

  private var axisLabelStyle: TextStyle {
    TextStyle(fontFamily: style.fontFamily, fontSize: style.labelFontSize, anchor: .middle)
  }
}
