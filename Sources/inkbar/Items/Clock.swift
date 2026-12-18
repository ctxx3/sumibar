import SwiftUI

private func makeFormatter(_ format: String) -> DateFormatter {
  let formatter = DateFormatter()
  formatter.locale = Locale(identifier: "en_US_POSIX")
  formatter.dateFormat = format
  return formatter
}

private let timeFormatter = makeFormatter("HH:mm")
private let dayFormatter = makeFormatter("EEE dd MMM")

struct ClockView: View {
  var body: some View {
    TimelineView(.everyMinute) { timeline in
      HStack(spacing: 0) {
        Text(dayFormatter.string(from: timeline.date))
          .font(Theme.labelFont())
          .foregroundStyle(Theme.secondary)
          .padding(.leading, Theme.groupSpacing)
          .padding(.trailing, 8)
        Text(timeFormatter.string(from: timeline.date))
          .font(Theme.labelFont(.semibold, size: 14))
          .foregroundStyle(Theme.text)
      }
      .fixedSize()
    }
  }
}
