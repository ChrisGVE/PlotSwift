//
//  Annotations.swift
//  PlotSwift
//
//  Text placed at a data point, optionally with an arrow.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - Annotation

/// A text annotation that can optionally point to a data location with an arrow.
public final class Annotation: Artist, Equatable {
  /// The annotation text.
  public var text: String
  /// The data point being annotated.
  public var point: (Double, Double)
  /// The position of the text label (nil = same as point).
  public var textPosition: (Double, Double)?
  /// Arrow properties (nil = no arrow).
  public var arrowProps: ArrowProps?
  /// Font size for the annotation text.
  public var fontSize: Double
  /// Text color.
  public var color: Color

  public var label: String?
  public var zorder = Zorder.annotation
  public var isVisible = true
  /// `false`: a text can stand beside the plot, as in matplotlib.
  public var clipsToAxes = false
  public var alpha = 1.0
  /// `false`: a text has no sample to show in a legend.
  public var showsInLegend: Bool { false }

  /// Creates an annotation; see the properties for the meaning of each parameter.
  public init(
    text: String,
    point: (Double, Double),
    textPosition: (Double, Double)? = nil,
    arrowProps: ArrowProps? = nil,
    fontSize: Double = 12,
    color: Color = .black
  ) {
    self.text = text
    self.point = point
    self.textPosition = textPosition
    self.arrowProps = arrowProps
    self.fontSize = fontSize
    self.color = color
  }

  /// Whether both annotations show the same text at the same point.
  public static func == (lhs: Annotation, rhs: Annotation) -> Bool {
    lhs.text == rhs.text
      && lhs.point.0 == rhs.point.0
      && lhs.point.1 == rhs.point.1
      && lhs.fontSize == rhs.fontSize
      && lhs.color == rhs.color
  }

  public func draw(in area: DrawingArea) {
    let target = area.point(point.0, point.1)
    var origin = target
    if let textPosition {
      origin = area.point(textPosition.0, textPosition.1)
      arrowProps?.draw(on: area.context, from: origin, to: target)
    }
    area.context.text(
      text, x: origin.x, y: origin.y,
      style: TextStyle(fontFamily: area.style.fontFamily, fontSize: fontSize, color: color))
  }
}

// MARK: - ArrowProps

/// Properties for annotation arrows.
public struct ArrowProps: Equatable, Sendable {
  /// The arrow style.
  public var arrowStyle: ArrowStyle
  /// Arrow color.
  public var color: Color
  /// Arrow line width.
  public var lineWidth: Double

  /// Creates arrow properties.
  public init(
    arrowStyle: ArrowStyle = .simple,
    color: Color = .black,
    lineWidth: Double = 1.0
  ) {
    self.arrowStyle = arrowStyle
    self.color = color
    self.lineWidth = lineWidth
  }
}

// MARK: - ArrowStyle

/// Visual styles for annotation arrows.
public enum ArrowStyle: Sendable, Equatable {
  /// A straight line with an open arrowhead.
  case simple
  /// A curved line with a filled arrowhead.
  case fancy
  /// A filled triangle, wide at the text and pointed at the target.
  case wedge
}
