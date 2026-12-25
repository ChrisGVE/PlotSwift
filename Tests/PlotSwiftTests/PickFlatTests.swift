//
//  PickFlatTests.swift
//  PlotSwiftTests
//
//  Under a transform that leaves no area nothing is drawn, and nothing is found.
//  PlotSwift is imported without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

/// Draws by a closure.
private final class Drawn: Artist {
  var label: String?
  var zorder = 1.0
  var isVisible = true
  var alpha = 1.0
  private let body: (DrawingArea) -> Void
  init(_ body: @escaping (DrawingArea) -> Void) { self.body = body }
  func draw(in area: DrawingArea) { body(area) }
}

@Suite("Marks under a transform without an area")
struct PickFlatTests {

  /// The drawing of a figure of 200 by 200 points with one artist, and its PNG export.
  private func draw(_ body: @escaping (DrawingContext) -> Void) -> (DrawingContext, Data?) {
    let figure = Figure(width: 200, height: 200)
    figure.addArtist(Drawn { body($0.context) })
    return (figure.makeDrawingContext(), figure.renderToPNG())
  }

  /// How many points of a grid over the figure have something on them.
  private func hits(_ context: DrawingContext) -> Int {
    stride(from: 0.0, to: 200, by: 4).reduce(0) { count, y in
      count + stride(from: 0.0, to: 200, by: 4).filter { x in
        context.pick(at: CGPoint(x: x, y: y)) != nil
      }.count
    }
  }

  /// A filled shape, an outline and a marker around the origin.
  private static let marks: @Sendable (DrawingContext) -> Void = {
    $0.setStrokeWidth(4)
    $0.rect(-50, -50, 100, 100)
    $0.fillAndStrokePath()
    $0.moveTo(-50, 0)
    $0.lineTo(50, 0)
    $0.strokePath()
    $0.drawMarker(style: .square, x: 0, y: 0, size: 20)
  }

  static let flat = [
    CGAffineTransform(scaleX: 0, y: 1), CGAffineTransform(scaleX: 1, y: 0),
    CGAffineTransform(a: 1, b: 1, c: 1, d: 1, tx: 0, ty: 0),
  ]

  @Test("removing the clip brings nothing back", arguments: 0..<flat.count)
  func resetClip(index: Int) {
    let (context, png) = draw {
      $0.translate(100, 100)
      $0.pushTransform(Self.flat[index])
      $0.resetClip()
      Self.marks($0)
      $0.scale(2, 2)
      $0.resetClip()
      Self.marks($0)
    }
    #expect(png == draw { _ in }.1, "nothing is drawn")
    #expect(hits(context) == 0)
  }

  @Test("marks are found again after the transform, and where a clip was removed")
  func afterwards() {
    let (context, _) = draw {
      $0.translate(100, 100)
      $0.scale(0, 1)
      $0.resetClip()
      $0.popTransform()
      Self.marks($0)
    }
    #expect(context.pick(at: CGPoint(x: 60, y: 60)) != nil)
    let (unclipped, _) = draw {
      $0.clipRect(0, 0, 1, 1)
      $0.resetClip()
      $0.translate(100, 100)
      Self.marks($0)
    }
    #expect(unclipped.pick(at: CGPoint(x: 60, y: 60)) != nil)
  }
}
