import Foundation
import Testing
@testable import inkbar

@Test func workspacesParse() throws {
  let output = """
    1:true
    11:false
    ---
    1|com.apple.Terminal
    1|com.apple.Terminal
    2|net.imput.helium
    11|com.apple.finder
    3|

    """
  let workspaces = try #require(parseWorkspaces(output))
  // numeric order and empty workspaces dropped
  #expect(workspaces.map(\.id) == ["1", "2", "11"])
  #expect(workspaces[0] == Workspace(id: "1", appBundleIDs: ["com.apple.Terminal"], state: .focused))
  #expect(workspaces[1].state == .occupied)
  #expect(workspaces[2].state == .visible)
  #expect(parseWorkspaces("garbage") == nil)
  // aerospace not running
  #expect(parseWorkspaces("---\n") == [])
}

@Test func cpuLoadMath() {
  // two cores with user system idle nice
  #expect(cpuLoad([0, 0, 0, 0, 0, 0, 0, 0], [10, 0, 10, 0, 0, 0, 20, 0]) == 0.25)
  // 32 bit counter wraparound
  #expect(cpuLoad([UInt32.max - 4, 0, 0, 0], [5, 0, 10, 0]) == 0.5)
  #expect(cpuLoad([1, 2, 3, 4], [1, 2, 3, 4]) == 0)
  #expect(cpuLoad([], cpuTicks()) == 0)
}

@Test func mediaLines() {
  func line(_ text: String) -> Data { Data(text.utf8) }
  #expect(parseNowPlaying(line(#"{"payload":{"playing":true,"title":"So What","artist":"Miles Davis"}}"#))
    == .playing("So What — Miles Davis"))
  #expect(parseNowPlaying(line(#"{"payload":{"playing":true,"title":"So What"}}"#)) == .playing("So What"))
  #expect(parseNowPlaying(line(#"{"payload":{"playing":false,"title":"So What"}}"#)) == .stopped)
  #expect(parseNowPlaying(line(#"{"payload":{}}"#)) == .stopped)
  #expect(parseNowPlaying(line("not json")) == .unrelated)
}

@Test func containers() {
  #expect(containerNames("web\tweb-db-1\nweb\tweb-app-1\n\tredis\n") == ["redis", "web"])
  #expect(containerNames("") == [])
}

@Test func focusedLayout() {
  #expect(splitFocusedLayout("floating\n===\n1:true\n---\n") == ("floating", "1:true\n---\n"))
  // no focused window
  #expect(splitFocusedLayout("===\n---\n") == ("", "---\n"))
  // no separator means not floating
  #expect(splitFocusedLayout("1:true\n---\n").layout == "")
}
