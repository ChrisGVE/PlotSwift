//
//  DrawingContext+Pick.swift
//  PlotSwift
//
//  Finds the artist and the data item drawn at a point. While artists draw, the
//  context notes which commands belong to which of them, beside the commands and
//  never in them, so that the exports do not change.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import CoreGraphics
import Foundation

// MARK: - PickResult

/// What is drawn at a point; see ``DrawingContext/pick(at:radius:)``.
public struct PickResult {
  /// The artist as it is listed on its axes or figure: the group for a plot made of
  /// several parts.
  public let artist: any Artist
  /// The index of the data item drawn there, such as a point, a bar or a box; `nil`
  /// where the artist does not name one.
  public let item: Int?
}

// MARK: - Noting what is drawn

/// The commands of one artist, and what they show.
struct DrawnPart {
  let artist: any Artist
  /// The item that all of it shows, when a group names one.
  var item: Int?
  var commands: Range<Int>
  /// The commands that show one item each; an inner range comes before the outer one.
  var items: [(commands: Range<Int>, index: Int)] = []
  /// Where the items of a mark that joins many of them are.
  var places: [(index: Int, point: CGPoint)] = []

  /// The item shown by a mark, given the command that painted it and a point on it.
  func item(paintedBy command: Int, near point: CGPoint) -> Int? {
    if let item { return item }
    if let named = items.first(where: { $0.commands.contains(command) }) { return named.index }
    return places.filter { $0.point.x.isFinite && $0.point.y.isFinite }
      .min { distance($0.point, point) < distance($1.point, point) }?.index
  }
}

private func distance(_ a: CGPoint, _ b: CGPoint) -> Double {
  hypot(b.x - a.x, b.y - a.y)
}

extension DrawingContext {

  /// Notes that the commands which `draw` adds belong to `artist`.
  func note(_ artist: any Artist, item: Int?, _ draw: () -> Void) {
    guard openPart == nil else { return noteInside(item, draw) }
    openPart = DrawnPart(artist: artist, item: item, commands: 0..<0)
    let added = commands(addedBy: draw)
    guard var part = openPart else { return }
    part.commands = added
    drawnParts.append(part)
    openPart = nil
  }

  /// Notes what an artist draws by way of another one, such as a group of its own: it
  /// belongs to the first, and shows the item of the second.
  private func noteInside(_ item: Int?, _ draw: () -> Void) {
    guard let item, openPart?.item == nil else { return draw() }
    openPart?.item = item
    let added = commands(addedBy: draw)
    openPart?.item = nil
    openPart?.items.append((added, item))
  }

  /// Notes that the commands which `draw` adds show the data item `index`.
  func noteItem(_ index: Int, _ draw: () -> Void) {
    let added = commands(addedBy: draw)
    if openPart?.item == nil { openPart?.items.append((added, index)) }
  }

  /// Notes where the data item `index` is on a mark that joins many.
  func notePlace(of index: Int, at point: CGPoint) {
    if openPart?.item == nil { openPart?.places.append((index, point)) }
  }

  /// Runs `draw`, and returns where the commands are that it added: all there are, when
  /// it cleared the drawing.
  private func commands(addedBy draw: () -> Void) -> Range<Int> {
    let (start, before) = (commandCount, clearings)
    draw()
    return (clearings == before ? start : 0)..<commandCount
  }

  /// Forgets what was noted, for a drawing that is cleared. An artist that is drawing
  /// goes on, with none of the items it named so far.
  func forgetParts() {
    clearings += 1
    drawnParts.removeAll()
    openPart?.items.removeAll()
    openPart?.places.removeAll()
  }
}

// MARK: - Picking

extension DrawingContext {

  /// Finds the artist and the data item drawn at a point, as matplotlib's `contains`.
  ///
  /// ```swift
  /// let context = figure.makeDrawingContext()
  /// if let found = context.pick(at: position), let bars = found.artist as? BarSeries {
  ///   print("bar", found.item ?? 0, "of", bars.label ?? "")
  /// }
  /// ```
  ///
  /// The mark drawn last counts. A line or marker is also found from a short distance,
  /// unless the point is on another line or marker; a filled shape and a text only
  /// where they are. What is not drawn by an artist, such as the legend, neither is
  /// found nor hides what lies under it.
  ///
  /// - Parameters:
  ///   - point: The position in figure points, with y growing downwards.
  ///   - radius: How far from a line or marker the point may be.
  /// - Returns: The artist and the item, or `nil` where no artist drew anything.
  public func pick(at point: CGPoint, radius: Double = 5) -> PickResult? {
    var search = PickSearch(point: point, radius: radius)
    var next = 0
    for part in drawnParts {
      for index in next..<part.commands.lowerBound { search.follow(commands[index]) }
      search.startPart()
      for index in part.commands { search.test(commands[index], at: index, of: part) }
      next = part.commands.upperBound
    }
    return search.best.map {
      PickResult(
        artist: $0.part.artist, item: $0.part.item(paintedBy: $0.command, near: point))
    }
  }
}

