import AppKit
import SwiftUI

enum WorkspaceState { case focused, visible, occupied }

struct Workspace: Equatable, Identifiable {
  let id: String
  // deduplicated in window order
  var appBundleIDs: [String]
  var state: WorkspaceState
  // view identity, handed over when one empty workspace replaces another
  var viewID = UUID()
}

let maxAppsPerWorkspace = 12

private let layoutSeparator = "===\n"
private let sectionSeparator = "---\n"

/// layout is empty if nothing is focused
func splitFocusedLayout(_ output: String) -> (layout: String, rest: String) {
  guard let separatorRange = output.range(of: layoutSeparator) else { return ("", output) }
  let layout = output[..<separatorRange.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
  let rest = String(output[separatorRange.upperBound...])
  return (layout, rest)
}

/// keeps every workspace aerospace reports
func parseWorkspaces(_ output: String) -> [Workspace]? {
  let sections = output.components(separatedBy: sectionSeparator)
  guard sections.count == 2 else { return nil }
  let (visibleSection, windowSection) = (sections[0], sections[1])

  var visibleStates: [String: WorkspaceState] = [:]
  for line in visibleSection.split(separator: "\n") {
    guard let colonIndex = line.lastIndex(of: ":") else { continue }
    let workspaceID = String(line[..<colonIndex])
    let isFocused = line[line.index(after: colonIndex)...] == "true"
    visibleStates[workspaceID] = isFocused ? .focused : .visible
  }

  var bundleIDsByWorkspace: [String: [String]] = [:]
  for line in windowSection.split(separator: "\n") {
    guard let pipeIndex = line.firstIndex(of: "|") else { continue }
    let workspaceID = String(line[..<pipeIndex])
    let bundleID = String(line[line.index(after: pipeIndex)...])
    guard !bundleID.isEmpty else { continue }
    if !bundleIDsByWorkspace[workspaceID, default: []].contains(bundleID) {
      bundleIDsByWorkspace[workspaceID, default: []].append(bundleID)
    }
  }

  let allWorkspaceIDs = Set(visibleStates.keys).union(bundleIDsByWorkspace.keys)
  return allWorkspaceIDs
    .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    .map { workspaceID in
      Workspace(
        id: workspaceID,
        appBundleIDs: Array(bundleIDsByWorkspace[workspaceID, default: []].prefix(maxAppsPerWorkspace)),
        state: visibleStates[workspaceID] ?? .occupied)
    }
}

/// predicts the list after a focus change since aerospace omits empty hidden workspaces
func movingFocus(in workspaces: [Workspace], to focusedID: String) -> [Workspace] {
  var result = workspaces
  let targetState = result.first { $0.id == focusedID }?.state
  if targetState == .focused { return result }

  var removed: (index: Int, viewID: UUID)?
  if let previousIndex = result.firstIndex(where: { $0.state == .focused }) {
    if targetState == .visible {
      // focus went to another monitor so the previous one stays on screen
      result[previousIndex].state = .visible
    } else if result[previousIndex].appBundleIDs.isEmpty {
      removed = (previousIndex, result.remove(at: previousIndex).viewID)
    } else {
      result[previousIndex].state = .occupied
    }
  }

  if let index = result.firstIndex(where: { $0.id == focusedID }) {
    result[index].state = .focused
    return result
  }

  let insertionIndex = result.firstIndex {
    focusedID.localizedStandardCompare($0.id) == .orderedAscending
  } ?? result.endIndex
  var inserted = Workspace(id: focusedID, appBundleIDs: [], state: .focused)
  // same slot so the label changes in place
  if let removed, removed.index == insertionIndex { inserted.viewID = removed.viewID }
  result.insert(inserted, at: insertionIndex)
  return result
}

enum AppIcons {
  private static var cache: [String: NSImage?] = [:]

  /// nil if the app is not on disk
  static func image(for bundleID: String) -> NSImage? {
    if let cachedImage = cache[bundleID] { return cachedImage }
    let image = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
      .map { NSWorkspace.shared.icon(forFile: $0.path) }
    cache[bundleID] = image
    return image
  }
}

final class WorkspacesModel: ObservableObject {
  static let shared = WorkspacesModel()
  static let animation = Animation.snappy(duration: 0.18)
  static let defaultMode = "main"

  @Published private(set) var workspaces: [Workspace] = []
  @Published private(set) var bindingMode = defaultMode
  @Published private(set) var isFocusedWindowFloating = false

  static let queryCommand = [
    "aerospace list-windows --focused --format '%{window-layout}'",
    "echo ===",
    "aerospace list-workspaces --monitor all --visible --format '%{workspace}:%{workspace-is-focused}'",
    "echo ---",
    "aerospace list-windows --all --format '%{workspace}|%{app-bundle-id}'",
  ].joined(separator: "; ")

  // window closes arrive as focus changed
  private static let subscribeCommand = "exec aerospace subscribe " + [
    "focused-workspace-changed",
    "focused-monitor-changed",
    "focus-changed",
    "window-detected",
    "mode-changed",
    "binding-triggered",
  ].joined(separator: " ")

  private var isQueryInFlight = false
  private var isRefreshPending = false
  // used to drop results older than the latest event
  private var eventGeneration = 0
  private var eventStream: LineStream?

  init() {
    eventStream = LineStream(Self.subscribeCommand, restartDelay: 2) { [weak self] line in
      self?.handleEvent(line)
    }

    let refreshNotifications = [
      NSWorkspace.didTerminateApplicationNotification,
      NSWorkspace.didWakeNotification,
    ]
    for notificationName in refreshNotifications {
      NSWorkspace.shared.notificationCenter.addObserver(
        forName: notificationName, object: nil, queue: .main
      ) { [weak self] _ in self?.refresh() }
    }
  }

  func stop() { eventStream?.stop() }

  /// coalesces overlapping events and drops stale results
  func refresh() {
    if isQueryInFlight {
      isRefreshPending = true
      return
    }
    isQueryInFlight = true
    let generationAtStart = eventGeneration

    Shell.run(Self.queryCommand) { [weak self] output in
      guard let self else { return }
      isQueryInFlight = false
      if generationAtStart == eventGeneration {
        apply(output)
      }
      if isRefreshPending {
        isRefreshPending = false
        refresh()
      }
    }
  }

  private func handleEvent(_ line: Data) {
    guard let event = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { return }
    let eventName = event["_event"] as? String

    if eventName == "mode-changed" {
      bindingMode = event["mode"] as? String ?? Self.defaultMode
      return
    }

    eventGeneration += 1
    if eventName == "focused-workspace-changed", let workspaceID = event["workspace"] as? String {
      moveFocus(to: workspaceID)
    }
    refresh()
  }

  private func apply(_ output: String) {
    let (layout, workspaceOutput) = splitFocusedLayout(output)
    guard var parsedWorkspaces = parseWorkspaces(workspaceOutput) else { return }

    let isFloating = layout == "floating"
    if isFloating != isFocusedWindowFloating { isFocusedWindowFloating = isFloating }

    for index in parsedWorkspaces.indices {
      parsedWorkspaces[index].appBundleIDs.removeAll { AppIcons.image(for: $0) == nil }
      if let current = workspaces.first(where: { $0.id == parsedWorkspaces[index].id }) {
        parsedWorkspaces[index].viewID = current.viewID
      }
    }
    if parsedWorkspaces != workspaces {
      withAnimation(Self.animation) { workspaces = parsedWorkspaces }
    }
  }

  /// move the underline before the query finishes
  private func moveFocus(to focusedID: String) {
    withAnimation(Self.animation) {
      workspaces = movingFocus(in: workspaces, to: focusedID)
    }
  }
}

private struct WorkspaceBoundsKey: PreferenceKey {
  static let defaultValue: [String: Anchor<CGRect>] = [:]

  static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
    value.merge(nextValue()) { $1 }
  }
}

