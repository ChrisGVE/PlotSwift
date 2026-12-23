//
//  PickOutsideTests.swift
//  PlotSwiftTests
//
//  Finding marks that code outside PlotSwift draws, and a comparison of what is found
//  with the paint of the PNG export. PlotSwift is imported without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

@Suite("Finding marks that outside code draws")
struct PickOutsideTests {

  /// Draws by a closure.
  private final class Drawn: Artist {
    var label: String?
    var zorder = 1.0
    var isVisible = true
    var alpha = 1.0
    let body: (DrawingArea) -> Void
    init(_ body: @escaping (DrawingArea) -> Void) { self.body = body }
    func draw(in area: DrawingArea) { body(area) }
  }

  private func draw(_ body: @escaping (DrawingArea) -> Void) -> (Drawn, DrawingContext, Figure) {
    let figure = Figure(width: 200, height: 200)
    let artist = Drawn(body)
    figure.addArtist(artist)
    return (artist, figure.makeDrawingContext(), figure)
  }

  @Test("items are named by range and by place")
  func items() {
    let (artist, context, _) = draw { area in
      for i in 0..<3 {
        area.item(i) {
          area.context.rect(Double(i) * 50, 0, 40, 40)
          area.context.fillPath()
        }
      }
      area.context.rect(0, 100, 200, 50)
      area.context.fillPath()
      area.item(10, at: CGPoint(x: 0, y: 125))
      area.item(11, at: CGPoint(x: 200, y: 125))
    }
    expect(context.pick(at: CGPoint(x: 110, y: 20)), artist, item: 2)
    #expect(context.pick(at: CGPoint(x: 45, y: 20)) == nil)
    expect(context.pick(at: CGPoint(x: 90, y: 125)), artist, item: 10)
    expect(context.pick(at: CGPoint(x: 110, y: 125)), artist, item: 11)
  }

  @Test("what is drawn on the context without an artist is not found, and clear forgets all")
  func context() {
    let context = DrawingContext()
    context.rect(0, 0, 100, 100)
    context.fillPath()
    #expect(context.pick(at: CGPoint(x: 50, y: 50)) == nil)
    let axes = Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
    axes.axhspan(ymin: 0, ymax: 1)
    axes.render(to: context)
    #expect(context.pick(at: CGPoint(x: 200, y: 150)) != nil)
    context.clear()
    #expect(context.pick(at: CGPoint(x: 200, y: 150)) == nil)
  }

  #if canImport(ImageIO)
    /// Drawings that use every command, transform and clip.
    static let drawings: [(String, @Sendable (DrawingContext) -> Void)] = [
      ("nested transforms", {
        $0.translate(100, 60)
        $0.rotate(.pi / 5)
        $0.scale(3, 3)
        $0.setStrokeWidth(2)
        $0.rect(-10, -5, 20, 10)
        $0.strokePath()
        $0.drawMarker(style: .triangleUp, x: 0, y: 25, size: 12)
        $0.popTransform()
        $0.circle(cx: -60, cy: 0, r: 12)
        $0.fillPath()
      }),
      ("nested clips", {
        $0.saveState()
        $0.clipRect(20, 20, 100, 100)
        $0.rotate(0.3)
        $0.clipRect(60, 0, 100, 100)
        $0.rect(0, 0, 200, 200)
        $0.fillPath()
        $0.popTransform()
        $0.restoreState()
        $0.rect(150, 150, 30, 30)
        $0.fillPath()
      }),
      ("curves and arcs", {
        $0.setStrokeWidth(9)
        $0.moveTo(20, 180)
        $0.curveTo(cp1x: 20, cp1y: 20, cp2x: 180, cp2y: 180, x: 180, y: 20)
        $0.strokePath()
        $0.moveTo(20, 20)
        $0.quadCurveTo(cpx: 100, cpy: 100, x: 20, y: 120)
        $0.closePath()
        $0.fillAndStrokePath()
        $0.arc(cx: 150, cy: 150, r: 30, startAngle: 0, endAngle: 4)
        $0.fillPath()
      }),
      ("sharp corners", {
        $0.setStrokeWidth(12)
        $0.moveTo(20, 60)
        $0.lineTo(100, 100)
        $0.lineTo(20, 140)
        $0.strokePath()
        $0.setStrokeWidth(1)
        $0.drawMarker(style: .star, x: 150, y: 60, size: 60)
        $0.drawMarker(style: .plus, x: 150, y: 150, size: 40)
      }),
    ]

    @Test("a point is found exactly where the PNG export has paint", arguments: 0..<drawings.count)
    func agreesWithThePNG(index: Int) throws {
      let (name, body) = Self.drawings[index]
      let (_, context, figure) = draw {
        $0.context.setFillColor(.black)
        $0.context.setStrokeColor(.black)
        body($0.context)
      }
      let image = try Bitmap(try #require(figure.renderToPNG()))
      var painted = 0
      for y in 0..<200 {
        for x in 0..<200 {
          let level = image.level(x, y)
          let found = context.pick(at: CGPoint(x: Double(x) + 0.5, y: Double(y) + 0.5), radius: 0)
          // Pixels on an edge are neither black nor white, and the tip of a sharp
          // corner can be too thin to show.
          if level < 3 { painted += 1 }
          if level < 3 && found == nil || image.isBlank(around: x, y) && found != nil {
            Issue.record("\(name): x \(x), y \(y), level \(level), found \(found != nil)")
            return
          }
        }
      }
      #expect(painted > 1000, "\(name)")
    }
  #endif
}

#if canImport(ImageIO)
  import ImageIO

  /// The pixels of a PNG file in grey.
  private struct Bitmap {
    private var bytes: [UInt8]
    private let width: Int

    init(_ png: Data) throws {
      let source = try #require(CGImageSourceCreateWithData(png as CFData, nil))
      let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
      width = image.width
      bytes = [UInt8](repeating: 0, count: image.width * image.height)
      let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
        let context = CGContext(
          data: buffer.baseAddress, width: image.width, height: image.height,
          bitsPerComponent: 8, bytesPerRow: image.width, space: CGColorSpaceCreateDeviceGray(),
          bitmapInfo: CGImageAlphaInfo.none.rawValue)
        context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return context != nil
      }
      #expect(drawn)
    }

    func level(_ x: Int, _ y: Int) -> UInt8 { bytes[y * width + x] }

    /// Whether the pixel and those that touch it are white.
    func isBlank(around x: Int, _ y: Int) -> Bool {
      (max(y - 1, 0)...min(y + 1, bytes.count / width - 1)).allSatisfy { row in
        (max(x - 1, 0)...min(x + 1, width - 1)).allSatisfy { level($0, row) > 252 }
      }
    }
  }
#endif