// MARK: - PickSearch

/// Replays drawing commands as CoreGraphics would, and keeps the best hit so far.
private struct PickSearch {

  /// How a mark was hit.
  enum Hit {
    /// Inside a filled shape or a text.
    case area
    /// On a line or marker.
    case exact
    /// Close to a line, or to a marker with its centre at this distance.
    case near(centre: Double?)
  }

  private struct GraphicsState {
    /// From the coordinates in which commands are given to figure points.
    private(set) var transform = CGAffineTransform.identity
    /// The searched point in the coordinates in which commands are given.
    private(set) var localPoint: CGPoint
    var strokeWidth = 1.0
    /// Whether the point lies outside the clip.
    var isClippedAway = false
    /// Whether a transform leaves no area to draw on. Removing the clip changes nothing
    /// about it.
    private var isFlat = false

    /// Whether nothing that is drawn in this state shows at the point.
    var hidesPoint: Bool { isClippedAway || isFlat }

    init(point: CGPoint) { localPoint = point }

    mutating func concatenate(_ inner: CGAffineTransform) {
      transform = inner.concatenating(transform)
      localPoint = localPoint.applying(inner.inverted())
      if inner.a * inner.d == inner.b * inner.c { isFlat = true }
    }
  }

  /// The miter limit of a new `CGContext`, which the exports do not change.
  private static let miterLimit = 10.0

  let point: CGPoint
  let radius: Double
  private(set) var best: (hit: Hit, part: DrawnPart, command: Int)?

  private var state: GraphicsState
  private var savedStates: [GraphicsState] = []
  /// The path waiting for a stroke or fill command, in figure points.
  private var path = CGMutablePath()
  /// The path of the last command, when that filled it.
  private var filled: CGPath?

  init(point: CGPoint, radius: Double) {
    self.point = point
    self.radius = radius
    state = GraphicsState(point: point)
  }

  // MARK: State

  /// Follows a command that changes the state, and ignores all others.
  mutating func follow(_ command: DrawingCommand) {
    switch command {
    case .setStrokeWidth(let width): state.strokeWidth = width
    case .pushTransform(let transform):
      savedStates.append(state)
      state.concatenate(transform)
    case .saveState: savedStates.append(state)
    case .popTransform, .restoreState:
      if let saved = savedStates.popLast() { state = saved }
    case .clipRect(let x, let y, let width, let height):
      let clip = CGRect(x: x, y: y, width: width, height: height)
      if !clip.contains(state.localPoint) { state.isClippedAway = true }
    case .resetClip: state.isClippedAway = false
    default: break
    }
  }

  mutating func startPart() {
    path = CGMutablePath()
    filled = nil
  }

  // MARK: Marks

  /// Follows a command of an artist, and tests what it draws.
  mutating func test(_ command: DrawingCommand, at index: Int, of part: DrawnPart) {
    let hit: Hit?
    switch command {
    case .strokePath: hit = takePath { $0.hitOfStroke($1, isEdge: $1 == $0.filled) }
    case .fillPath:
      let shape = path
      hit = takePath { $1.contains($0.point) ? .area : nil }
      filled = shape
    case .fillAndStrokePath:
      hit = takePath { search, shape in
        shape.contains(search.point) || search.isOnStroke(of: shape) ? .area : nil
      }
    case .marker(let style, let x, let y, let size):
      hit = hitOfMarker(style, at: CGPoint(x: x, y: y), size: size)
    case .text(let string, let x, let y, let style):
      let bounds = DrawingContext.layOut(string, style: style).bounds
      // The bounds are relative to the position, with y growing upwards.
      let rect = CGRect(
        x: x + bounds.minX, y: y - bounds.maxY, width: bounds.width, height: bounds.height)
      hit = rect.contains(state.localPoint) ? .area : nil
    default:
      follow(command)
      extendPath(by: command)
      return
    }
    if let hit, !state.hidesPoint { consider(hit, of: part, command: index) }
  }

  /// Keeps a hit unless an earlier one is better: a mark that is only close does not
  /// replace a line or marker at the point, nor a marker whose centre is closer.
  private mutating func consider(_ hit: Hit, of part: DrawnPart, command: Int) {
    switch (hit, best?.hit) {
    case (.near, .exact): return
    case (.near(let centre?), .near(let closest?)) where centre > closest: return
    default: best = (hit, part, command)
    }
  }

