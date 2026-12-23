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
  /// ```swift
  /// for line in ax.findArtists(DataSeries.self) { line.lineWidth = 3 }
  /// ```
  public func findArtists<T: Artist>(_ type: T.Type) -> [T] {
    artists.compactMap { $0 as? T }
  }

  var dataSeries: [DataSeries] { findArtists(DataSeries.self) }
  var barSeriesList: [BarSeries] { findArtists(BarSeries.self) }
  var fillBetweens: [FillBetween] { findArtists(FillBetween.self) }
  var heatmapData: [HeatmapData] { findArtists(HeatmapData.self) }
  var polygonSeries: [PolygonSeries] { findArtists(PolygonSeries.self) }
  var referenceLines: [ReferenceLine] { findArtists(ReferenceLine.self) }
  var errorBarData: [ErrorBarData] { findArtists(ErrorBarData.self) }
}
