import AudioToolbox
import CoreAudio
import SwiftUI

// follows volume mute and default device changes
final class VolumeModel: ObservableObject {
  static let shared = VolumeModel()

  // zero while muted
  @Published var level = 0

  private static let systemObject = AudioObjectID(kAudioObjectSystemObject)
  private static let watchedProperties = [
    kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
    kAudioDevicePropertyMute,
  ]
  private static let defaultOutputDeviceAddress = propertyAddress(
    kAudioHardwarePropertyDefaultOutputDevice, scope: kAudioObjectPropertyScopeGlobal)

  private var outputDevice = AudioObjectID(kAudioObjectUnknown)

  // stored so the same listener can be removed
  private lazy var deviceListener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
    self?.refreshLevel()
  }

  init() {
    var address = Self.defaultOutputDeviceAddress
    AudioObjectAddPropertyListenerBlock(Self.systemObject, &address, .main) { [weak self] _, _ in
      self?.attachToDefaultDevice()
    }
    attachToDefaultDevice()
  }

  private static func propertyAddress(
    _ selector: AudioObjectPropertySelector,
    scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeOutput
  ) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
  }

  private static func readProperty<Value: BitwiseCopyable>(
    of object: AudioObjectID,
    at address: AudioObjectPropertyAddress,
    fallback: Value
  ) -> Value {
    var mutableAddress = address
    var value = fallback
    var size = UInt32(MemoryLayout<Value>.size)
    let status = AudioObjectGetPropertyData(object, &mutableAddress, 0, nil, &size, &value)
    return status == noErr ? value : fallback
  }

  private func attachToDefaultDevice() {
    if outputDevice != kAudioObjectUnknown {
      for selector in Self.watchedProperties {
        var address = Self.propertyAddress(selector)
        AudioObjectRemovePropertyListenerBlock(outputDevice, &address, .main, deviceListener)
      }
    }

    outputDevice = Self.readProperty(
      of: Self.systemObject, at: Self.defaultOutputDeviceAddress, fallback: AudioObjectID(kAudioObjectUnknown))

    for selector in Self.watchedProperties {
      var address = Self.propertyAddress(selector)
      AudioObjectAddPropertyListenerBlock(outputDevice, &address, .main, deviceListener)
    }
    refreshLevel()
  }

  private func refreshLevel() {
    let muteFlag: UInt32 = Self.readProperty(
      of: outputDevice, at: Self.propertyAddress(kAudioDevicePropertyMute), fallback: 0)
    let volume: Float32 = Self.readProperty(
      of: outputDevice, at: Self.propertyAddress(kAudioHardwareServiceDeviceProperty_VirtualMainVolume), fallback: 0)
    level = muteFlag != 0 ? 0 : Int((volume * 100).rounded())
  }
}

struct VolumeView: View {
  @ObservedObject private var model = VolumeModel.shared

  var body: some View {
    // fixed width so neighbours never shift
    Icon(name: Self.iconName(for: model.level), width: 22)
      .padding(.horizontal, Theme.itemPadding)
  }

  private static func iconName(for level: Int) -> String {
    switch level {
    case 60...: "speaker.wave.3.fill"
    case 30...: "speaker.wave.2.fill"
    case 1...: "speaker.wave.1.fill"
    default: "speaker.slash.fill"
    }
  }
}
