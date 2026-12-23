//
//  ArtistGroupTests.swift
//  PlotSwiftTests
//
//  Plots made of several parts, seen from outside the module: this file imports
//  PlotSwift without @testable.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation
import PlotSwift
import Testing

// MARK: - Helpers

/// A figure with fixed limits, so that adding a plot changes nothing but the plot.
private func makePlot() -> (figure: Figure, axes: Axes) {
  let figure = Figure(width: 400, height: 300)
  let axes = figure.addAxes()
  axes.setXLim(0, 5)
  axes.setYLim(0, 10)
  axes.plot([0, 5], [0, 10], color: .gray)
  axes.legend()
  return (figure, axes)
}

/// A plot that is one group, with the number of artists it consists of.
struct GroupPlot: Sendable, CustomTestStringConvertible {
  let testDescription: String
  let leafCount: Int
  let draw: @Sendable (Axes) -> Void

  static let all: [GroupPlot] = [
    // Box, median, two whiskers with caps, and outliers in the first.
    GroupPlot(testDescription: "boxplot", leafCount: 13) {
      $0.boxplot([[1, 2, 3, 4, 5, 6, 100], [], [1, 2, 3]], labels: ["a", "b", "c"])
    },
    GroupPlot(testDescription: "violinplot", leafCount: 4) {
      $0.violinplot([[1, 2, 3], [2, 3, 4]])
    },
    GroupPlot(testDescription: "stem", leafCount: 4) {
      $0.stem([1, 2, 3], [3, 1, 2], label: "stem")
    },
    GroupPlot(testDescription: "errorbar", leafCount: 2) {
      $0.errorbar([1, 2], [3, 4], yerr: .symmetric(1), label: "error")
    },
    // The line, then marker, line and bars for each category with values.
    GroupPlot(testDescription: "pointplot", leafCount: 7) {
      $0.pointplot(["a", "b", "c"], [[1, 2, 3], [], [2, 3, 4]], label: "points")
    },
    GroupPlot(testDescription: "quiver", leafCount: 6) {
      $0.quiver([1, 2], [1, 2], [1, 0], [0, 1])
    },
    GroupPlot(testDescription: "streamplot", leafCount: 4) {
      $0.streamplot(
        [1, 2, 3], [1, 2, 3], [[1, 1, 1], [1, 1, 1], [1, 1, 1]],
        [[-1, 1, 1], [1, 1, 1], [-1, 1, 1]])
    },
    GroupPlot(testDescription: "eventplot", leafCount: 3) { $0.eventplot([1, 2, 4]) },
    GroupPlot(testDescription: "kdeplot with a fill", leafCount: 2) {
      $0.kdeplot([1, 2, 3], fill: true, label: "density")
    },
    GroupPlot(testDescription: "scatterplot with sizes", leafCount: 3) {
      $0.scatterplot([1, 2, 3], [1, 2, 3], size: [1, 2, 3], label: "sizes")
    },
    GroupPlot(testDescription: "pcolormesh", leafCount: 4) {
      $0.pcolormesh(x: [0, 1, 2], y: [0, 1, 2], [[1, 2], [3, 4]])
    },
  ]
}

// MARK: - Tests

@Suite("Plots made of several parts")
struct GroupPlotTests {

  @Test("the plot is one entry of the list", arguments: GroupPlot.all)
  func listed(plot: GroupPlot) {
    let (_, axes) = makePlot()
    plot.draw(axes)
    #expect(axes.artists.count == 2)
    #expect(axes.artists.last is ArtistGroup)
    let leaves =
      axes.findArtists(DataSeries.self).count + axes.findArtists(BarSeries.self).count
      + axes.findArtists(FillBetween.self).count + axes.findArtists(PolygonSeries.self).count
      + axes.findArtists(ErrorBarData.self).count + axes.findArtists(ReferenceLine.self).count
    #expect(leaves == plot.leafCount + 1)
  }

