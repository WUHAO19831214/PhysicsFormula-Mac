import AppKit
import WebKit

struct ImportedEquation {
  let value: String
  let source: String
  typealias Flavor = NSPasteboard.PasteboardType
  static let native = ["Equation Native", "MathType EF", "application/x-mathtype-mtef"].map {
    Flavor($0)
  }
  static let math = ["public.mathml", "public.mathml.presentation", "application/mathml+xml"].map {
    Flavor($0)
  }
  static let pictures: [Flavor] = [.pdf, .tiff, .png, .init("public.jpeg")]
  static let supported: [Flavor] = [.rtf, .rtfd, .html, .string] + native + math + pictures
  static let noData = Issue("未找到公式。请在 Word 单击公式外框按 ⌘C，再回这里按 ⌘V")
  static let preview = Issue("只收到图片。请在 Word 选中公式外框按 ⌘C，再回这里按 ⌘V")
  static let unavailable = Issue("Word 尚未提供公式数据，请稍后再按 ⌘V")
  static let obj = Data("\\objdata".utf8)
  static let omath = Data("{\\*\\moMath".utf8)

  static func accepts(_ sender: NSDraggingInfo) -> Bool {
    sender.draggingSource == nil && sender.draggingSourceOperationMask.contains(.copy)
      && sender.draggingPasteboard.availableType(from: supported) != nil
  }
  static func richText(_ data: Data) throws -> ImportedEquation? {
    guard data.count < 16_000_000 else { throw Issue("内容太大，请只复制一个公式") }
    let hasObject = data.range(of: obj) != nil
    let word = try wordRange(data)
    if hasObject {
      guard word == nil else { throw multiple }
      return try ImportedEquation(value: readObject(data), source: "MathType")
    }
    if let word {
      return try ImportedEquation(value: readWord(data, at: word), source: "Word")
    }
    return nil
  }

  // nil lets a normal text paste continue into MathLive. Never use image previews
  // as formula content, even when the source also offered plain text.
  static func read(_ pb: NSPasteboard, paste: Bool = false) throws -> ImportedEquation? {
    let types = Set(pb.types ?? [])
    let rich = types.contains(.rtf) ? pb.data(forType: .rtf) : nil
    var failure: Error?
    if let rich {
      do {
        if let equation = try richText(rich) {
          guard (pb.pasteboardItems?.count ?? 1) <= 1 else { throw multiple }
          return equation
        }
      } catch let issue as Issue where issue.description == multiple.description {
        throw issue
      } catch {
        // Some Word versions offer a preview or a partial object alongside
        // a full native stream. Only try other representations of this drop.
        failure = error
      }
    }
    for type in native where types.contains(type) {
      guard let data = pb.data(forType: type) else { continue }
      guard (pb.pasteboardItems?.count ?? 1) <= 1 else { throw multiple }
      do {
        let value = try data.first == 5 ? readMTEF(data) : readNative(data)
        return ImportedEquation(value: value, source: "MathType")
      } catch { failure = failure ?? error }
    }
    for type in math + [.string, .html] where types.contains(type) {
      guard let s = pb.string(forType: type), s.utf8.count < 1_000_000,
        let start = s.range(of: #"<math(?=[\s>])"#, options: .regularExpression),
        let end = s.range(of: "</math>", range: start.upperBound..<s.endIndex)
      else { continue }
      guard
        s.range(
          of: #"<math(?=[\s>])"#, options: .regularExpression,
          range: start.upperBound..<s.endIndex) == nil
      else { throw multiple }
      guard (pb.pasteboardItems?.count ?? 1) <= 1 else { throw multiple }
      let xml = String(s[start.lowerBound..<end.upperBound])
      return try ImportedEquation(value: editableMath(xml), source: "MathML")
    }
    if let failure { throw failure }
    if types.contains(.rtf) && rich == nil { throw unavailable }
    if !types.isDisjoint(with: pictures) || rich?.range(of: Data("\\pict".utf8)) != nil {
      throw preview
    }
    if paste && types.contains(.string) { return nil }
    throw noData
  }
}

// Consume the original dragging pasteboard before WebKit flattens it into HTML.
// A move operation could delete the Word selection, so only negotiate copies.
final class EquationView: WKWebView {
  var allowDrop: () -> Bool = { false }
  var dropHint: (String) -> Void = { _ in }
  var highlight: (Bool) -> Void = { _ in }
  var receive: (NSPasteboard) -> Bool = { _ in false }
  private var tracking = false
  private func track(_ active: Bool) {
    if tracking != active {
      tracking = active
      highlight(active)
    }
  }
  private func accepts(_ sender: NSDraggingInfo) -> Bool {
    allowDrop() && ImportedEquation.accepts(sender)
  }
  override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    if sender.draggingSource == nil {
      if !allowDrop() { dropHint("请先完成文字输入或关闭设置，再拖入公式") }
      else if !sender.draggingSourceOperationMask.contains(.copy) {
        dropHint("本次拖动不允许复制。请在 Word 按 ⌘C，再点「从 Word 读入」")
      }
    }
    return draggingUpdated(sender)
  }
  override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
    track(accepts(sender))
    return tracking ? .copy : []
  }
  override func draggingExited(_ sender: NSDraggingInfo?) { track(false) }
  override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool { accepts(sender) }
  override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    track(false)
    guard accepts(sender) else { return false }
    return receive(sender.draggingPasteboard)
  }
  override func concludeDragOperation(_ sender: NSDraggingInfo?) { track(false) }
  override func draggingEnded(_ sender: NSDraggingInfo) { track(false) }
}
