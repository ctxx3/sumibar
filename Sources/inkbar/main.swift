import AppKit

let application = NSApplication.shared
application.setActivationPolicy(.accessory)
let barController = BarController()

// stop child processes on sigterm
signal(SIGTERM, SIG_IGN)
let terminationSignalSource = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
terminationSignalSource.setEventHandler {
  WorkspacesModel.shared.stop()
  MediaModel.shared.stop()
  exit(0)
}
terminationSignalSource.resume()

application.run()
