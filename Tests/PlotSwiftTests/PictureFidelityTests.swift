//
//  PictureFidelityTests.swift
//  PlotSwiftTests
//
//  Plots draw the picture of their original (GitHub issue #8).
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import Testing

@testable import PlotSwift

private func makeAxes() -> Axes {
  Axes(plotArea: PlotArea(bounds: CGRect(x: 0, y: 0, width: 400, height: 300)))
}

private func commands(_ axes: Axes) -> [DrawingCommand] {
  let context = DrawingContext()
  axes.render(to: context)
  return context.commands
}

private func svg(_ axes: Axes) -> String {
  let context = DrawingContext()
  axes.render(to: context)
  return context.renderToSVG(size: CGSize(width: 400, height: 300))
}

/// The value of `attribute` in every SVG element that starts with `element`.
private func values(_ attribute: String, of element: String, in svg: String) -> [String] {
  svg.components(separatedBy: "\n").filter { $0.contains("<\(element) ") }.compactMap { line in
    guard let start = line.range(of: " \(attribute)=\"") else { return nil }
    return String(line[start.upperBound...].prefix { $0 != "\"" })
  }
}

#if canImport(ImageIO)
  import ImageIO

  /// Red, green and blue (0 to 255) of one point of the PNG export.
  private func pixel(_ axes: Axes, x: Double, y: Double) throws -> [Int] {
    let context = DrawingContext()
    axes.render(to: context)
    let png = try #require(context.renderToPNG(size: CGSize(width: 400, height: 300)))
    let source = try #require(CGImageSourceCreateWithData(png as CFData, nil))
    let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    var bytes = [UInt8](repeating: 0, count: 4)
    let sRGB = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let bitmap = try #require(
      CGContext(
        data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
        space: sRGB,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    bitmap.draw(image, in: CGRect(x: -x, y: y - 299, width: 400, height: 300))
    return bytes.prefix(3).map(Int.init)
  }
#endif

@Suite("Step placement")
struct StepPictureTests {

  @Test("pre takes the new value at the start of each interval, as matplotlib's steps-pre")
  func pre() {
    let series = makeAxes().step([1, 2, 3], [10, 20, 30], where: .pre)
    #expect(series.x == [1, 1, 2, 2, 3])
    #expect(series.y == [10, 20, 20, 30, 30])
  }

  @Test("pre and post draw different lines")
  func different() {
    let pre = makeAxes().step([1, 2, 3], [10, 20, 30], where: .pre)
    let post = makeAxes().step([1, 2, 3], [10, 20, 30], where: .post)
    #expect(pre.x != post.x || pre.y != post.y)
  }
}

@Suite("Image cells")
struct ImagePictureTests {

  private let data: [[Double]] = [[0, 1, 2], [3, 4, 5]]

  /// Filled rectangles drawn in a colour of the map.
  private func cells(_ axes: Axes) -> Int {
    let used = Set(data.flatMap { $0 }.map { ColorPalette.viridis.color(at: $0 / 5).toHex() })
    return values("fill", of: "path", in: svg(axes)).filter { used.contains($0) }.count
  }

  @Test("imshow draws one rectangle per value")
  func imshow() {
    let ax = makeAxes()
    ax.imshow(data)
    #expect(cells(ax) == 6)
  }

  @Test("pcolormesh draws one rectangle per value, and its limits cover the mesh")
  func pcolormesh() {
    let ax = makeAxes()
    ax.pcolormesh(x: [0, 1, 2, 4], y: [0, 1, 3], data)
    #expect(cells(ax) == 6)
    let limits = ax.effectiveLimits()
    #expect(limits.xRange.min <= 0 && limits.xRange.max >= 4)
    #expect(limits.yRange.min <= 0 && limits.yRange.max >= 3)
  }

  @Test("a missing value leaves its cell empty")
  func missingValue() {
    let image = makeAxes()
    image.imshow([[0, .nan], [1, 2]])
    #expect(image.effectiveLimits().xRange.max >= 2)
    let context = DrawingContext()
    image.render(to: context)
    #expect(!context.renderToSVG(size: CGSize(width: 400, height: 300)).contains("nan"))

    let map = makeAxes()
    map.heatmap([[.nan, 0], [1, 2]], annotate: true)
    #expect(map.heatmapData[0].vmin == 0 && map.heatmapData[0].vmax == 2)
    #expect(!svg(map).contains("nan"))
  }

  @Test("a value that is not finite leaves its cell empty, also when all others are equal",
    arguments: [Double.nan, .infinity, -.infinity])
  func emptyCell(value: Double) {
    let data = [[value, 1], [1, 1]]
    let image = makeAxes()
    image.imshow(data)
    let mesh = makeAxes()
    mesh.pcolormesh(x: [0, 1, 2], y: [0, 1, 2], data)
    let map = makeAxes()
    map.heatmap(data)
    let first = ColorPalette.viridis.colors[0].toHex()
    for ax in [image, mesh, map] {
      #expect(values("fill", of: "path", in: svg(ax)).filter { $0 == first }.count == 3)
    }
  }

  #if canImport(ImageIO)
    @Test("the PNG shows the colour of each value in its cell")
    func png() throws {
      let ax = makeAxes()
      ax.imshow(data)
      let limits = ax.effectiveLimits()
      let transform = AxesTransform(
        limits: limits, xScale: .linear, yScale: .linear,
        pixelBounds: ax.layout.area.plotRect)
      for (row, line) in data.enumerated() {
        for (column, value) in line.enumerated() {
          // Off centre, to stay clear of the grid and the ticks.
          let (x, y) = transform.dataToPixel(x: Double(column) + 0.3, y: 1.3 - Double(row))
          let expected = ColorPalette.viridis.color(at: value / 5)
          let drawn = try pixel(ax, x: x.rounded(), y: y.rounded())
          for (a, b) in zip(drawn, [expected.red, expected.green, expected.blue]) {
            #expect(abs(a - Int((b * 255).rounded())) <= 1, "row \(row), column \(column)")
          }
        }
      }
    }
  #endif
}

@Suite("Box plot whiskers")
struct WhiskerPictureTests {

  /// Quartiles 2.5, 4 and 5.5; whiskers to 1 and 6; 100 is an outlier.
  private func boxes() -> Axes {
    let ax = makeAxes()
    ax.boxplot([[1, 2, 3, 4, 5, 6, 100]])
    return ax
  }

  @Test("whiskers reach the last point within 1.5 IQR, with caps half as wide as the box")
  func geometry() {
    let lines = boxes().dataSeries.filter { $0.seriesType == .line }
    #expect(lines.map(\.x) == [[1, 1], [0.875, 1.125], [1, 1], [0.875, 1.125]])
    #expect(lines.map(\.y) == [[2.5, 1], [1, 1], [5.5, 6], [6, 6]])
  }

  @Test("a whisker never ends inside the box")
  func clamped() {
    let low = makeAxes()
    low.boxplot([[-100, 10, 11, 12]])
    let high = makeAxes()
    high.boxplot([[100, 10, 11, 12]])
    // Quartiles -17.5 and 11.25; 10.75 and 34.
    #expect(low.dataSeries.filter { $0.seriesType == .line }.map(\.y)
      == [[-17.5, -17.5], [-17.5, -17.5], [11.25, 12], [12, 12]])
    #expect(high.dataSeries.filter { $0.seriesType == .line }.map(\.y)
      == [[10.75, 10], [10, 10], [34, 34], [34, 34]])
  }

  #if canImport(ImageIO)
    @Test("a whisker is visible between the box and its end")
    func visible() throws {
      let ax = makeAxes()
      ax.boxplot([[1, 2, 3, 4, 5]])
      let transform = AxesTransform(
        limits: ax.effectiveLimits(), xScale: .linear, yScale: .linear,
        pixelBounds: ax.layout.area.plotRect)
      for value in [1.4, 4.6] {
        let (x, y) = transform.dataToPixel(x: 1, y: value)
        // The line is one point wide and may fall between two columns of pixels.
        let darkest = try [-1.0, 0, 1].map { try pixel(ax, x: x.rounded() + $0, y: y.rounded())[0] }
        #expect(darkest.min()! < 140, "no line at \(value)")
      }
    }
  #endif
}