  @Test("hiding and removing the group leave no trace of it", arguments: GroupPlot.all)
  func hideAndRemove(plot: GroupPlot) throws {
    let (figure, axes) = makePlot()
    let (svg, png) = (figure.renderToSVG(), figure.renderToPNG())
    plot.draw(axes)
    let drawn = figure.renderToSVG()
    #expect(drawn != svg)
    let group = try #require(axes.artists.last)
    group.isVisible = false
    #expect(figure.renderToSVG() == svg)
    #expect(figure.renderToPNG() == png)
    group.isVisible = true
    #expect(figure.renderToSVG() == drawn)
    #expect(axes.removeArtist(group))
    #expect(figure.renderToSVG() == svg)
  }

  @Test("imshow is one group with a part for each cell, and heatmap one artist")
  func image() throws {
    let (_, axes) = makePlot()
    let image = axes.imshow([[1, 2, 3], [4, .nan, 6]])
    #expect(image.parts.count == 6)
    let map = try #require(axes.heatmap([[1, 2], [3, 4]]))
    #expect(axes.artists.count == 3 && axes.artists[1] === image && axes.artists[2] === map)
  }

  @Test("a box plot has one inner group for each dataset with values")
  func boxes() {
    let (_, axes) = makePlot()
    let boxes = axes.boxplot([[1, 2, 3], [], [4, 5, 6]])
    #expect(boxes.parts.count == 2 && boxes.parts.allSatisfy { $0 is ArtistGroup })
    #expect(axes.artists.last === boxes)
  }

  @Test("the parts stay at their own depths")
  func depths() throws {
    let (figure, axes) = makePlot()
    let boxes = axes.boxplot([[1, 2, 3]], color: .red)
    let fill = axes.fillBetween([0, 1], [1, 1], color: Color(hex: "#112233"))
    let line = axes.plot([0, 1], [1, 1], color: Color(hex: "#445566"))
    line.zorder = 1.4
    func places() throws -> [String.Index] {
      let svg = figure.renderToSVG()
      // Whiskers are the black lines after the box; the frame lies between the two.
      let box = try #require(svg.range(of: "#FF0000"))
      let whisker = try #require(
        svg.range(of: "stroke=\"#000000\" stroke-width=\"1.0\"", options: .backwards))
      return [
        try #require(svg.range(of: "#112233")).lowerBound, box.lowerBound,
        try #require(svg.range(of: "#445566")).lowerBound, whisker.lowerBound,
      ]
    }
    #expect(fill.zorder < boxes.zorder)
    #expect(try places() == places().sorted())
  }

  @Test("functions of several independent layers return one artist for each")
  func separate() {
    let (_, axes) = makePlot()
    let layers = axes.stackplot([0, 1], [[1, 1], [2, 2]], labels: ["p", "q"])
    let lines = axes.lineplot([1, 2, 3], [1, 2, 3], hue: ["a", "b", "a"])
    let points = axes.scatterplot([1, 2, 3], [1, 2, 3], hue: ["a", "b", "a"], size: [1, 2, 3])
    #expect(layers.map(\.label) == ["p", "q"])
    #expect(lines.map(\.label) == ["a", "b"])
    #expect(points.map(\.label) == ["a", "b"] && points.allSatisfy { $0 is ArtistGroup })
    #expect(axes.artists.count == 7)
  }

  @Test("a plot without data returns an empty group, or nothing")
  func empty() {
    let (figure, axes) = makePlot()
    let svg = figure.renderToSVG()
    #expect(axes.boxplot([]).parts.isEmpty && axes.quiver([], [], [], []).parts.isEmpty)
    #expect(axes.kdeplot([], fill: true) == nil && axes.heatmap([]) == nil)
    #expect(axes.countplot([]) == nil && axes.lineplot([], []).isEmpty)
    #expect(figure.renderToSVG() == svg)
  }
}

@Suite("ArtistGroup")
struct ArtistGroupTests {

  private func lines() -> [DataSeries] {
    [Color.red, .blue].map { DataSeries(x: [0, 5], y: [2, 8], color: $0) }
  }

