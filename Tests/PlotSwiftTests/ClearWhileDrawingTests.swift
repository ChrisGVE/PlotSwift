//
//  ClearWhileDrawingTests.swift
//  PlotSwiftTests
//
//  An artist that clears the drawing it is drawn on. PlotSwift is imported without
//  @testable.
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
  func drawLegendKey(in rect: CGRect, of area: DrawingArea) { body(area) }
}

@Suite("An artist that clears the drawing")
struct ClearWhileDrawingTests {

  private static let square: (DrawingContext) -> Void = {
    $0.rect(100, 100, 50, 50)
    $0.fillPath()
  }

  /// The drawing of a figure with an axes, and `artist` over it.
  private func draw(_ artist: any Artist) -> (Figure, DrawingContext) {
    let figure = Figure(width: 400, height: 300)
    figure.addAxes().plot([1, 2], [3, 4])
    figure.addArtist(artist)
    return (figure, figure.makeDrawingContext())
  }

  /// Whether every state that the commands save is ended, and none is ended twice.
  private func isBalanced(_ context: DrawingContext) -> Bool {
    var open = 0
    for command in context.commands {
      switch command {
      case .saveState, .pushTransform: open += 1
      case .restoreState, .popTransform: open -= 1
      default: break
      }
      if open < 0 { return false }
    }
    return open == 0
  }

  @Test("the drawing goes on as an empty one")
  func empty() {
    let artist = Drawn { area in
      area.context.saveState()
      area.context.translate(20, 0)
      area.context.moveTo(0, 0)
      area.context.clear()
      Self.square(area.context)
      area.context.popTransform()
      area.context.restoreState()
    }
    let (_, context) = draw(artist)
    #expect(context.commands == [.rect(x: 100, y: 100, width: 50, height: 50), .fillPath])
    #expect(context.currentTransform == .identity)
    expect(context.pick(at: CGPoint(x: 120, y: 120)), artist, item: nil)
    #expect(context.pick(at: CGPoint(x: 200, y: 150)) == nil, "the line of the axes is gone")
  }

  @Test("states that it opens afterwards are its own to end, and end with it")
  func statesAfterwards() {
    let artist = Drawn { area in
      area.context.clear()
      area.context.translate(100, 0)
      area.context.popTransform()
      Self.square(area.context)
      area.context.translate(-100, 0)
      area.context.saveState()
    }
    let (_, context) = draw(artist)
    #expect(isBalanced(context))
    #expect(context.currentTransform == .identity)
    expect(context.pick(at: CGPoint(x: 120, y: 120)), artist, item: nil)
  }

  @Test("the items it names count from there, also around the clearing")
  func items() {
    let artist = Drawn { area in
      area.item(1) { Self.square(area.context) }
      area.item(5, at: CGPoint(x: 200, y: 200))
      area.item(2) {
        area.context.rect(0, 0, 50, 50)
        area.context.fillPath()
        area.context.clear()
        Self.square(area.context)
      }
      area.context.rect(200, 200, 50, 50)
      area.context.fillPath()
    }
    let (_, context) = draw(artist)
    expect(context.pick(at: CGPoint(x: 120, y: 120)), artist, item: 2)
    expect(context.pick(at: CGPoint(x: 220, y: 220)), artist, item: nil, "no place is left")
  }

  @Test("a part that clears leaves the parts drawn after it")
  func parts() {
    let clearing = Drawn { $0.context.clear() }
    let marked = Drawn { Self.square($0.context) }
    let group = ArtistGroup([clearing])
    group.add(marked, item: 4)
    // On the list of the figure, and drawn by an artist that owns the group and then
    // opens and ends a state of its own.
    let owner = Drawn { area in
      area.context.translate(9, 9)
      group.draw(in: area)
      area.context.popTransform()
      area.context.translate(100, 0)
      area.context.popTransform()
      area.context.rect(0, 0, 50, 50)
      area.context.fillPath()
    }
    for listed in [group, owner] as [any Artist] {
      let (_, context) = draw(listed)
      #expect(isBalanced(context))
      expect(context.pick(at: CGPoint(x: 120, y: 120)), listed, item: 4)
      #expect((context.pick(at: CGPoint(x: 20, y: 20)) != nil) == (listed === owner))
    }
  }

  @Test("on an axes and in its legend the rest is still drawn")
  func onAnAxes() {
    let figure = Figure(width: 400, height: 300)
    let axes = figure.addAxes()
    let artist = Drawn { $0.context.clear() }
    artist.label = "clears"
    axes.addArtist(artist)
    let line = axes.plot([1, 2], [3, 3], label: "line")
    line.zorder = 0
    let above = axes.plot([1, 2], [4, 4])
    let (x, y) = axes.dataTransform.dataToPixel(x: 1.5, y: 4)
    let context = figure.makeDrawingContext()
    #expect(isBalanced(context))
    expect(context.pick(at: CGPoint(x: x, y: y)), above, item: 0)
    axes.legend()
    #expect(isBalanced(figure.makeDrawingContext()))
    #expect(figure.renderToSVG().contains(">line<"))
  }

  @Test("a state that nothing opened is not ended, so that the exports agree")
  func unmatched() {
    let (matched, unmatched) = (DrawingContext(), DrawingContext())
    unmatched.popTransform()
    unmatched.restoreState()
    for context in [matched, unmatched] { Self.square(context) }
    let size = CGSize(width: 300, height: 200)
    #expect(unmatched.commands == matched.commands)
    #expect(unmatched.renderToPNG(size: size) == matched.renderToPNG(size: size))
  }
}
