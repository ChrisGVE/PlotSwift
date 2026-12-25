//
//  TickPositionTests.swift
//  PlotSwiftTests
//
//  Where the ticks of a linear axis are when its limits are not round numbers.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import PlotSwift
import Testing

@Suite("Tick positions")
struct TickPositionTests {

  private func ticks(_ min: Double, _ max: Double) -> [Double] {
    TickGenerator().generateTicks(range: DataRange(min: min, max: max))
  }

  @Test("each tick is a whole multiple of the spacing, and zero is zero")
  func multiples() {
    #expect(ticks(-0.35, 0.35) == (-3...3).map { Double($0) * 0.1 })
    #expect(ticks(-1.05, 1.05) == (-2...2).map { Double($0) * 0.5 })
    for (low, high) in [(-0.7, 0.7), (-0.3, 0.55), (-1e-3, 2e-3), (-7e8, 3e8)] {
      let found = ticks(low, high)
      #expect(found.contains(0), "\(low) to \(high)")
      #expect(!found.map(DefaultTickFormatter().format).contains { $0.contains("e-1") })
    }
  }

  @Test("a limit that rounding puts just beyond a tick keeps the tick, on both sides")
  func boundsOnATick() {
    let above = 0.1 + 0.2
    #expect(above > 0.3)
    #expect(ticks(above, 1.2).first.map { abs($0 - 0.3) < 1e-12 } == true)
    #expect(ticks(-1.2, -above).last.map { abs($0 + 0.3) < 1e-12 } == true)
    // No more than rounding: here the tick lies outside.
    #expect(ticks(0.3001, 1.2).first.map { abs($0 - 0.4) < 1e-12 } == true)
  }

  @Test("a range without a finite length gives one tick, and stops nothing")
  func notFinite() {
    #expect(ticks(0, .infinity) == [0])
    #expect(ticks(-.infinity, .infinity).count == 1)
    #expect(ticks(.nan, 1).count == 1)
    #expect(ticks(-1.7e308, 1.7e308).count == 1)
  }

  @Test("a short range far from zero has ticks inside it")
  func farFromZero() {
    let found = ticks(1e15, 1e15 + 10)
    #expect(found.count >= 2)
    #expect(found.allSatisfy { $0 >= 1e15 && $0 <= 1e15 + 10 })
  }
}
