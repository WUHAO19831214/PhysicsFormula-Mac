import AppKit

// Keep the WKWebView and its editing/undo state alive in the original panel.
// The small window never takes focus from Word while being repositioned.
final class CompactPanel: NSPanel {
  let handle = CompactHandle(frame: NSRect(x: 0, y: 0, width: 120, height: 36))
  init() {
    super.init(
      contentRect: handle.frame, styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered, defer: false)
    title = "物理公式 · 已折叠"
    hidesOnDeactivate = false
    isFloatingPanel = true
    level = .floating
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    isReleasedWhenClosed = false
    isOpaque = false
    hasShadow = true
    backgroundColor = .clear
    contentView = handle
    handle.registerForDraggedTypes(ImportedEquation.supported)
    handle.isBordered = false
    handle.title = "展开物理公式"
    handle.setAccessibilityLabel("展开物理公式")
    handle.toolTip = "单击展开 · 右击设置与退出 · 可移动或拖入 Word 公式"
    handle.setAccessibilityHelp("右击或按住 Control 单击打开设置，可直接退出物理公式")
  }

  static func position(_ window: NSWindow, at corner: NSPoint, in screen: NSScreen?) {
    guard let screen = screen ?? NSScreen.main else { return }
    let space = screen.visibleFrame
    let size = window.frame.size
    let x = max(space.minX, min(space.maxX, corner.x) - size.width)
    let y = min(space.maxY, max(space.minY + size.height, corner.y))
    window.setFrameTopLeftPoint(NSPoint(x: x, y: y))
  }
}

final class CompactHandle: NSButton {
  var allowDrop: () -> Bool = { false }
  var receive: (NSPasteboard) -> Bool = { _ in false }
  private var accepting = false { didSet { if accepting != oldValue { needsDisplay = true } } }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func rightMouseDown(with event: NSEvent) {
    guard let menu else { return super.rightMouseDown(with: event) }
    NSMenu.popUpContextMenu(menu, with: event, for: self)
  }
  override func mouseDown(with event: NSEvent) {
    if event.modifierFlags.contains(.control), menu != nil {
      rightMouseDown(with: event)
      return
    }
    guard let window else { return }
    let start = window.convertPoint(toScreen: event.locationInWindow)
    let origin = window.frame.origin
    var moved = false
    while let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
      let point = window.convertPoint(toScreen: next.locationInWindow)
      let dx = point.x - start.x
      let dy = point.y - start.y
      if hypot(dx, dy) > 3 { moved = true }
      if moved {
        window.setFrameOrigin(NSPoint(x: origin.x + dx, y: origin.y + dy))
      }
      if next.type == .leftMouseUp {
        if moved {
          CompactPanel.position(window, at: window.frame.topRight, in: window.screen)
        } else {
          sendAction(action, to: target)
        }
        return
      }
    }
  }

  override func draw(_ dirtyRect: NSRect) {
    let bg = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 12, yRadius: 12)
    NSColor(calibratedRed: 0.06, green: accepting ? 0.53 : 0.40, blue: 0.37, alpha: 1).setFill()
    bg.fill()
    NSColor.white.withAlphaComponent(0.22).setStroke()
    bg.stroke()
    NSColor.white.withAlphaComponent(0.52).setFill()
    for x in [10, 14] {
      for y in [12, 17, 22] {
        NSBezierPath(ovalIn: NSRect(x: x, y: y, width: 2, height: 2)).fill()
      }
    }
    func label(_ text: String, x: CGFloat, font: NSFont) {
      let style: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.white]
      let h = text.size(withAttributes: style).height
      text.draw(at: NSPoint(x: x, y: floor((bounds.height - h) / 2)), withAttributes: style)
    }
    label(
      "ƒx", x: 25, font: NSFont(name: "Georgia-BoldItalic", size: 18) ?? .boldSystemFont(ofSize: 17)
    )
    label(accepting ? "读入" : "展开", x: 58, font: .systemFont(ofSize: 13, weight: .medium))
    let v = NSBezierPath()
    v.move(to: NSPoint(x: 96, y: 16))
    v.line(to: NSPoint(x: 101, y: 21))
    v.line(to: NSPoint(x: 106, y: 16))
    v.lineWidth = 1.7
    v.lineJoinStyle = .round
    v.lineCapStyle = .round
    NSColor.white.setStroke()
    v.stroke()
  }

  override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    draggingUpdated(sender)
  }
  override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
    accepting = allowDrop() && ImportedEquation.accepts(sender)
    return accepting ? .copy : []
  }
  override func draggingExited(_ sender: NSDraggingInfo?) { accepting = false }
  override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
    allowDrop() && ImportedEquation.accepts(sender)
  }
  override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    accepting = false
    guard prepareForDragOperation(sender) else { return false }
    return receive(sender.draggingPasteboard)
  }
  override func draggingEnded(_ sender: NSDraggingInfo) { accepting = false }
}

extension NSRect {
  var topRight: NSPoint { NSPoint(x: maxX, y: maxY) }
}
