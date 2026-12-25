//
//  PlotError.swift
//  PlotSwift
//
//  The error that a call with a wrong argument throws.
//
//  Copyright (c) 2026 Christian C. Berclaz. All rights reserved.
//  Licensed under the Apache License 2.0.
//

import Foundation

// MARK: - PlotError

/// What is wrong with a call, where Python raises a `ValueError`.
///
/// ```swift
/// do {
///   try axes.margins(-0.5)
/// } catch {
///   print(error.localizedDescription)  // margin must be greater than -0.5
/// }
/// ```
public enum PlotError: Error, Equatable {
  /// An argument that the function cannot use.
  /// - Parameters:
  ///   - name: The name of the argument.
  ///   - reason: What the argument must be, as the rest of a sentence that starts with
  ///     its name.
  case invalidArgument(name: String, reason: String)
}

extension PlotError: LocalizedError {
  public var errorDescription: String? {
    switch self {
    case .invalidArgument(let name, let reason): return "\(name) \(reason)"
    }
  }
}

/// Throws unless `value` is missing or a finite number.
func requireFinite(_ value: Double?, _ name: String) throws {
  if let value, !value.isFinite {
    throw PlotError.invalidArgument(name: name, reason: "must be a finite number")
  }
}
