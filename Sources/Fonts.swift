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
    switch face {
    case .variable: return ch == "v" ? velocity : variable
    case .chinese: return chinese
    case .number: return number
    case .upright, .normal: return ch == "." ? number : unit
    default: return LetterStyle("Times New Roman", face.italic)
    }
  }
  func index(_ ch: String, _ face: Face) -> Int {
    switch face {
    case .variable: return ch == "v" ? 3 : 0
    case .chinese: return 2
    case .number: return 4
    case .upright, .normal: return ch == "." ? 4 : 5
    default: return 6
    }
  }
  var table: String {
    let items = [
      variable.family, "Cambria Math", chinese.family, velocity.family, number.family, unit.family,
      "Times New Roman",
    ]
    return items.enumerated().map { i, f in
      "{\\f\(i)\\fnil\\fcharset\(i==2 ? 134:0) " + rtfText(f) + ";}"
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
  static func url(_ s: LetterStyle) -> URL? {
    let name: String
    switch s.family {
    case "Book Antiqua": name = s.italic ? "Book Antiqua Italic.ttf" : "Book Antiqua.ttf"
    case "SimSun": name = "Simsun.ttc"
    case "KaiTi": name = "Kaiti.ttf"
    case "FangSong": name = "Fangsong.ttf"
    case "SimHei": name = "SimHei.ttf"
    default: return nil
    }
    return office.appendingPathComponent(name)
  }
  static var cache = [String: CTFont]()
  static func font(_ style: LetterStyle) -> CTFont? {
    let key = style.family + (style.italic ? "-i" : "-r")
    if let f = cache[key] { return f }
    var result: CTFont?
    if let url = url(style),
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
      if let font = NSFontManager.shared.font(
        withFamily: style.family, traits: style.italic ? .italicFontMask : [], weight: 5, size: 100)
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