  @Test("parts can be added and removed, also from a group inside the group")
  func parts() {
    let parts = lines()
    let inner = ArtistGroup([parts[0]])
    let group = ArtistGroup()
    group.add(inner)
    group.add(parts[1], item: 3)
    #expect(group.parts.count == 2 && group.parts[0] === inner && group.parts[1] === parts[1])
    #expect(group.remove(parts[0]) && inner.parts.isEmpty)
    #expect(!group.remove(parts[0]))
    #expect(group.remove(inner) && group.parts.count == 1)
  }

  @Test("an axes removes a part of a group, and keeps the rest")
  func removePart() {
    let (figure, axes) = makePlot()
    let parts = lines()
    axes.addArtist(ArtistGroup([ArtistGroup(parts)]))
    #expect(axes.removeArtist(parts[0]))
    #expect(!axes.removeArtist(parts[0]))
    #expect(!figure.renderToSVG().contains("#FF0000"))
    #expect(figure.renderToSVG().contains("#0000FF"))
  }

  @Test("the order is the highest of the parts, and setting it sets all")
  func zorder() {
    let parts = lines()
    parts[0].zorder = 1
    parts[1].zorder = 7
    let group = ArtistGroup([ArtistGroup([parts[0]]), parts[1]])
    #expect(group.zorder == 7 && ArtistGroup().zorder == 0)
    group.zorder = 4
    #expect(parts.map(\.zorder) == [4, 4])
  }

  @Test("the label is that of the first labelled part")
  func label() {
    let parts = lines()
    let group = ArtistGroup(parts)
    #expect(group.label == nil)
    group.label = "first"
    #expect(parts.map(\.label) == ["first", nil])
    parts[0].label = nil
    parts[1].label = "second"
    #expect(group.label == "second")
    group.label = "renamed"
    #expect(parts.map(\.label) == [nil, "renamed"])
    let empty = ArtistGroup()
    empty.label = "nothing to name"
    #expect(empty.label == nil)
  }

  @Test("visibility and opacity combine with those of the parts, through all groups")
  func appearance() {
    let (figure, axes) = makePlot()
    let parts = lines()
    let inner = ArtistGroup([parts[0]])
    let group = ArtistGroup([inner, parts[1]])
    axes.addArtist(group)
    (group.alpha, inner.alpha, parts[0].alpha) = (0.5, 0.5, 0.5)
    #expect(figure.renderToSVG().contains("stroke=\"#FF0000\" stroke-opacity=\"0.125\""))
    #expect(figure.renderToSVG().contains("stroke=\"#0000FF\" stroke-opacity=\"0.5\""))
    parts[1].isVisible = false
    #expect(!figure.renderToSVG().contains("#0000FF"))
    parts[1].isVisible = true
    inner.isVisible = false
    #expect(!figure.renderToSVG().contains("#FF0000"))
    #expect(figure.renderToSVG().contains("#0000FF"))
  }

  @Test("a hidden group is not in the legend, and its limits still count")
  func hidden() {
    let figure = Figure(width: 400, height: 300)
    let axes = figure.addAxes()
    axes.legend()
    let boxes = axes.boxplot([[1, 2, 300]], labels: ["box"])
    let limits = axes.viewLimits
    #expect(figure.renderToSVG().contains(">box<"))
    boxes.isVisible = false
    #expect(!figure.renderToSVG().contains(">box<"))
    #expect(axes.viewLimits == limits && limits.yRange.max >= 300)
  }

  @Test("an artist can draw a group itself, with its opacity on top")
  func drawnByAnArtist() {
    final class Framed: Artist {
      let group: ArtistGroup
      var label: String?
      var zorder = 2.0
      var isVisible = true
      var alpha = 0.5
      init(_ group: ArtistGroup) { self.group = group }
      func draw(in area: DrawingArea) { group.draw(in: area) }
    }
    let (figure, axes) = makePlot()
    let parts = lines()
    parts[0].alpha = 0.5
    axes.addArtist(Framed(ArtistGroup(parts)))
    #expect(figure.renderToSVG().contains("stroke=\"#FF0000\" stroke-opacity=\"0.25\""))
    #expect(figure.renderToSVG().contains("stroke=\"#0000FF\" stroke-opacity=\"0.5\""))
  }
}
