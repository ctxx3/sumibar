import Foundation
import IOKit.ps
import SwiftUI

// event driven via iokit with no polling
final class BatteryModel: ObservableObject {
  static let shared = BatteryModel()

  @Published var percent: Int?
  @Published var isOnACPower = false
  @Published var isCharging = false
  @Published var isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

  init() {
    // c callbacks cannot capture self
    let runLoopSource = IOPSNotificationCreateRunLoopSource({ _ in
      DispatchQueue.main.async { BatteryModel.shared.update() }
    }, nil).takeRetainedValue()
    CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)

    NotificationCenter.default.addObserver(
      forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main
    ) { [weak self] _ in
      self?.isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    update()
  }

  func update() {
    let powerInfo = IOPSCopyPowerSourcesInfo().takeRetainedValue()
    let powerSources = IOPSCopyPowerSourcesList(powerInfo).takeRetainedValue() as [CFTypeRef]
    let internalBattery = powerSources
      .compactMap { IOPSGetPowerSourceDescription(powerInfo, $0)?.takeUnretainedValue() as? [String: Any] }
      .first { $0[kIOPSTypeKey] as? String == kIOPSInternalBatteryType }

    guard let internalBattery,
          let currentCapacity = internalBattery[kIOPSCurrentCapacityKey] as? Int,
          let maxCapacity = internalBattery[kIOPSMaxCapacityKey] as? Int,
          maxCapacity > 0
    else {
      percent = nil
      return
    }

    percent = currentCapacity * 100 / maxCapacity
    isOnACPower = internalBattery[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
    isCharging = internalBattery[kIOPSIsChargingKey] as? Bool ?? false
  }
}

struct BatteryView: View {
  @ObservedObject private var model = BatteryModel.shared

  var body: some View {
    if let percent = model.percent {
      HStack(spacing: 4) {
        Icon(name: Self.iconName(for: percent), color: iconColor(for: percent))
        Text("\(powerStateText)\(percent)%\(model.isLowPowerMode ? " L" : "")")
          .font(Theme.labelFont())
          .foregroundStyle(Theme.secondary)
      }
      .fixedSize()
      .padding(.horizontal, Theme.itemPadding)
    }
  }

  private static func iconName(for percent: Int) -> String {
    switch percent {
    case 88...: "battery.100"
    case 63...: "battery.75"
    case 38...: "battery.50"
    case 13...: "battery.25"
    default: "battery.0"
    }
  }

  private func iconColor(for percent: Int) -> Color {
    if model.isOnACPower { return Theme.text }
    if percent < 10 { return Theme.red }
    if percent < 20 { return Theme.orange }
    return Theme.text
  }

  // bolt when charging and dot when the limit is reached
  private var powerStateText: Text {
    guard model.isOnACPower else { return Text("") }
    return model.isCharging ? Text(Image(systemName: "bolt.fill")) : Text("•")
  }
}
