import AppKit
import Carbon

struct Settings: Codable {
  var enabled, hotkey, autoPaste: Bool
  var hideAfterCopy: Bool?  // nil in older profiles means keep the panel visible.
  var commonOrder: [String]?
  var format: String
  var size: Int
  var fonts: FontProfile?
  var profile: FontProfile { fonts ?? FontProfile() }
  var keys: [String: String]
  var disabled: [String]
  var global: String? { enabled && hotkey && !disabled.contains("show") ? keys["show"] : nil }
  static var url: URL {
    FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("PhysicsFormula/settings.json")
  }
  func write() throws {
    let enc = JSONEncoder()
    enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    try FileManager.default.createDirectory(
      at: Self.url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try enc.encode(self).write(to: Self.url, options: .atomic)
  }
  var object: Any { try! JSONSerialization.jsonObject(with: JSONEncoder().encode(self)) }
  func systemConflicts() -> [String] {
    var list: Unmanaged<CFArray>?
    guard enabled, CopySymbolicHotKeys(&list) == noErr,
      let shortcuts = list?.takeRetainedValue() as? [[String: Any]]
    else { return [] }
    return keys.compactMap { id, name in
      guard !disabled.contains(id), id != "show" || hotkey, let key = Binding(name) else {
        return nil
      }
      return shortcuts.contains { row in
        row["kHISymbolicHotKeyEnabled"] as? Bool == true
          && row["kHISymbolicHotKeyCode"] as? Int == Int(key.code)
          && row["kHISymbolicHotKeyModifiers"] as? Int == Int(key.flags)
      } ? id : nil
    }
  }
  func validate(_ defaults: Settings) throws {
    try profile.validate()
    guard Set(keys.keys) == Set(defaults.keys.keys), Set(disabled).isSubset(of: Set(keys.keys)),
      ["word", "mt"].contains(format), (8...24).contains(size)
    else { throw Issue("参数有误，请恢复默认设置") }
    guard Set(keys.values).count == keys.count else { throw Issue("有重复的快捷键，请换一个组合键") }
    for (id, value) in keys {
      guard let key = Binding(value), key.flags != 0 else { throw Issue("请选择修饰键加字母、数字或回车") }
      if id == "show"
        && !(value.contains("Cmd+") && (value.contains("Ctrl+") || value.contains("Alt+")))
      {
        throw Issue("全局键请用 ⌃⌘ 或 ⌥⌘ 加字母或数字")
      }
      let reserved = [
        "Cmd+Q", "Cmd+H", "Cmd+W", "Cmd+M", "Cmd+A", "Cmd+X", "Cmd+C", "Cmd+V", "Cmd+Z",
        "Shift+Cmd+Z", "Ctrl+Cmd+Q", "Ctrl+Cmd+D", "Ctrl+Cmd+F", "Ctrl+Cmd+G", "Ctrl+Cmd+Space",
        "Alt+Cmd+H", "Alt+Cmd+M", "Alt+Cmd+W", "Shift+Cmd+Q", "Alt+Shift+Cmd+Q", "Shift+Cmd+3",
        "Shift+Cmd+4", "Shift+Cmd+5", "Shift+Cmd+6", "Alt+Cmd+3", "Alt+Cmd+8", "Alt+Cmd+D",
        "Alt+Cmd+F", "Alt+Cmd+V", "Alt+Cmd+Y", "Alt+Cmd+I", "Ctrl+Cmd+1", "Ctrl+Cmd+2",
        "Ctrl+Cmd+3",
      ]
      if reserved.contains(value) { throw Issue("此组合键已预留给系统或常用编辑功能") }
    }
  }
}
struct Binding {
  static let names: [Int: String] = [
    0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B",
    12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4",
    22: "6", 23: "5", 25: "9", 26: "7", 28: "8", 29: "0", 31: "O", 32: "U", 34: "I", 35: "P",
    36: "Enter", 37: "L", 38: "J", 40: "K", 45: "N", 46: "M",
  ]
  static let mods: [(String, NSEvent.ModifierFlags, Int)] = [
    ("Ctrl", .control, controlKey), ("Alt", .option, optionKey), ("Shift", .shift, shiftKey),
    ("Cmd", .command, cmdKey),
  ]
  let code: UInt32, flags: UInt32
  init?(_ value: String) {
    let parts = value.components(separatedBy: "+")
    guard let k = Self.names.first(where: { $0.value == parts.last })?.key else { return nil }
    let mods = Self.mods.filter { parts.contains($0.0) }
    guard mods.map({ $0.0 }) == Array(parts.dropLast()) else { return nil }
    code = UInt32(k)
    flags = UInt32(mods.reduce(0) { $0 | $1.2 })
  }
  static func event(_ e: NSEvent) -> String? {
    guard let key = names[Int(e.keyCode)] else { return nil }
    return mods.filter { e.modifierFlags.contains($0.1) }.map { $0.0 + "+" }.joined() + key
  }
}
final class GlobalKey {
  var ref: EventHotKeyRef?
  var current: String?
  var handler: EventHandlerRef?
  func install() {
    var spec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, _ in
        var id = EventHotKeyID()
        guard let event,
          GetEventParameter(
            event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
            MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr, id.signature == 0x5048_5953
        else { return OSStatus(eventNotHandledErr) }
        DispatchQueue.main.async {
          NotificationCenter.default.post(name: .init("ToggleFormula"), object: nil)
        }
        return noErr
      }, 1, &spec, nil, &handler)
  }
  func update(_ name: String?) throws {
    if name == current { return }
    var next: EventHotKeyRef?
    if let name {
      guard handler != nil, let b = Binding(name),
        RegisterEventHotKey(
          b.code, b.flags, EventHotKeyID(signature: 0x5048_5953, id: 1),
          GetApplicationEventTarget(), 0, &next) == noErr
      else { throw Issue("全局键注册失败，可能已被占用，请换一个组合键") }
    }
    if let ref { UnregisterEventHotKey(ref) }
    ref = next
    current = name
  }
}
