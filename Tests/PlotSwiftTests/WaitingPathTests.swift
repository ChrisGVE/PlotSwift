//
//  WaitingPathTests.swift
//  PlotSwiftTests
//
//  What is drawn while a path waits to be painted: every export shows the same. PlotSwift
//  is imported without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

@Suite("Something drawn while a path waits")
struct WaitingPathTests {

  private func png(_ body: (DrawingContext) -> Void) -> Data? {
    let context = DrawingContext()
    body(context)
    return context.renderToPNG(size: CGSize(width: 200, height: 200))
  }

  /// The lines of the SVG export, but for the definitions of clips.
  private func svg(_ body: (DrawingContext) -> Void) -> [String] {
    let context = DrawingContext()
    body(context)
    return context.renderToSVG(size: CGSize(width: 200, height: 200))
      .components(separatedBy: "\n").filter { !$0.contains("<defs>") }
  }

  /// Transforms under which something is drawn, the last two of them without an area.
  static let transforms: [CGAffineTransform] = [
    .identity, CGAffineTransform(translationX: 30, y: 10), CGAffineTransform(scaleX: 2, y: 0.5),
    CGAffineTransform(rotationAngle: .pi / 2).translatedBy(x: 20, y: -120),
    CGAffineTransform(scaleX: 0, y: 1),
    CGAffineTransform(rotationAngle: 1).scaledBy(x: 1, y: 0).rotated(by: 0.3),
  ]

  /// Marks that do not touch the path of the tests.
  static let marks: [(name: String, draw: @Sendable (DrawingContext) -> Void)] = [
    ("circle", { $0.drawMarker(style: .circle, x: 60, y: 50, size: 12) }),
    ("plus", { $0.drawMarker(style: .plus, x: 60, y: 50, size: 12) }),
    ("text", { $0.text("mark", x: 60, y: 50) }),
  ]

  /// Paints a triangle, with `mark` drawn between its first and its second edge.
  private func triangle(_ context: DrawingContext, mark: (DrawingContext) -> Void = { _ in }) {
    context.setFillColor(.red)
    context.moveTo(110, 110)
    context.lineTo(190, 120)
    mark(context)
    context.lineTo(130, 190)
    context.closePath()
    context.fillAndStrokePath()
  }

  @Test("a mark is painted alone, and the path goes on afterwards", arguments: transforms)
  func markBetween(transform: CGAffineTransform) {
    for (name, draw) in Self.marks {
      // The transform holds for the mark alone.
      let inside: (DrawingContext) -> Void = {
        $0.pushTransform(transform)
        draw($0)
        $0.popTransform()
      }
      let mixed: (DrawingContext) -> Void = { triangle($0, mark: inside) }
      let apart: (DrawingContext) -> Void = {
        $0.setFillColor(.red)
        inside($0)
        triangle($0)
      }
      #expect(png(mixed) == png(apart), "\(name)")
      #expect(svg(mixed) == svg(apart), "\(name)")
      let isFlat = Self.transforms.suffix(2).contains(transform)
      if name != "text" || !isFlat { #expect((png(mixed) == png { triangle($0) }) == isFlat) }
    }
  }

  @Test("so it does when the path is under the same transform", arguments: transforms.dropLast(2))
  func markUnderTheSameTransform(transform: CGAffineTransform) {
    for (name, draw) in Self.marks {
      func shape(_ context: DrawingContext, mark: (DrawingContext) -> Void) {
        context.pushTransform(transform)
        context.rect(10, 80, 40, 30)
        mark(context)
        context.strokePath()
      }
      let mixed = png { shape($0, mark: draw) }
      let apart = png {
        $0.pushTransform(transform)
        draw($0)
        $0.popTransform()
        shape($0) { _ in }
      }
      #expect(mixed == apart, "\(name)")
    }
  }

  @Test("a path that nothing paints does not show in the marks beside it")
  func neverPainted() {
    for (name, draw) in Self.marks {
      let mixed = png {
        $0.rect(0, 0, 200, 200)
        draw($0)
        draw($0)
      }
      #expect(mixed == png { draw($0); draw($0) }, "\(name)")
    }
  }
}