@Suite("Marker paint")
struct MarkerPictureTests {

  @Test("an opacity is applied once, to the fill and the edge")
  func opacity() {
    let ax = makeAxes()
    ax.scatter([1, 2], [1, 2], color: .blue, alpha: 0.5)
    let drawn = svg(ax)
    #expect(values("fill-opacity", of: "circle", in: drawn) == ["0.5", "0.5"])
    #expect(values("stroke-opacity", of: "circle", in: drawn) == ["0.5", "0.5"])
  }

  @Test("scatter markers have an edge of their own colour")
  func scatterEdge() {
    let ax = makeAxes()
    ax.scatter([1, 2], [1, 2], color: .red)
    #expect(values("stroke", of: "circle", in: svg(ax)) == ["#FF0000", "#FF0000"])
  }

  @Test("line markers have a solid edge of width 1 in the colour of the line")
  func lineEdge() {
    for lineStyle in [LineStyle.none, .dashed] {
      let ax = makeAxes()
      ax.plot([1, 2], [1, 2], color: .red, lineStyle: lineStyle, lineWidth: 4, marker: .circle)
      let drawn = svg(ax)
      #expect(values("stroke", of: "circle", in: drawn) == ["#FF0000", "#FF0000"])
      #expect(values("stroke-width", of: "circle", in: drawn) == ["1.0", "1.0"])
      #expect(values("stroke-dasharray", of: "circle", in: drawn).isEmpty)
    }
  }
}

