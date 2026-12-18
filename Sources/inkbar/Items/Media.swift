import Foundation
import SwiftUI

enum NowPlayingUpdate: Equatable {
  case unrelated
  case stopped
  case playing(String)
}

func parseNowPlaying(_ line: Data) -> NowPlayingUpdate {
  guard let message = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
        let payload = message["payload"] as? [String: Any]
  else { return .unrelated }

  guard payload["playing"] as? Bool == true,
        let title = payload["title"] as? String,
        !title.isEmpty
  else { return .stopped }

  let artist = payload["artist"] as? String ?? ""
  return .playing(artist.isEmpty ? title : "\(title) — \(artist)")
}

// mediaremote is private so we go through media control
final class MediaModel: ObservableObject {
  static let shared = MediaModel()

  @Published var nowPlaying: String?

  private static let streamCommand = "exec media-control stream --no-diff --no-artwork"
  private static let killAdapterCommand = "pkill -f 'mediaremote-adapter\\.pl.* stream --no-diff'"
  private static let restartDelay: TimeInterval = 30

  private var stream: LineStream?

  init() {
    // kill any stale listener first
    Shell.run(Self.killAdapterCommand) { [weak self] _ in
      self?.stream = LineStream(Self.streamCommand, restartDelay: Self.restartDelay) { line in
        self?.apply(parseNowPlaying(line))
      }
    }
  }

  // kill the perl adapter too or it outlives us
  func stop() {
    stream?.stop()
    let (killProcess, _) = Shell.makeProcess(Self.killAdapterCommand)
    try? killProcess.run()
    killProcess.waitUntilExit()
  }

  private func apply(_ update: NowPlayingUpdate) {
    let newValue: String?
    switch update {
    case .unrelated: return
    case .stopped: newValue = nil
    case .playing(let description): newValue = description
    }
    if newValue != nowPlaying { nowPlaying = newValue }
  }
}

struct MediaView: View {
  @ObservedObject private var model = MediaModel.shared

  private let maxLength = 40

  var body: some View {
    if let nowPlaying = model.nowPlaying {
      HStack(spacing: Theme.itemPadding) {
        Icon(name: "music.note", color: Theme.tertiary)
        // not fixed size so it truncates first
        Text(truncated(nowPlaying))
          .font(Theme.labelFont())
          .foregroundStyle(Theme.secondary)
          .lineLimit(1)
      }
      .padding(.leading, Theme.groupSpacing)
    }
  }

  private func truncated(_ text: String) -> String {
    guard text.count > maxLength else { return text }
    return text.prefix(maxLength - 1) + "…"
  }
}
