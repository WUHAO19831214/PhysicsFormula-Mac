import AppKit
import CoreText

struct LetterStyle: Codable, Equatable {
  var family: String
  var italic: Bool
  init(_ family: String, _ italic: Bool = false) {
    self.family = family
    self.italic = italic
  }
}
// Stable IDs shared with the editor. The two low bits follow MTEF character styles.
struct InlineStyle: Equatable {
  static let families = ["Times New Roman", "Book Antiqua", "SimSun", "KaiTi", "Arial", "SimHei",
                         "FangSong", "Georgia", "Verdana", "Trebuchet MS", "Courier New"]
  let id: Int
  init?(_ value: Int) {
    guard value >= 0, value < Self.families.count * 4 else { return nil }
    id = value
  }
  init?(family: String, flags: Int) {
    guard let i = Self.families.firstIndex(of: family), (0...3).contains(flags) else { return nil }
    id = i * 4 + flags
  }
  // Export-only face. Keep existing inline IDs and older RTF font signatures stable.
  private init(mathFace: Void) { id = Self.families.count * 4 }
  static let mathFace = InlineStyle(mathFace: ())
  var letter: LetterStyle {
    if self == Self.mathFace { return LetterStyle("Cambria Math") }
    return LetterStyle(Self.families[id / 4], id & 2 != 0)
  }
  var bold: Bool { id & 1 != 0 }
  var marker: String { String(format: "#1a2b%02x", id) }
}

struct FontProfile: Codable, Equatable {
  var variable = LetterStyle("Times New Roman", true)
  var velocity = LetterStyle("Book Antiqua", true)
  var chinese = LetterStyle("SimSun")
  var number = LetterStyle("Times New Roman")
  var unit = LetterStyle("Times New Roman")
  var object: Any { try! JSONSerialization.jsonObject(with: JSONEncoder().encode(self)) }
  func validate() throws {
    let latin = [variable, velocity, number, unit]
    guard latin.allSatisfy({ FontLibrary.latin.contains($0.family) }),
      FontLibrary.east.contains(chinese.family), !chinese.italic
    else { throw Issue("字体设置无效，请重新选择") }
  }
  func style(_ ch: String, _ face: Face) -> LetterStyle {
    if mathLetters.contains(ch) { return LetterStyle("Cambria Math") }
    switch face {
    case .variable: return ch == "v" ? velocity : variable
    case .chinese: return chinese
    case .number: return number
    case .upright, .normal: return ch == "." ? number : unit
    default: return LetterStyle("Times New Roman", face.italic)
    }
  }
  func index(_ ch: String, _ face: Face) -> Int {
    if mathLetters.contains(ch) { return 1 }
    switch face {
    case .variable: return ch == "v" ? 3 : 0
    case .chinese: return 2
    case .number: return 4
    case .upright, .normal: return ch == "." ? 4 : 5
    default: return 6
    }
  }
  static let inlineTable = fontRecords(InlineStyle.families, offset: 7)
  var table: String {
    let items = [
      variable.family, "Cambria Math", chinese.family, velocity.family, number.family, unit.family,
      "Times New Roman",
    ]
    return Self.fontRecords(items, offset: 0)
  }
  private static func fontRecords(_ items: [String], offset: Int) -> String {
    items.enumerated().map { i, f in
      "{\\f\(i+offset)\\fnil\\fcharset\(FontLibrary.east.contains(f) ? 134:0) " + rtfText(f) + ";}"
    }.joined()
  }
}

// Use the installed Word application as a local font source. No Office font is
// copied into this app, installed globally, or embedded into distributed files.
enum FontLibrary {
  static let office: URL =
    (NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.microsoft.Word")
    ?? URL(fileURLWithPath: "/Applications/Microsoft Word.app")).appendingPathComponent(
      "Contents/Resources/DFonts")
  static let latin = [
    "Times New Roman", "Book Antiqua", "Georgia", "Arial", "Verdana", "Trebuchet MS", "Courier New",
  ]
  static let east = ["SimSun", "KaiTi", "FangSong", "SimHei"]
  static func url(_ s: LetterStyle, bold: Bool = false) -> URL? {
    let name: String
    switch s.family {
    case "Book Antiqua": name = "Book Antiqua" + (bold ? " Bold" : "") + (s.italic ? " Italic" : "") + ".ttf"
    case "Cambria Math": name = "Cambria.ttc"
    case "SimSun": name = "Simsun.ttc"
    case "KaiTi": name = "Kaiti.ttf"
    case "FangSong": name = "Fangsong.ttf"
    case "SimHei": name = "SimHei.ttf"
    default: return nil
    }
    return office.appendingPathComponent(name)
  }
  static var cache = [String: CTFont]()
  static func font(_ style: LetterStyle, bold: Bool = false) -> CTFont? {
    let key = style.family + (bold ? "-b" : "") + (style.italic ? "-i" : "-r")
    if let f = cache[key] { return f }
    var result: CTFont?
    if let url = url(style, bold: bold),
      let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL)
        as? [CTFontDescriptor]
    {
      for desc in descriptors {
        let font = CTFontCreateWithFontDescriptor(desc, 100, nil)
        if (CTFontCopyFamilyName(font) as String).lowercased() == style.family.lowercased()
          && CTFontGetSymbolicTraits(font).contains(.italicTrait) == style.italic
        {
          result = font
          break
        }
      }
    }
    if result == nil {
      var traits: NSFontTraitMask = style.italic ? .italicFontMask : []
      if bold { traits.insert(.boldFontMask) }
      if let font = NSFontManager.shared.font(
        withFamily: style.family, traits: traits, weight: bold ? 9 : 5, size: 100)
      {
        result = font as CTFont
      }
    }
    if let f = result { cache[key] = f }
    return result
  }
  static func required(_ style: LetterStyle) throws -> CTFont {
    guard let f = font(style) else { throw Issue("找不到 \(style.family)，请点「字体」选择本机可用字体") }
    return f
  }
  static var lists: [String: [String]] {
    [
      "inline": InlineStyle.families,
      "latin": latin.filter { font(LetterStyle($0)) != nil && font(LetterStyle($0, true)) != nil },
      "east": east.filter { font(LetterStyle($0)) != nil },
    ]
  }
}
extension Box {
  // Render the very same paths used by the WMF presentation at screen scale.
  var sample: [String: Any] {
    func unit(_ n: CGFloat) -> Int { Int((n * 1000).rounded()) }
    let paths = paths.map { shape in
      shape.map { path in
        "M" + path.map { p in "\(unit(p.x)) \(unit(p.y))" }.joined(separator: "L") + "Z"
      }.joined()
    }
    return [
      "view": "-160 \(unit(top)-90) \(unit(width)+320) \(unit(bottom-top)+180)",
      "width": width + 0.32, "height": bottom - top + 0.18, "paths": paths,
    ]
  }
}