  /// Runs a test on the waiting path, and starts a new one.
  private mutating func takePath(_ test: (PickSearch, CGPath) -> Hit?) -> Hit? {
    let hit = state.hidesPoint ? nil : test(self, path)
    path = CGMutablePath()
    filled = nil
    return hit
  }

  /// - Parameter isEdge: Whether the path was filled just before, so that the stroke is
  ///   the edge of a shape. A shape is not found from a distance.
  private func hitOfStroke(_ path: CGPath, isEdge: Bool) -> Hit? {
    if isOnStroke(of: path) { return isEdge ? .area : .exact }
    return !isEdge && isNear(path) ? .near(centre: nil) : nil
  }

  private func hitOfMarker(_ style: MarkerStyle, at centre: CGPoint, size: Double) -> Hit? {
    // Most markers are far away; test their bounds before making a path.
    let square = CGRect(
      x: centre.x - size / 2, y: centre.y - size / 2, width: size, height: size)
    guard
      square.isWithin(strokeReach, of: state.localPoint)
        || square.applying(state.transform).isWithin(radius, of: point)
    else { return nil }
    let shape = style.path(at: centre, size: size)
    let mode = style.drawingMode
    if mode != .stroke && shape.contains(state.localPoint)
      || mode != .fill && isOnLocalStroke(of: shape)
    {
      return .exact
    }
    var transform = state.transform
    guard let drawn = shape.copy(using: &transform), isNear(drawn) else { return nil }
    return .near(centre: distance(centre.applying(transform), point))
  }

  // MARK: Strokes

  /// How far a stroke can reach from its path, at a sharp corner.
  private var strokeReach: Double { state.strokeWidth / 2 * Self.miterLimit }

  /// Whether the point is on the line drawn along `path`.
  private func isOnStroke(of path: CGPath) -> Bool {
    if state.transform.isIdentity { return isOnLocalStroke(of: path) }
    var toLocal = state.transform.inverted()
    return path.copy(using: &toLocal).map(isOnLocalStroke) ?? false
  }

  /// Whether the point is on the line drawn along `path`, which is in the coordinates
  /// in which commands are given: a transform changes the shape of the pen as well. The
  /// gaps of a dashed line count as part of it.
  private func isOnLocalStroke(of path: CGPath) -> Bool {
    guard state.strokeWidth > 0, path.boundingBox.isWithin(strokeReach, of: state.localPoint)
    else { return false }
    return path.copy(
      strokingWithWidth: state.strokeWidth, lineCap: .butt, lineJoin: .miter,
      miterLimit: Self.miterLimit
    ).contains(state.localPoint)
  }

  /// Whether the point is within the radius of `path`.
  private func isNear(_ path: CGPath) -> Bool {
    guard radius > 0, path.boundingBox.isWithin(radius, of: point) else { return false }
    return path.copy(
      strokingWithWidth: 2 * radius, lineCap: .round, lineJoin: .round,
      miterLimit: Self.miterLimit
    ).contains(point)
  }

  // MARK: Paths

  private mutating func extendPath(by command: DrawingCommand) {
    let transform = state.transform
    switch command {
    case .moveTo(let x, let y):
      path.move(to: CGPoint(x: x, y: y), transform: transform)
    case .lineTo(let x, let y):
      path.addLine(to: CGPoint(x: x, y: y), transform: transform)
    case .curveTo(let cp1x, let cp1y, let cp2x, let cp2y, let x, let y):
      path.addCurve(
        to: CGPoint(x: x, y: y), control1: CGPoint(x: cp1x, y: cp1y),
        control2: CGPoint(x: cp2x, y: cp2y), transform: transform)
    case .quadCurveTo(let cpx, let cpy, let x, let y):
      path.addQuadCurve(
        to: CGPoint(x: x, y: y), control: CGPoint(x: cpx, y: cpy), transform: transform)
    case .closePath: path.closeSubpath()
    case .rect(let x, let y, let width, let height):
      path.addRect(CGRect(x: x, y: y, width: width, height: height), transform: transform)
    case .ellipse(let cx, let cy, let rx, let ry):
      path.addEllipse(
        in: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2),
        transform: transform)
    case .arc(let cx, let cy, let r, let start, let end, let clockwise):
      path.addArc(
        center: CGPoint(x: cx, y: cy), radius: r, startAngle: start, endAngle: end,
        clockwise: clockwise, transform: transform)
    case .beginPath: path = CGMutablePath()
    default: break
    }
  }
}

extension CGRect {
  /// Whether `point` is inside, or at most `margin` outside: a quick test that saves
  /// outlining a path which is far away.
  fileprivate func isWithin(_ margin: Double, of point: CGPoint) -> Bool {
    insetBy(dx: -margin, dy: -margin).contains(point)
  }
}
