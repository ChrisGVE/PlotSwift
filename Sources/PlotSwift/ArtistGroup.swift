//
//  ArtistGroup.swift
//  PlotSwift
//
//  Several artists that are listed, hidden, removed and found as one, and the
//  opening of groups that drawing, limits and legend share.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - ArtistGroup

/// A plot made of several parts, such as a box plot, as matplotlib's containers.
///
/// The parts keep their own places in the drawing order. Hiding, opacity and removal
/// of the group apply to all of them, and a mark found on a figure belongs to the
/// outermost group. A part can itself be a group.
///
/// ```swift
/// let boxes = ax.boxplot([first, second])
/// boxes.alpha = 0.5
/// ax.removeArtist(boxes)
/// ```
public final class ArtistGroup: Artist {

  private var entries: [(part: any Artist, item: Int?)] = []

  /// Whether the group is drawn; a part is drawn when it is visible itself as well.
  public var isVisible = true
  /// Whether the parts are cut off at the edges of the plot; a part is when it says so
  /// itself as well.
  public var clipsToAxes = true
  /// Multiplies the opacity of each part.
  public var alpha = 1.0

  /// Creates a group of `parts`, in this order.
  public init(_ parts: [any Artist] = []) {
    entries = parts.map { ($0, nil) }
  }

  // MARK: Parts

  /// The parts, in the order they were added.
  public var parts: [any Artist] { entries.map(\.part) }

  /// Adds a part.
  /// - Parameter item: Which data item of the group the whole part shows, such as the
  ///   index of an arrow. It replaces the items that the part names itself; `nil` keeps
  ///   those.
  public func add(_ part: any Artist, item: Int? = nil) {
    entries.append((part, item))
  }

  /// Removes a part, also from a group inside this one.
  /// - Returns: Whether the part was found.
  @discardableResult
  public func remove(_ part: any Artist) -> Bool {
    if let index = entries.firstIndex(where: { $0.part === part }) {
      entries.remove(at: index)
      return true
    }
    return parts.removeFromGroups(part)
  }

  // MARK: Properties taken from the parts

  /// The label of the first part that has one. Setting it renames that part, or
  /// labels the first part when none has a label.
  public var label: String? {
    get { parts.lazy.compactMap(\.label).first }
    set { (parts.first { $0.label != nil } ?? parts.first)?.label = newValue }
  }

  /// The highest `zorder` of the parts. Setting it gives all parts the same one.
  public var zorder: Double {
    get { parts.map(\.zorder).max() ?? 0 }
    set { parts.forEach { $0.zorder = newValue } }
  }

  /// The values of all parts, but for a plot whose limits do not follow from its parts:
  /// an image names the outline of its grid, and a field of arrows where they start.
  public var limitValues: (x: [Double], y: [Double]) {
    if let ownLimitValues { return ownLimitValues }
    let values = parts.map(\.limitValues)
    return (values.flatMap(\.x), values.flatMap(\.y))
  }

  /// The sticky values of all parts, or those of the plot itself; see ``limitValues``.
  public var stickyValues: (x: [Double], y: [Double]) {
    if let ownStickyValues { return ownStickyValues }
    let values = parts.map(\.stickyValues)
    return (values.flatMap(\.x), values.flatMap(\.y))
  }

  /// Taken instead of the values of the parts, when it is set.
  var ownLimitValues: (x: [Double], y: [Double])?
  /// Taken instead of the sticky values of the parts, when it is set.
  var ownStickyValues: (x: [Double], y: [Double])?

  /// Names the outline of a grid as what the limits cover and where their margin stops.
  /// - Parameters:
  ///   - x: Positions in the grid along x, in any order.
  ///   - y: Positions in the grid along y, in any order.
  func nameOutline(x: [Double], y: [Double]) {
    let ends = { (values: [Double]) in [values.min(), values.max()].compactMap { $0 } }
    ownLimitValues = (ends(x), ends(y))
    ownStickyValues = ownLimitValues
  }

  /// Whether the legend lists any of the parts that have a label.
  public var showsInLegend: Bool { parts.contains { $0.label != nil && $0.showsInLegend } }

  /// Draws the parts by their `zorder`, and in the order they were added where it is equal,
  /// with the visibility and the opacity of the group.
  ///
  /// This ends a path that the caller has not painted yet; paint it before.
  ///
  /// This is for an artist that owns the group. An axes or a figure opens the groups on
  /// its list instead, and draws each part at its own place between the other artists.
  public func draw(in area: DrawingArea) {
    area.draw([self as any Artist].leaves)
  }

  // MARK: Leaves

  fileprivate func leaves(inside group: Leaf) -> [Leaf] {
    entries.flatMap { part, item in
      Leaf(
        artist: part, outermost: group.outermost, item: group.item ?? item,
        isVisible: group.isVisible && part.isVisible, alpha: group.alpha * part.alpha,
        clipsToAxes: group.clipsToAxes && part.clipsToAxes
      ).opened
    }
  }
}

// MARK: - Leaf

/// An artist that draws itself, with what it takes from the groups around it.
struct Leaf {
  let artist: any Artist
  /// The outermost group around the artist, or the artist itself.
  let outermost: any Artist
  /// The data item that the whole artist shows, when a group names one.
  let item: Int?
  let isVisible: Bool
  let alpha: Double
  let clipsToAxes: Bool

  /// The artist, or the leaves of the group that it is.
  fileprivate var opened: [Leaf] {
    (artist as? ArtistGroup)?.leaves(inside: self) ?? [self]
  }
}

extension Array where Element == any Artist {

  /// The artists with all groups opened, in the order they were added.
  var leaves: [Leaf] {
    flatMap {
      Leaf(
        artist: $0, outermost: $0, item: nil, isVisible: $0.isVisible, alpha: $0.alpha,
        clipsToAxes: $0.clipsToAxes
      ).opened
    }
  }

  /// Removes `artist` from the list, or from a group on it.
  /// - Returns: Whether it was found.
  mutating func removeArtist(_ artist: any Artist) -> Bool {
    if let index = firstIndex(where: { $0 === artist }) {
      remove(at: index)
      return true
    }
    return removeFromGroups(artist)
  }

  fileprivate func removeFromGroups(_ artist: any Artist) -> Bool {
    contains { ($0 as? ArtistGroup)?.remove(artist) ?? false }
  }
}
