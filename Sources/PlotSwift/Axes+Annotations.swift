//
//  Axes+Annotations.swift
//  PlotSwift
//
//  Annotation, reference line, fill, and error bar methods on Axes.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import Foundation

// MARK: - Annotations

extension Axes {

  /// Adds a text annotation, optionally with an arrow pointing to the data.
  @discardableResult
  public func annotate(
    _ text: String,
    xy: (Double, Double),
    xytext: (Double, Double)? = nil,
    arrowprops: ArrowProps? = nil,
    fontsize: Double = 12,
    color: Color = .black
  ) -> Annotation {
    let ann = Annotation(
      text: text, point: xy,
      textPosition: xytext, arrowProps: arrowprops,
      fontSize: fontsize, color: color)
    addArtist(ann)
    return ann
  }

  /// Draws a horizontal reference line spanning the full x-axis at the given y value.
  @discardableResult
  public func axhline(
    y: Double,
    color: Color = .black,
    lineStyle: LineStyle = .solid,
    lineWidth: Double = 1.0
  ) -> ReferenceLine {
    let line = ReferenceLine(
      axis: .horizontal(y: y),
      color: color, lineStyle: lineStyle, lineWidth: lineWidth)
    addArtist(line)
    return line
  }

  /// Draws a vertical reference line spanning the full y-axis at the given x value.
  @discardableResult
  public func axvline(
    x: Double,
    color: Color = .black,
    lineStyle: LineStyle = .solid,
    lineWidth: Double = 1.0
  ) -> ReferenceLine {
    let line = ReferenceLine(
      axis: .vertical(x: x),
      color: color, lineStyle: lineStyle, lineWidth: lineWidth)
    addArtist(line)
    return line
  }

  /// Shades a horizontal band between ymin and ymax.
  @discardableResult
  public func axhspan(
    ymin: Double, ymax: Double,
    color: Color = .blue, alpha: Double = 0.3
  ) -> ReferenceSpan {
    let span = ReferenceSpan(
      axis: .horizontal(yMin: ymin, yMax: ymax),
      color: color, alpha: alpha)
    addArtist(span)
    return span
  }

  /// Shades a vertical band between xmin and xmax.
  @discardableResult
  public func axvspan(
    xmin: Double, xmax: Double,
    color: Color = .blue, alpha: Double = 0.3
  ) -> ReferenceSpan {
    let span = ReferenceSpan(
      axis: .vertical(xMin: xmin, xMax: xmax),
      color: color, alpha: alpha)
    addArtist(span)
    return span
  }

  /// Fills the area between two y-value curves (or a curve and zero).
  @discardableResult
  public func fillBetween(
    _ x: [Double], _ y1: [Double], _ y2: [Double]? = nil,
    color: Color? = nil, alpha: Double = 0.3,
    edgeColor: Color? = nil, edgeWidth: Double = 0,
    label: String? = nil
  ) -> FillBetween {
    let fill = FillBetween(
      x: x, y1: y1, y2: y2,
      color: color ?? nextColor(),
      alpha: alpha, edgeColor: edgeColor,
      edgeWidth: edgeWidth, label: label)
    addArtist(fill)
    return fill
  }

  /// Plots data points with error bars.
  ///
  /// - Returns: The points, a ``DataSeries``, and their bars, an ``ErrorBarData``, as one
  ///   group, named by the index of the point.
  @discardableResult
  public func errorbar(
    _ x: [Double], _ y: [Double],
    yerr: ErrorBarValue? = nil,
    xerr: ErrorBarValue? = nil,
    color: Color? = nil,
    lineStyle: LineStyle = .solid,
    lineWidth: Double = PlotStyle.current.lineWidth,
    capsize: Double = 3.0,
    marker: MarkerStyle = .circle,
    label: String? = nil
  ) -> ArtistGroup {
    let series = DataSeries(
      x: x, y: y, label: label, color: color ?? nextColor(),
      lineStyle: lineStyle, marker: marker,
      lineWidth: lineWidth, markerSize: PlotStyle.current.markerSize)
    let bars = ErrorBarData(
      x: x, y: y,
      yerr: yerr, xerr: xerr,
      color: series.color,
      lineWidth: lineWidth,
      capsize: capsize)
    let group = ArtistGroup([series, bars])
    addArtist(group)
    return group
  }
}
