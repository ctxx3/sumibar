import AppKit
import Network
import SwiftUI

// only queried on network or app changes
// assumes vpn changes alter the network path
final class VPNModel: ObservableObject {
  static let shared = VPNModel()

  @Published var isViscosityRunning = false
  @Published var isConnected = false

  private static let appName = "Viscosity"
  private static let connectedQuery =
    #"osascript -e 'tell application "Viscosity" to get name of (connections whose state is "Connected")'"#

  private let pathMonitor = NWPathMonitor()

  init() {
    pathMonitor.pathUpdateHandler = { [weak self] _ in
      DispatchQueue.main.async { self?.refresh() }
    }
    pathMonitor.start(queue: .global())

    let appLifecycleNotifications = [
      NSWorkspace.didLaunchApplicationNotification,
      NSWorkspace.didTerminateApplicationNotification,
    ]
    for notificationName in appLifecycleNotifications {
      NSWorkspace.shared.notificationCenter.addObserver(
        forName: notificationName, object: nil, queue: .main
      ) { [weak self] notification in
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        if app?.localizedName == Self.appName { self?.refresh() }
      }
    }
  }

  private func refresh() {
    isViscosityRunning = NSWorkspace.shared.runningApplications.contains { $0.localizedName == Self.appName }
    guard isViscosityRunning else {
      isConnected = false
      return
    }
    Shell.run(Self.connectedQuery) { [weak self] output in
      let connectionNames = output.trimmingCharacters(in: .whitespacesAndNewlines)
      self?.isConnected = !connectionNames.isEmpty
    }
  }
}

struct VPNView: View {
  @ObservedObject private var model = VPNModel.shared

  var body: some View {
    if model.isViscosityRunning {
      Icon(name: "lock.fill", color: model.isConnected ? Theme.text : Theme.tertiary)
        .padding(.horizontal, Theme.itemPadding)
    }
  }
}
