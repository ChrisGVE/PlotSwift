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
    for (colorbar, rect) in layout.colorbars { colorbar.render(to: context, in: rect, style: style) }
  }

  /// Draws this axes back to front.
  ///
  /// A twin leaves out what its parent has already drawn (background, frame,
  /// x-axis) and puts its y-axis on the right.
  private func renderLayers(_ context: DrawingContext, asTwin: Bool) {
    let rect = layout.area.plotRect
    let limits = effectiveLimits()
    let transform = AxesTransform(
      limits: limits, xScale: xScale, yScale: yScale, pixelBounds: rect)
    let xTicks = asTwin ? [] : xScale.ticks(in: limits.xRange)
    let yTicks = yScale.ticks(in: limits.yRange)

    if !asTwin { renderBackground(context, rect: rect) }
    renderSpans(context, transform: transform, limits: limits)
    if showGrid { renderGrid(context, transform: transform, xTicks: xTicks, yTicks: yTicks) }
    renderHeatmaps(context, transform: transform)
    renderPolygons(context, transform: transform)
    renderFillBetweens(context, transform: transform)
    renderBarSeriesList(context, transform: transform)
    if !asTwin {
      renderAxesFrame(context, rect: rect)
      renderXTicks(context, transform: transform, ticks: xTicks, rect: rect)
    }
    renderYTicks(
      context, transform: transform, ticks: yTicks, rect: rect, onRight: asTwin)
    renderSeries(context, transform: transform)
    renderErrorBars(context, transform: transform)
    renderRefLines(context, transform: transform, limits: limits)
    renderAnnotationItems(context, transform: transform)
    if !asTwin { renderTitleAndXLabel(context, rect: rect) }
    renderYLabel(context, rect: rect, onRight: asTwin)
    if showLegend { renderLegend(context, rect: rect) }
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

  private func renderGrid(
    _ context: DrawingContext,
    transform: AxesTransform,
    xTicks: [Double],
    yTicks: [Double]
  ) {
    let rect = layout.area.plotRect
    context.saveState()
    context.setStrokeColor(gridColor)
    context.setStrokeWidth(gridLineWidth)
    context.setStrokeStyle(gridLineStyle)
    for tick in xTicks {
      let (px, _) = transform.dataToPixel(x: tick, y: 0)
      context.moveTo(px, Double(rect.minY))
      context.lineTo(px, Double(rect.maxY))
      context.strokePath()
    }
    for tick in yTicks {
      let (_, py) = transform.dataToPixel(x: 0, y: tick)
      context.moveTo(Double(rect.minX), py)
      context.lineTo(Double(rect.maxX), py)
      context.strokePath()
    }
    context.restoreState()
  }

  // MARK: Ticks

  private func renderXTicks(
    _ context: DrawingContext,
    transform: AxesTransform,
    ticks: [Double],
    rect: CGRect
  ) {
    let formatter = xScale.tickFormatter
    let tickLen: Double = 5
    context.saveState()
    context.setStrokeColor(style.axesColor)
    context.setStrokeWidth(style.axesLineWidth)
    let labelStyle = tickLabelStyle(anchor: .middle)
    for tick in ticks {
      let (px, _) = transform.dataToPixel(x: tick, y: 0)
      let base = Double(rect.maxY)
      context.moveTo(px, base)
      context.lineTo(px, base + tickLen)
      context.strokePath()
      context.text(formatter.format(tick), x: px, y: base + tickLen + 12, style: labelStyle)
    }
    context.restoreState()
  }

  private func renderYTicks(
    _ context: DrawingContext,
    transform: AxesTransform,
    ticks: [Double],
    rect: CGRect,
    onRight: Bool
  ) {
    let formatter = yScale.tickFormatter
    let tickLen: Double = 5
    context.saveState()
    context.setStrokeColor(style.axesColor)
    context.setStrokeWidth(style.axesLineWidth)
    let labelStyle = tickLabelStyle(anchor: onRight ? .start : .end)
    let base = Double(onRight ? rect.maxX : rect.minX)
    let outward: Double = onRight ? 1 : -1
    for tick in ticks {
      let (_, py) = transform.dataToPixel(x: 0, y: tick)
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

  // MARK: Data series

  private func renderSeries(_ context: DrawingContext, transform: AxesTransform) {
    for series in dataSeries {
      switch series.seriesType {
      case .line:
        renderLineSeries(context, series: series, transform: transform)
      case .scatter:
        renderScatterSeries(context, series: series, transform: transform)
      case .bar:
        renderBarSeries(context, series: series, transform: transform)
      }
    }
  }

  private func renderLineSeries(
    _ context: DrawingContext,
    series: DataSeries,
    transform: AxesTransform
  ) {
    guard series.x.count == series.y.count, !series.x.isEmpty else { return }
    context.saveState()
    if series.lineStyle != .none {
      context.setStrokeColor(series.color)
      context.setStrokeWidth(series.lineWidth)
      context.setStrokeStyle(series.lineStyle)
      let (x0, y0) = transform.dataToPixel(x: series.x[0], y: series.y[0])
      context.moveTo(x0, y0)
      for i in 1..<series.x.count {
        let (px, py) = transform.dataToPixel(x: series.x[i], y: series.y[i])
        context.lineTo(px, py)
      }
      context.strokePath()
    }
    if series.marker != .none {
      setMarkerPaint(context, color: series.color)
      for i in 0..<series.x.count
      where transform.canPlace(x: series.x[i], y: series.y[i]) {
        let (px, py) = transform.dataToPixel(x: series.x[i], y: series.y[i])
        context.drawMarker(style: series.marker, x: px, y: py, size: series.markerSize)
      }
    }
    context.restoreState()
  }

  private func renderScatterSeries(
    _ context: DrawingContext,
    series: DataSeries,
    transform: AxesTransform
  ) {
    guard series.x.count == series.y.count, !series.x.isEmpty else { return }
    context.saveState()
    setMarkerPaint(context, color: series.color)
    for i in 0..<series.x.count
    where transform.canPlace(x: series.x[i], y: series.y[i]) {
      let (px, py) = transform.dataToPixel(x: series.x[i], y: series.y[i])
      context.drawMarker(style: series.marker, x: px, y: py, size: series.markerSize)
    }
    context.restoreState()
  }

  /// Fills markers with `color` and gives them a solid edge of the same colour.
  private func setMarkerPaint(_ context: DrawingContext, color: Color) {
    context.setFillColor(color)
    context.setStrokeColor(color)
    context.setStrokeWidth(1)
    context.setStrokeStyle(.solid)
  }

  private func renderBarSeries(
    _ context: DrawingContext,
    series: DataSeries,
    transform: AxesTransform
  ) {
    guard series.x.count == series.y.count, !series.x.isEmpty else { return }
    context.saveState()
    context.setFillColor(series.color)
    let rect = layout.area.plotRect
    let barWidth =
      series.x.count > 1
      ? abs(
        transform.dataToPixel(x: series.x[1], y: 0).0
          - transform.dataToPixel(x: series.x[0], y: 0).0) * 0.8
      : 20.0
    for i in 0..<series.x.count {
      let (px, py) = transform.dataToPixel(x: series.x[i], y: series.y[i])
      let (_, base) = transform.dataToPixel(x: 0, y: 0)
      let clampedBase = min(max(base, Double(rect.minY)), Double(rect.maxY))
      let barH = clampedBase - py
      context.rect(px - barWidth / 2, py, barWidth, barH)
      context.fillPath()
    }
    context.restoreState()
  }

  // MARK: Labels

  /// Draws the title and x-axis label, which belong to the shared x-axis: one set
  /// on a twin is used when this axes has none of its own.
  private func renderTitleAndXLabel(_ context: DrawingContext, rect: CGRect) {
    let bounds = layout.area.bounds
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
    if let owner = candidates.first(where: { $0.xLabel != nil }), let xl = owner.xLabel {
      let textStyle = owner.xLabelStyle ?? axisLabelStyle
      context.text(xl, x: cx, y: Double(bounds.maxY) - 8, style: textStyle)
    }
  }

  private func renderYLabel(_ context: DrawingContext, rect: CGRect, onRight: Bool) {
    guard let yl = yLabel else { return }
    let bounds = layout.area.bounds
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

  // MARK: Heatmap rendering

  func renderHeatmaps(_ context: DrawingContext, transform: AxesTransform) {
    for hm in heatmapData {
      let rows = hm.values.count
      guard rows > 0 else { continue }
      let cols = hm.values[0].count
      let annotStyle = TextStyle(
        fontFamily: style.fontFamily, fontSize: 8, anchor: .middle)
      for row in 0..<rows {
        for col in 0..<cols {
          let v = hm.values[row][col]
          let cellColor = hm.palette.color(for: v, from: hm.vmin, to: hm.vmax)
          let (px1, py1) = transform.dataToPixel(x: Double(col), y: Double(rows - row - 1))
          let (px2, py2) = transform.dataToPixel(x: Double(col + 1), y: Double(rows - row))
          context.saveState()
          context.setFillColor(cellColor)
          context.rect(min(px1, px2), min(py1, py2), abs(px2 - px1), abs(py2 - py1))
          context.fillPath()
          if hm.annotate, v.isFinite {
            let label = String(format: hm.fmt, v)
            let cx = (px1 + px2) / 2
            let cy = (py1 + py2) / 2
            context.text(label, x: cx, y: cy, style: annotStyle)
          }
          context.restoreState()
        }
      }
    }
  }
}
