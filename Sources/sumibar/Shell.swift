import AppKit
import SwiftUI

enum Shell {
  private static let commandTimeout: TimeInterval = 10

  static let environment: [String: String] = {
    var environment = ProcessInfo.processInfo.environment
    environment["PATH"] = [
      "/opt/homebrew/bin",
      "/usr/local/bin",
      "\(NSHomeDirectory())/.orbstack/bin",
      "/usr/bin",
      "/bin",
      "/usr/sbin",
      "/sbin",
    ].joined(separator: ":")
    return environment
  }()

  static func makeProcess(_ command: String) -> (process: Process, outputPipe: Pipe) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    process.arguments = ["-c", command]
    process.environment = environment
    process.standardInput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    let outputPipe = Pipe()
    process.standardOutput = outputPipe
    return (process, outputPipe)
  }

  /// returns stdout on main and kills hung commands after a timeout
  static func run(_ command: String, completion: ((String) -> Void)? = nil) {
    let (process, outputPipe) = makeProcess(command)
    do {
      try process.run()
    } catch {
      if let completion { DispatchQueue.main.async { completion("") } }
      return
    }

    DispatchQueue.global().asyncAfter(deadline: .now() + commandTimeout) {
      if process.isRunning { process.terminate() }
    }

    DispatchQueue.global().async {
      let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
      let output = String(decoding: outputData, as: UTF8.self)
      process.waitUntilExit()
      if let completion { DispatchQueue.main.async { completion(output) } }
    }
  }

  static func quote(_ argument: String) -> String {
    let escaped = argument.replacingOccurrences(of: "'", with: "'\\''")
    return "'\(escaped)'"
  }
}

/// long lived process that streams stdout lines and restarts on exit
/// use exec so terminate reaches the real process
final class LineStream {
  private static let newline = UInt8(ascii: "\n")

  private let command: String
  private let restartDelay: TimeInterval
  private let onLine: (Data) -> Void
  private var process: Process?
  private var buffer = Data()
  private var isStopped = false

  init(_ command: String, restartDelay: TimeInterval, onLine: @escaping (Data) -> Void) {
    self.command = command
    self.restartDelay = restartDelay
    self.onLine = onLine
    start()
  }

  func stop() {
    isStopped = true
    process?.terminate()
  }

  private func start() {
    let (process, outputPipe) = Shell.makeProcess(command)

    outputPipe.fileHandleForReading.readabilityHandler = { [weak self] fileHandle in
      let chunk = fileHandle.availableData
      if chunk.isEmpty {
        fileHandle.readabilityHandler = nil
        return
      }
      DispatchQueue.main.async { self?.consume(chunk) }
    }

    process.terminationHandler = { [weak self] _ in
      let delay = self?.restartDelay ?? 0
      DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
        guard let self, !self.isStopped else { return }
        self.buffer.removeAll()
        self.start()
      }
    }

    do {
      try process.run()
      self.process = process
    } catch {}
  }

  private func consume(_ chunk: Data) {
    buffer.append(chunk)
    while let newlineIndex = buffer.firstIndex(of: Self.newline) {
      let line = Data(buffer[buffer.startIndex..<newlineIndex])
      buffer.removeSubrange(buffer.startIndex...newlineIndex)
      onLine(line)
    }
  }
}

// non key panels only get clicks via accepts first mouse
struct ClickCatcher: NSViewRepresentable {
  var action: () -> Void

  final class CatcherView: NSView {
    var action: () -> Void = {}
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) { action() }
  }

  func makeNSView(context: Context) -> CatcherView { CatcherView() }

  func updateNSView(_ catcherView: CatcherView, context: Context) {
    catcherView.action = action
  }
}

extension View {
  func onClick(run command: String) -> some View {
    overlay(ClickCatcher { Shell.run(command) })
  }
}
