import Darwin
import SwiftUI

/// busy fraction between two snapshots
/// counters are 32 bit and wrap
func cpuLoad(_ previousTicks: [UInt32], _ currentTicks: [UInt32]) -> Double {
  guard previousTicks.count == currentTicks.count, !currentTicks.isEmpty else { return 0 }

  var totalTicks: UInt64 = 0
  var idleTicks: UInt64 = 0
  for index in currentTicks.indices {
    let elapsed = UInt64(currentTicks[index] &- previousTicks[index])
    totalTicks += elapsed
    let isIdleCounter = index % Int(CPU_STATE_MAX) == Int(CPU_STATE_IDLE)
    if isIdleCounter { idleTicks += elapsed }
  }

  guard totalTicks > 0 else { return 0 }
  return Double(totalTicks - idleTicks) / Double(totalTicks)
}

/// user system idle nice per core
func cpuTicks() -> [UInt32] {
  var coreCount: natural_t = 0
  var processorInfo: processor_info_array_t?
  var infoCount: mach_msg_type_number_t = 0

  let result = host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &coreCount, &processorInfo, &infoCount)
  guard result == KERN_SUCCESS, let processorInfo else { return [] }

  defer {
    let byteCount = vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride)
    vm_deallocate(mach_task_self_, vm_address_t(bitPattern: processorInfo), byteCount)
  }
  return (0..<Int(infoCount)).map { UInt32(bitPattern: processorInfo[$0]) }
}

// about three minutes of history
final class CPUModel: ObservableObject {
  static let shared = CPUModel()
  static let sampleCount = 36
  private static let sampleInterval: TimeInterval = 5

  @Published var samples = [Double](repeating: 0, count: sampleCount)

  private var previousTicks = cpuTicks()
  private var timer: Timer?

  init() {
    timer = Timer.scheduledTimer(withTimeInterval: Self.sampleInterval, repeats: true) { [weak self] _ in
      self?.recordSample()
    }
    timer?.tolerance = 1
  }

  private func recordSample() {
    let currentTicks = cpuTicks()
    let load = cpuLoad(previousTicks, currentTicks)
    samples = Array((samples + [load]).suffix(Self.sampleCount))
    previousTicks = currentTicks
  }
}

struct CPUView: View {
  @ObservedObject private var model = CPUModel.shared

  var body: some View {
    Canvas { context, size in
      let line = sparklinePath(in: size)

      var filledArea = line
      filledArea.addLine(to: CGPoint(x: size.width, y: size.height))
      filledArea.addLine(to: CGPoint(x: 0, y: size.height))
      filledArea.closeSubpath()

      context.fill(filledArea, with: .color(Theme.tertiary))
      context.stroke(line, with: .color(lineColor), lineWidth: 1.2)
    }
    .frame(width: CGFloat(CPUModel.sampleCount), height: 16)
    .background(Theme.track)
    .clipShape(RoundedRectangle(cornerRadius: 3))
    .padding(.horizontal, Theme.itemPadding)
  }

  private var lineColor: Color {
    let currentLoad = model.samples.last ?? 0
    if currentLoad >= 0.75 { return Theme.red }
    if currentLoad >= 0.4 { return Theme.yellow }
    return Theme.text
  }

  private func sparklinePath(in size: CGSize) -> Path {
    let horizontalStep = size.width / CGFloat(model.samples.count - 1)
    var path = Path()
    for (index, sample) in model.samples.enumerated() {
      let clampedSample = min(max(sample, 0), 1)
      let point = CGPoint(x: CGFloat(index) * horizontalStep, y: size.height * (1 - clampedSample))
      if index == 0 {
        path.move(to: point)
      } else {
        path.addLine(to: point)
      }
    }
    return path
  }
}
