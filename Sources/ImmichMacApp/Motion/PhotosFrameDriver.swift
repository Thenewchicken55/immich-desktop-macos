#if canImport(AppKit)
import AppKit
import QuartzCore

/// Runs a per-frame closure from the display's refresh (CADisplayLink on macOS 14+,
/// 60 Hz Timer fallback on macOS 13). The closure receives seconds since `start`
/// and returns false to stop.
@MainActor
final class PhotosFrameDriver: NSObject {
  private var displayLinkStorage: AnyObject?
  private var timer: Timer?
  private var startTime: CFTimeInterval = 0
  private var onFrame: ((Double) -> Bool)?

  var isRunning: Bool { displayLinkStorage != nil || timer != nil }

  func start(on screen: NSScreen? = NSScreen.main, _ onFrame: @escaping (Double) -> Bool) {
    stop()
    self.onFrame = onFrame
    startTime = CACurrentMediaTime()
    guard let screen else {
      // No screen (tests, headless): finish immediately at the end state.
      _ = onFrame(.greatestFiniteMagnitude)
      return
    }
    if #available(macOS 14.0, *) {
      let link = screen.displayLink(target: self, selector: #selector(tickDisplayLink(_:)))
      link.add(to: .main, forMode: .common)
      displayLinkStorage = link
    } else {
      let fallbackTimer = Timer(timeInterval: 1.0 / 60.0, target: self, selector: #selector(tickTimer(_:)), userInfo: nil, repeats: true)
      RunLoop.main.add(fallbackTimer, forMode: .common)
      timer = fallbackTimer
    }
  }

  func stop() {
    if #available(macOS 14.0, *), let link = displayLinkStorage as? CADisplayLink {
      link.invalidate()
    }
    displayLinkStorage = nil
    timer?.invalidate()
    timer = nil
    onFrame = nil
  }

  @available(macOS 14.0, *)
  @objc private func tickDisplayLink(_ link: CADisplayLink) {
    stepFrame()
  }

  @objc private func tickTimer(_ timer: Timer) {
    stepFrame()
  }

  private func stepFrame() {
    let elapsed = CACurrentMediaTime() - startTime
    if onFrame?(elapsed) != true {
      stop()
    }
  }
}
#endif
