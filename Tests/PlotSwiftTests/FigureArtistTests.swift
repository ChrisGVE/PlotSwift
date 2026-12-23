//
//  FigureArtistTests.swift
//  PlotSwiftTests
//
//  Artists of a figure, outside any axes.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

@Suite("Artists of a figure")
struct FigureArtistTests {

  /// A band across the middle of the figure, over one filled axes.
  private func makeFigure() -> (figure: Figure, band: ReferenceSpan) {
    let figure = Figure(width: 400, height: 200)
    figure.addAxes().axhspan(ymin: 0, ymax: 1, color: .blue, alpha: 1)
    let band = ReferenceSpan(axis: .horizontal(yMin: 0.25, yMax: 0.5), color: .red, alpha: 1)
    figure.addArtist(band)
    return (figure, band)
  }

  /// The places of the red band and of the blue one of the axes in the SVG.
  private func places(_ figure: Figure) throws -> (red: String.Index, blue: String.Index) {
    let svg = figure.renderToSVG()
    return (
      try #require(svg.range(of: "#FF0000")).lowerBound,
      try #require(svg.range(of: "#0000FF")).lowerBound
    )
  }

  @Test("positions are fractions of the figure, from the bottom left")
  func positions() {
    let (figure, _) = makeFigure()
    // The lower quarter boundary is at y = 150, the middle at y = 100.
    #expect(figure.renderToSVG().contains("M0.0,100.0 h400.0 v50.0 h-400.0 Z"))
  }

  @Test("an artist is drawn over the axes, or under them with an order below 0")
  func order() throws {
    let (figure, band) = makeFigure()
    var drawn = try places(figure)
    #expect(drawn.red > drawn.blue)
    band.zorder = -1
    drawn = try places(figure)
    #expect(drawn.red < drawn.blue)
    // The background of the figure stays below everything.
    let commands = figure.renderToSVG().components(separatedBy: "\n")
    let background = try #require(commands.firstIndex { $0.contains("h400.0 v200.0") })
    let red = try #require(commands.firstIndex { $0.contains("#FF0000") })
    #expect(background < red)
  }

  @Test("visibility, opacity and removal work as on an axes, also for groups")
  func appearance() {
    let (figure, band) = makeFigure()
    band.alpha = 0.5
    #expect(figure.renderToSVG().contains("fill=\"#FF0000\" fill-opacity=\"0.5\""))
    band.isVisible = false
    #expect(!figure.renderToSVG().contains("#FF0000"))
    band.isVisible = true
    #expect(figure.removeArtist(band) && !figure.removeArtist(band))
    #expect(!figure.renderToSVG().contains("#FF0000") && figure.artists.isEmpty)

    let group = ArtistGroup([band])
    figure.addArtist(group)
    #expect(figure.renderToSVG().contains("#FF0000"))
    #expect(figure.removeArtist(band) && figure.artists.count == 1)
  }

  @Test("the parts of a group can lie on both sides of the axes")
  func groupAroundTheAxes() throws {
    let (figure, band) = makeFigure()
    figure.removeArtist(band)
    band.zorder = -1
    figure.addArtist(ArtistGroup([band, Annotation(text: "over", point: (0.5, 0.5))]))
    let svg = figure.renderToSVG()
    let blue = try #require(svg.range(of: "#0000FF")).lowerBound
    #expect(try places(figure).red < blue)
    #expect(try #require(svg.range(of: ">over<")).lowerBound > blue)
  }

  @Test("text on the figure has the font of its style")
  func style() {
    let figure = Figure(width: 400, height: 200)
    figure.addArtist(Annotation(text: "note", point: (0.5, 0.5)))
    #expect(figure.renderToSVG().contains("font-family=\"\(PlotStyle.default.fontFamily)\""))
  }

  #if canImport(ImageIO)
    @Test("the PNG export shows them")
    func png() {
      let (figure, band) = makeFigure()
      let with = figure.renderToPNG()
      band.isVisible = false
      #expect(with != nil && figure.renderToPNG() != with)
    }
  #endif
}
