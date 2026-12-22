//
//  SVGRenderTests.swift
//  PlotSwiftTests
//
//  Checks that the SVG export follows the drawing rules of the PNG and PDF exports.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Testing

@testable import PlotSwift

@Suite("SVG export")
struct SVGRenderTests {

  /// The SVG elements written for the commands that `draw` records.
  private func elements(_ draw: (DrawingContext) -> Void) -> [String] {
    let ctx = DrawingContext()
    draw(ctx)
    let lines = ctx.renderToSVG(size: CGSize(width: 200, height: 100)).split(separator: "\n")
    // Skip the XML header, the <svg> tag and the background; drop the closing tag.
    return lines.dropFirst(3).dropLast().map(String.init)
  }

  @Test("y grows downwards, as in the PNG export")
  func orientation() {
    let written = elements { ctx in
      ctx.moveTo(1, 10)
      ctx.lineTo(2, 20)
      ctx.strokePath()
      ctx.rect(5, 30, 7, 8)
      ctx.fillPath()
      ctx.text("a", x: 3, y: 40, style: TextStyle())
      ctx.drawMarker(style: .circle, x: 4, y: 50, size: 6)
    }
    #expect(written[0].contains("M1.0,10.0 L2.0,20.0"))
    #expect(written[1].contains("M5.0,30.0 h7.0 v8.0"))
    #expect(written[2].contains("y=\"40.0\""))
    #expect(written[3].contains("cy=\"50.0\""))
  }

  @Test("stroking does not fill and filling does not stroke")
  func strokeAndFillAreSeparate() {
    let written = elements { ctx in
      ctx.setFillColor(.red)
      ctx.setStrokeColor(.blue)
      ctx.rect(0, 0, 10, 10)
      ctx.strokePath()
      ctx.rect(0, 0, 10, 10)
      ctx.fillPath()
      ctx.rect(0, 0, 10, 10)
      ctx.fillAndStrokePath()
    }
    #expect(written.count == 3)
    #expect(written[0].contains("fill=\"none\"") && written[0].contains("stroke=\"#0000FF\""))
    #expect(written[1].contains("fill=\"#FF0000\"") && !written[1].contains("stroke"))
    #expect(written[2].contains("fill=\"#FF0000\"") && written[2].contains("stroke=\"#0000FF\""))
  }

  @Test("shapes added before one paint command form a single path")
  func shapesShareAPath() {
    let written = elements { ctx in
      ctx.rect(0, 0, 10, 10)
      ctx.ellipse(cx: 5, cy: 5, rx: 3, ry: 2)
      ctx.setFillColor(.red)
      ctx.fillPath()
    }
    #expect(written.count == 1)
    #expect(written[0].contains("fill=\"#FF0000\""))
  }

  @Test("restoreState brings back color, width, dash and alpha")
  func stateIsRestored() {
    let written = elements { ctx in
      ctx.saveState()
      ctx.setStrokeColor(.red)
      ctx.setStrokeWidth(9)
      ctx.setStrokeStyle(.dashed)
      ctx.setAlpha(0.5)
      ctx.restoreState()
      ctx.moveTo(0, 0)
      ctx.lineTo(1, 1)
      ctx.strokePath()
    }
    #expect(written[0].contains("stroke=\"#000000\" stroke-width=\"1.0\"/>"))
  }

  @Test("transforms are nested outermost first and also apply to markers")
  func transforms() {
    let written = elements { ctx in
      ctx.translate(10, 20)
      ctx.scale(2, 3)
      ctx.drawMarker(style: .square, x: 0, y: 0, size: 4)
      ctx.popTransform()
      ctx.popTransform()
      ctx.drawMarker(style: .square, x: 0, y: 0, size: 4)
    }
    #expect(
      written[0].contains(
        "transform=\"matrix(1.0,0.0,0.0,1.0,10.0,20.0) matrix(2.0,0.0,0.0,3.0,0.0,0.0)\""))
    #expect(!written[1].contains("transform"))
  }

  @Test("a clip ends with the state it was set in, and nested clips intersect")
  func clips() {
    let written = elements { ctx in
      ctx.clipRect(0, 0, 50, 50)
      ctx.saveState()
      ctx.clipRect(20, 20, 50, 50)
      ctx.text("inner", x: 0, y: 0, style: TextStyle())
      ctx.restoreState()
      ctx.text("outer", x: 0, y: 0, style: TextStyle())
      ctx.resetClip()
      ctx.text("free", x: 0, y: 0, style: TextStyle())
    }
    #expect(written[1].contains("<clipPath id=\"clip2\" clip-path=\"url(#clip1)\">"))
    #expect(written[2].hasPrefix("<g clip-path=\"url(#clip2)\">"))
    #expect(written[3].hasPrefix("<g clip-path=\"url(#clip1)\">"))
    #expect(written[4].hasPrefix("<text"))
  }

  @Test("a path that is never stroked or filled stays invisible")
  func unpaintedPath() {
    let written = elements { $0.rect(0, 0, 10, 10) }
    #expect(written.count == 1)
    #expect(written[0].contains("fill=\"none\" stroke=\"none\""))
  }
}
