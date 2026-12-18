import SwiftUI

/// one entry per compose project or container
func containerNames(_ output: String) -> [String] {
  var seenNames = Set<String>()
  let names = output.split(separator: "\n").compactMap { line -> String? in
    let columns = line.split(separator: "\t", maxSplits: 1, omittingEmptySubsequences: false)
    guard columns.count == 2 else { return nil }
    let (composeProject, containerName) = (columns[0], columns[1])
    let name = String(composeProject.isEmpty ? containerName : composeProject)
    return seenNames.insert(name).inserted ? name : nil
  }
  return names.sorted()
}

final class OrbStackModel: ObservableObject {
  static let shared = OrbStackModel()

  @Published var containers: [String] = []

  // docker would start a stopped orbstack
  private static let listCommand = #"[ "$(orbctl status 2>/dev/null)" = Running ] &&"#
    + #" docker ps --format '{{.Label "com.docker.compose.project"}}\t{{.Names}}' 2>/dev/null"#
  private static let pollInterval: TimeInterval = 10

  private var timer: Timer?

  init() {
    timer = Timer.scheduledTimer(withTimeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
      self?.refresh()
    }
    timer?.tolerance = 2
    refresh()
  }

  private func refresh() {
    Shell.run(Self.listCommand) { [weak self] output in
      let names = containerNames(output)
      if names != self?.containers { self?.containers = names }
    }
  }
}

struct OrbStackView: View {
  @ObservedObject private var model = OrbStackModel.shared

  var body: some View {
    HStack(spacing: 4) {
      Icon(name: "shippingbox.fill", color: model.containers.isEmpty ? Theme.tertiary : Theme.text)
      if !model.containers.isEmpty {
        Text("\(model.containers.count)")
          .font(Theme.labelFont())
          .foregroundStyle(Theme.text)
      }
    }
    .fixedSize()
    .padding(.horizontal, Theme.itemPadding)
  }
}
