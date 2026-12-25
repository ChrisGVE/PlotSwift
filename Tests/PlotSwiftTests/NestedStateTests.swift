//
//  NestedStateTests.swift
//  PlotSwiftTests
//
//  The state of the drawing around an artist that draws other artists itself. PlotSwift
//  is imported without @testable.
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

@Suite("The state around an artist that draws others")
struct NestedStateTests {

  /// How many states are open after the commands, and the fewest that ever were.
  private func openStates(_ context: DrawingContext) -> (end: Int, lowest: Int) {
    context.commands.reduce((0, 0)) { states, command in
      switch command {
      case .saveState, .pushTransform: return (states.0 + 1, states.1)
      case .restoreState, .popTransform: return (states.0 - 1, min(states.1, states.0 - 1))
      default: return states
      }
    }
  }

  @Test("it still cannot end a state of its surroundings after it drew them")
  func protection() {
    let mark = Drawn {
      $0.context.setFillColor(.blue)
      $0.context.rect(100, 100, 50, 50)
      $0.context.fillPath()
      $0.context.translate(3, 3)
    }
    let group = ArtistGroup([mark, mark])
    func draw(_ afterwards: @escaping (DrawingContext) -> Void) -> (Figure, DrawingContext) {
      let figure = Figure(width: 400, height: 300)
      let axes = figure.addAxes()
      axes.setXLim(0, 10)
      axes.setYLim(0, 10)
      axes.addArtist(Drawn { area in
        group.draw(in: area)
        afterwards(area.context)
      })
      axes.bar([5], [8], color: .red)
      return (figure, figure.makeDrawingContext())
    }
    let (clean, _) = draw { _ in }
    let (figure, context) = draw {
      for _ in 0..<5 {
        $0.popTransform()
        $0.restoreState()
      }
      $0.setAlpha(0.3)
      $0.translate(100, 0)
      $0.saveState()
    }
    #expect(figure.renderToSVG() == clean.renderToSVG())
    #expect(figure.renderToPNG() == clean.renderToPNG())
    #expect(context.currentTransform == .identity)
    #expect(openStates(context) == (0, 0))
  }
}
