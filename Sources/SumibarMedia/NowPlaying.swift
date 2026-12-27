import Foundation

// mediaremote refuses unentitled callers since macOS 15.4 but /usr/bin/perl is
// still allowed, so sumibar has perl load this library and call into it
// prints one json line per change: {"payload":{"playing":…,"title":…,"artist":…}}

private let mediaRemote = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW)

private func symbol<T>(_ name: String, as type: T.Type) -> T? {
  guard let pointer = dlsym(mediaRemote, name) else { return nil }
  return unsafeBitCast(pointer, to: type)
}

private typealias RegisterFunction = @convention(c) (DispatchQueue) -> Void
private typealias GetInfoFunction = @convention(c) (DispatchQueue, @escaping ([String: Any]?) -> Void) -> Void
private typealias GetIsPlayingFunction = @convention(c) (DispatchQueue, @escaping (Bool) -> Void) -> Void

private let changeNotifications = [
  "kMRMediaRemoteNowPlayingInfoDidChangeNotification",
  "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
  "kMRMediaRemoteNowPlayingApplicationDidChangeNotification",
]
private let parentCheckInterval: TimeInterval = 5
private let stopDelay: TimeInterval = 2

private var lastLine: Data?
private var pendingStop: DispatchWorkItem?

private func update(playing: Bool, info: [String: Any]?) {
  pendingStop?.cancel()
  pendingStop = nil
  guard !playing else { return emit(playing: true, info: info) }
  let stop = DispatchWorkItem { emit(playing: false, info: info) }
  pendingStop = stop
  DispatchQueue.main.asyncAfter(deadline: .now() + stopDelay, execute: stop)
}

private func emit(playing: Bool, info: [String: Any]?) {
  let payload: [String: Any] = [
    "playing": playing,
    "title": info?["kMRMediaRemoteNowPlayingInfoTitle"] as? String ?? "",
    "artist": info?["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? "",
  ]
  guard var line = try? JSONSerialization.data(withJSONObject: ["payload": payload]),
        line != lastLine
  else { return }
  lastLine = line
  line.append(UInt8(ascii: "\n"))
  FileHandle.standardOutput.write(line)
}

private func refresh(getInfo: GetInfoFunction, getIsPlaying: GetIsPlayingFunction) {
  getIsPlaying(.main) { playing in
    getInfo(.main) { info in update(playing: playing, info: info) }
  }
}

/// called by perl as an xsub, the two arguments are perl's and ignored, exits once sumibar is gone
@_cdecl("sumibar_media_stream")
public func sumibarMediaStream(_: UnsafeRawPointer?, _: UnsafeRawPointer?) {
  guard let register = symbol("MRMediaRemoteRegisterForNowPlayingNotifications", as: RegisterFunction.self),
        let getInfo = symbol("MRMediaRemoteGetNowPlayingInfo", as: GetInfoFunction.self),
        let getIsPlaying = symbol("MRMediaRemoteGetNowPlayingApplicationIsPlaying", as: GetIsPlayingFunction.self)
  else { exit(1) }

  register(.main)
  for name in changeNotifications {
    NotificationCenter.default.addObserver(forName: Notification.Name(name), object: nil, queue: .main) { _ in
      refresh(getInfo: getInfo, getIsPlaying: getIsPlaying)
    }
  }
  refresh(getInfo: getInfo, getIsPlaying: getIsPlaying)

  // reparented to launchd means sumibar is gone
  Timer.scheduledTimer(withTimeInterval: parentCheckInterval, repeats: true) { _ in
    if getppid() == 1 { exit(0) }
  }
  RunLoop.main.run()
  exit(0)
}
