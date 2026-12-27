import CoreWLAN
import Network
import SwiftUI

// path monitor tracks connection and corewlan tracks power
final class WiFiModel: NSObject, ObservableObject, CWEventDelegate {
  static let shared = WiFiModel()

  enum State { case off, disconnected, connected }

  @Published var state = State.disconnected

  private let pathMonitor = NWPathMonitor(requiredInterfaceType: .wifi)
  private var hasConnection = false

  override init() {
    super.init()
    pathMonitor.pathUpdateHandler = { [weak self] path in
      DispatchQueue.main.async {
        self?.hasConnection = path.status == .satisfied
        self?.refresh()
      }
    }
    pathMonitor.start(queue: .global())

    CWWiFiClient.shared().delegate = self
    try? CWWiFiClient.shared().startMonitoringEvent(with: .powerDidChange)
    refresh()
  }

  func powerStateDidChangeForWiFiInterface(withName interfaceName: String) {
    DispatchQueue.main.async { self.refresh() }
  }

  private func refresh() {
    let isPoweredOn = CWWiFiClient.shared().interface()?.powerOn() ?? false
    if !isPoweredOn {
      state = .off
    } else {
      state = hasConnection ? .connected : .disconnected
    }
  }
}

struct WiFiView: View {
  @ObservedObject private var model = WiFiModel.shared

  var body: some View {
    Icon(
      name: model.state == .off ? "wifi.slash" : "wifi",
      color: model.state == .connected ? Theme.text : Theme.tertiary)
      .padding(.horizontal, Theme.itemPadding)
  }
}
