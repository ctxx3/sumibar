import AppKit
import SwiftUI

final class FrontAppModel: ObservableObject {
  static let shared = FrontAppModel()

  @Published var appName = NSWorkspace.shared.frontmostApplication?.localizedName ?? ""

  init() {
    NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
    ) { [weak self] notification in
      let activatedApp = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
      self?.appName = activatedApp?.localizedName ?? ""
    }
  }
}

struct FrontAppView: View {
  @ObservedObject private var model = FrontAppModel.shared
  @ObservedObject private var workspaces = WorkspacesModel.shared

  var body: some View {
    // yellow when the focused window floats
    Text(model.appName)
      .font(Theme.labelFont(.semibold))
      .foregroundStyle(workspaces.isFocusedWindowFloating ? Theme.yellow : Theme.text)
      .animation(WorkspacesModel.animation, value: workspaces.isFocusedWindowFloating)
      .lineLimit(1)
      .fixedSize()
      .padding(.leading, Theme.groupSpacing)
  }
}
