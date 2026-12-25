//
//  Artist.swift
//  PlotSwift
//
//  The common type of everything drawn on an Axes or a Figure.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - Artist

/// Something that is drawn on an ``Axes`` or a ``Figure``, as matplotlib's `Artist`.
///
/// Every plot function adds artists and returns them, so that a plot can be changed
/// after it was made: the next export shows the change.
///
/// ```swift
/// let line = ax.plot([1, 2, 3], [4, 5, 6])
/// line.color = .red
/// line.zorder = 5
/// ```
///
/// Implement the protocol to add a kind of plot of your own. An artist says which
/// values the axis limits must cover, draws itself, and draws its sample for the
/// legend; ``Axes/addArtist(_:)`` puts it on an axes.
///
/// ```swift
/// final class Triangle: Artist {
///   var label: String?
///   var zorder = 1.0
///   var isVisible = true
///   var alpha = 1.0
///
///   var limitValues: (x: [Double], y: [Double]) { ([0, 1, 2], [0, 1]) }
///
///   func draw(in area: DrawingArea) {
///     let corners = [area.point(0, 0), area.point(1, 1), area.point(2, 0)]
///     area.context.setFillColor(.orange)
///     area.context.moveTo(corners[0].x, corners[0].y)
///     area.context.lineTo(corners[1].x, corners[1].y)
///     area.context.lineTo(corners[2].x, corners[2].y)
///     area.context.closePath()
///     area.context.fillPath()
///   }
/// }
/// ```
public protocol Artist: AnyObject {

  /// The name shown in the legend; an artist without one is not listed there, nor one
  /// that is kept out by ``showsInLegend``.
  var label: String? { get set }

  /// The place in the drawing order: a higher number is drawn over a lower one.
  ///
  /// Artists with the same number are drawn in the order they were added. Images
  /// start at 1, filled areas and bars slightly above, lines and markers at 2, and
  /// annotations at 3. The grid is drawn at 0.5, the frame with its ticks at 1.5.
  var zorder: Double { get set }

  /// Whether the artist is drawn and listed in the legend. The automatic limits
  /// cover a hidden artist as well, as in matplotlib.
  var isVisible: Bool { get set }

  /// Multiplies the opacity of everything the artist draws, from 0 to 1.
  ///
  /// It is applied around ``draw(in:)``. An artist that draws something partly
  /// transparent puts that opacity in its colors, and does not call
  /// ``DrawingContext/setAlpha(_:)``.
  var alpha: Double { get set }

  /// The values that the automatic axis limits must cover (default: none).
  var limitValues: (x: [Double], y: [Double]) { get }

  /// Values beyond which the automatic limits add no margin, such as the foot of a
  /// bar, as matplotlib's `sticky_edges` (default: none).
  ///
  /// An automatic limit goes no further than such a value that lies at the end of the
  /// data or beyond it. Limits that were set ignore them.
  var stickyValues: (x: [Double], y: [Double]) { get }

  /// Whether an axes shows only the part of the artist that lies inside the plot, between
  /// the limits (default: `true`). An artist of a figure is never cut off.
  ///
  /// The kinds of PlotSwift can be told, as with `set_clip_on` in matplotlib. For
  /// ``Annotation`` it is `false` at first, so that a text can stand beside the plot.
  var clipsToAxes: Bool { get }

  /// Draws the artist.
  ///
  /// Colors, line settings, transforms and clips set here end with the call, also
  /// without a matching ``DrawingContext/restoreState()``. So does a path that was not
  /// painted.
  ///
  /// An artist can draw others, by an ``ArtistGroup``. That ends a path which it has begun
  /// itself and not painted yet, so paint it before.
  func draw(in area: DrawingArea)

  /// Whether the legend lists the artist when it has a label (default: `true`).
  ///
  /// An artist that draws no sample in ``drawLegendKey(in:of:)`` is listed with its label
  /// alone; return `false` to leave it out. ``HeatmapData``, images, color meshes and
  /// ``Annotation`` are left out, as in matplotlib.
  var showsInLegend: Bool { get }

  /// Draws the sample shown in front of the label in the legend (default: nothing).
  /// - Parameters:
  ///   - rect: Where to draw the sample, in figure points.
  ///   - area: The axes that the legend belongs to.
  func drawLegendKey(in rect: CGRect, of area: DrawingArea)
}

extension Artist {
  public var limitValues: (x: [Double], y: [Double]) { ([], []) }
  public var stickyValues: (x: [Double], y: [Double]) { ([], []) }
  public var clipsToAxes: Bool { true }
  public var showsInLegend: Bool { true }
  public func drawLegendKey(in rect: CGRect, of area: DrawingArea) {}
}

// MARK: - Zorder

/// The place of every built-in kind of artist, and of the parts that belong to the
/// axes, in the drawing order.
enum Zorder {
  /// The axes of a figure, among the artists of the figure itself: these are drawn
  /// under the axes below 0, and over them from 0 on.
  static let axes = 0.0.nextDown

  static let span = 0.0
  static let grid = 0.5
  static let heatmap = 1.0
  static let polygon = 1.1
  static let fill = 1.2
  static let bar = 1.3
  static let frame = 1.5
  static let series = 2.0
  static let errorBar = 2.1
  static let referenceLine = 2.2
  static let annotation = 3.0
  /// The title and the axis labels.
  static let labels = 3.5
}
