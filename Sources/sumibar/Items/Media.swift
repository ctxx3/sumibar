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

  return .playing(describe(title: title, artist: payload["artist"] as? String))
}

private func describe(title: String, artist: String?) -> String {
  guard let artist, !artist.isEmpty else { return title }
  return "\(title) — \(artist)"
}

private let perlLoader = """
  use DynaLoader;
  my $library = DynaLoader::dl_load_file($ARGV[0], 0) or die DynaLoader::dl_error();
  my $stream = DynaLoader::dl_find_symbol($library, "sumibar_media_stream") or die DynaLoader::dl_error();
  DynaLoader::dl_install_xsub("main::stream", $stream);
  stream();
  """

private let mediaLibraryPath = Bundle.main.executableURL!
  .resolvingSymlinksInPath()
  .deletingLastPathComponent()
  .appendingPathComponent("libSumibarMedia.dylib")
  .path

final class MediaModel: ObservableObject {
  static let shared = MediaModel()

  @Published var nowPlaying: String?

  private static let streamCommand = "exec /usr/bin/perl -e \(Shell.quote(perlLoader)) \(Shell.quote(mediaLibraryPath))"
  private static let restartDelay: TimeInterval = 30

  private var stream: LineStream?

  init() {
    stream = LineStream(Self.streamCommand, restartDelay: Self.restartDelay) { [weak self] line in
      self?.apply(parseNowPlaying(line))
    }
  }

  func stop() {
    stream?.stop()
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