@Suite("Colour values")
struct ColorValueTests {

  @Test(
    "a continuous map gives the original colour at 256 points",
    arguments: [
      (ColorPalette.viridis, ColorMapReference.viridis),
      (ColorPalette.plasma, ColorMapReference.plasma),
      (ColorPalette.magma, ColorMapReference.magma),
      (ColorPalette.inferno, ColorMapReference.inferno),
      (ColorPalette.coolwarm, ColorMapReference.coolwarm),
    ])
  func continuousMap(palette: ColorPalette, reference: [Int]) {
    let drawn = (0..<256).flatMap { i -> [Int] in
      let color = palette.color(at: Double(i) / 255)
      return [color.red, color.green, color.blue].map { Int(($0 * 255).rounded()) }
    }
    #expect(drawn == reference)
  }

  @Test("the key colours of a continuous map lie evenly on it")
  func keyColors() {
    let palette = ColorPalette.coolwarm
    for (i, color) in palette.colors.enumerated() {
      #expect(palette.color(at: Double(i) / 15) == color)
    }
  }

  @Test("a colour is an sRGB colour, as in SVG")
  func colorSpace() throws {
    let color = try #require(Color(hex: "#3B4CC0")).cgColor
    #expect(color.colorSpace?.name == CGColorSpace.sRGB)
  }

  #if canImport(ImageIO)
    @Test("the PNG shows the colour that was asked for", arguments: ["#808080", "#008000", "#3B4CC0"])
    func pngColor(hex: String) throws {
      let color = try #require(Color(hex: hex))
      let ax = makeAxes()
      ax.bar([1], [1], color: color, edgeColor: color)
      let rect = ax.layout.area.plotRect
      let drawn = try pixel(ax, x: rect.midX.rounded(), y: rect.midY.rounded())
      let shown = Color(
        red: Double(drawn[0]) / 255, green: Double(drawn[1]) / 255, blue: Double(drawn[2]) / 255)
      #expect(shown.toHex() == hex)
    }
  #endif

  @Test("a missing value has no colour")
  func missingValue() {
    #expect(ColorPalette.viridis.color(at: .nan) == .clear)
    #expect(ColorPalette.tab10.color(at: .nan) == .clear)
  }

  @Test(
    "named colours have the values of CSS",
    arguments: [
      ("green", "#008000"), ("orange", "#FFA500"), ("purple", "#800080"),
      ("brown", "#A52A2A"), ("pink", "#FFC0CB"), ("gray", "#808080"),
      ("lightgray", "#D3D3D3"), ("darkgray", "#A9A9A9"),
    ])
  func named(name: String, hex: String) {
    #expect(Color(name: name)?.toHex() == hex)
  }

  @Test("toHex rounds to the nearest of 256 steps, as matplotlib's to_hex")
  func rounding() {
    #expect(Color(red: 0.5, green: 0.999, blue: 0.001).toHex() == "#80FF00")
    #expect(Color(red: 1, green: 0, blue: 0, alpha: 0.5).toHex(includeAlpha: true) == "#FF000080")
  }
}

@Suite("Turned y label")
struct YLabelPictureTests {

  /// The transform in force where `text` is drawn.
  private func transform(of text: String, in axes: Axes) -> CGAffineTransform? {
    var stack: [CGAffineTransform] = [.identity]
    for command in commands(axes) {
      switch command {
      case .pushTransform(let transform): stack.append(transform.concatenating(stack.last!))
      case .popTransform: stack.removeLast()
      case .text(text, _, _, _): return stack.last
      default: break
      }
    }
    return nil
  }

  @Test("the label reads upwards, on both sides of twin axes")
  func readsUpwards() throws {
    let ax = makeAxes()
    ax.plot([0, 1], [0, 1])
    ax.setYLabel("left")
    let twin = ax.twinx()
    twin.setYLabel("right")
    for label in ["left", "right"] {
      let turned = try #require(transform(of: label, in: ax))
      // The direction of writing points up, which is towards smaller y.
      #expect(abs(turned.a) < 1e-9 && abs(turned.b + 1) < 1e-9)
    }
  }

  @Test("the label is halfway up the plot")
  func centred() throws {
    let ax = makeAxes()
    ax.setYLabel("left")
    let drawn = commands(ax).compactMap { command -> CGPoint? in
      guard case .text("left", let x, let y, _) = command else { return nil }
      return CGPoint(x: x, y: y)
    }
    let point = try #require(drawn.first)
    let turned = try #require(transform(of: "left", in: ax))
    #expect(abs(point.applying(turned).y - ax.layout.area.plotRect.midY) < 1e-9)
  }
}
