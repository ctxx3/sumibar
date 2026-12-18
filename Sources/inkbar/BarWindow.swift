import AppKit
import SwiftUI

final class BarPanel: NSPanel {
  init(screen: NSScreen) {
    let screenFrame = screen.frame
    let barFrame = NSRect(
      x: screenFrame.minX,
      y: screenFrame.maxY - Theme.barHeight,
      width: screenFrame.width,
      height: Theme.barHeight)
    super.init(contentRect: barFrame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)

    // above app windows but below the revealed menu bar
    level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue - 1)
    collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
    isReleasedWhenClosed = false
    isOpaque = true
    backgroundColor = .black
    hasShadow = false
    hidesOnDeactivate = false
    isMovable = false

    // clamp both sides if display has notch
    let hostingView = NSHostingView(rootView: BarView(
      leftAreaWidth: screen.auxiliaryTopLeftArea?.width,
      rightAreaWidth: screen.auxiliaryTopRightArea?.width))
    hostingView.sizingOptions = []
    contentView = hostingView
    setFrame(barFrame, display: true)
  }

  // stop appkit from pushing the bar below the menu bar
  override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }
}

final class BarController {
  private var panels: [BarPanel] = []

  init() {
    rebuildPanels()
    // display changes and wake
    NotificationCenter.default.addObserver(
      forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.rebuildPanels() }
  }

  private func rebuildPanels() {
    panels.forEach { $0.close() }
    panels = NSScreen.screens.map(BarPanel.init)
    panels.forEach { $0.orderFrontRegardless() }
  }
}

struct BarView: View {
  let leftAreaWidth: CGFloat?
  let rightAreaWidth: CGFloat?

  private let leadingInset: CGFloat = 2
  private let trailingInset: CGFloat = 16

  var body: some View {
    HStack(spacing: 0) {
      HStack(spacing: 0) {
        WorkspacesView()
        FrontAppView()
        MediaView()
      }
      .frame(maxWidth: leftAreaWidth.map { $0 - leadingInset } ?? .infinity, alignment: .leading)
      .clipped()

      Spacer(minLength: 0)

      HStack(spacing: 0) {
        OrbStackView()
        CPUView()
        VPNView()
        WiFiView()
        VolumeView()
        BatteryView()
        ClockView()
      }
      .frame(maxWidth: rightAreaWidth.map { $0 - trailingInset } ?? .infinity, alignment: .trailing)
    }
    .padding(.leading, leadingInset)
    .padding(.trailing, trailingInset)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.black)
  }
}

struct Icon: View {
  let name: String
  var color: Color = Theme.secondary
  var width: CGFloat? = nil

  var body: some View {
    Image(systemName: name)
      .font(Theme.iconFont)
      .foregroundStyle(color)
      .frame(width: width)
  }
}
