//
//  Axes+Artists.swift
//  PlotSwift
//
//  Finds the artists of an Axes by their type.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import Foundation

// MARK: - Finding artists

extension Axes {

  /// The artists of one type, in the order they were added, as matplotlib's `findobj`.
  ///
  /// Groups are opened: the parts of a group are found, the group itself is not.
  ///
  /// ```swift
  /// for line in ax.findArtists(DataSeries.self) { line.lineWidth = 3 }
  /// ```
  public func findArtists<T: Artist>(_ type: T.Type) -> [T] {
    artists.leaves.compactMap { $0.artist as? T }
  }

  var dataSeries: [DataSeries] { findArtists(DataSeries.self) }
  var barSeriesList: [BarSeries] { findArtists(BarSeries.self) }
  var fillBetweens: [FillBetween] { findArtists(FillBetween.self) }
  var heatmapData: [HeatmapData] { findArtists(HeatmapData.self) }
  var polygonSeries: [PolygonSeries] { findArtists(PolygonSeries.self) }
  var referenceLines: [ReferenceLine] { findArtists(ReferenceLine.self) }
  var errorBarData: [ErrorBarData] { findArtists(ErrorBarData.self) }
}