struct WorkspacesView: View {
  @ObservedObject private var model = WorkspacesModel.shared

  private let underlineHeight: CGFloat = 2
  private let underlineBottomInset: CGFloat = 6

  var body: some View {
    HStack(spacing: 0) {
      ForEach(model.workspaces, id: \.viewID) { workspace in
        workspaceButton(workspace)
      }
    }
    .overlayPreferenceValue(WorkspaceBoundsKey.self) { boundsByID in
      focusUnderline(boundsByID)
    }

    // flag non main modes since they are easy to forget
    if model.bindingMode != WorkspacesModel.defaultMode {
      Text(model.bindingMode)
        .font(Theme.labelFont(.semibold))
        .foregroundStyle(Theme.orange)
        .fixedSize()
        .padding(.leading, Theme.groupSpacing)
    }
  }

  private func workspaceButton(_ workspace: Workspace) -> some View {
    HStack(spacing: 0) {
      Text(workspace.id)
        .font(Theme.labelFont(.semibold))
        .foregroundStyle(workspace.state == .focused ? Theme.text : Theme.secondary)
        .contentTransition(.numericText())
        // never squeezed so the song title truncates first
        .fixedSize()
        .padding(.leading, 2)
        .padding(.trailing, workspace.appBundleIDs.isEmpty ? 2 : 4)
      ForEach(workspace.appBundleIDs, id: \.self) { bundleID in
        if let appIcon = AppIcons.image(for: bundleID) {
          Image(nsImage: appIcon)
            .resizable()
            .frame(width: 18, height: 18)
            .frame(width: 20)
            .transition(.opacity.combined(with: .scale(scale: 0.6)))
        }
      }
    }
    .frame(maxHeight: .infinity)
    .anchorPreference(key: WorkspaceBoundsKey.self, value: .bounds) { [workspace.id: $0] }
    .overlay(alignment: .bottom) {
      if workspace.state == .visible {
        RoundedRectangle(cornerRadius: 1)
          .fill(Theme.tertiary)
          .frame(height: underlineHeight)
          .padding(.bottom, underlineBottomInset)
      }
    }
    .onClick(run: "aerospace workspace \(Shell.quote(workspace.id))")
    .padding(.leading, 14)
    .transition(.opacity)
  }

  // one view that only moves so the spring retargets mid flight
  private func focusUnderline(_ boundsByID: [String: Anchor<CGRect>]) -> some View {
    GeometryReader { geometry in
      if let focusedID = model.workspaces.first(where: { $0.state == .focused })?.id,
         let focusedAnchor = boundsByID[focusedID] {
        let focusedBounds = geometry[focusedAnchor]
        RoundedRectangle(cornerRadius: 1)
          .fill(Theme.text)
          .frame(width: focusedBounds.width, height: underlineHeight)
          .position(
            x: focusedBounds.midX,
            y: focusedBounds.maxY - underlineBottomInset - underlineHeight / 2)
          .animation(WorkspacesModel.animation, value: focusedBounds)
      }
    }
    .allowsHitTesting(false)
  }
}
