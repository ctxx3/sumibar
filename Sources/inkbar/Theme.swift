import SwiftUI

// white on black with color only for alerts
enum Theme {
  static let text = Color(hex: 0xf5f5f7)
  static let secondary = Color(hex: 0xebebf5, alpha: 0.6)
  static let tertiary = Color(hex: 0xebebf5, alpha: 0.3)
  static let track = Color(hex: 0xebebf5, alpha: 0.1)
  static let red = Color(hex: 0xff453a)
  static let orange = Color(hex: 0xff9f0a)
  static let yellow = Color(hex: 0xffd60a)

  static let barHeight: CGFloat = 40
  static let groupSpacing: CGFloat = 18
  static let itemPadding: CGFloat = 6

  static let iconFont = Font.system(size: 13)

  static func labelFont(_ weight: Font.Weight = .medium, size: CGFloat = 13) -> Font {
    .system(size: size, weight: weight)
  }
}

extension Color {
  init(hex: UInt32, alpha: Double = 1) {
    let red = Double((hex >> 16) & 0xff) / 255
    let green = Double((hex >> 8) & 0xff) / 255
    let blue = Double(hex & 0xff) / 255
    self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
  }
}
