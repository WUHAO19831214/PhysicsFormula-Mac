import CoreFoundation
import Foundation

private let unsupported = Issue("此 Word 公式含暂不支持的结构或字符，已保留当前公式")
private func letter(_ b: UInt8) -> Bool { (65...90).contains(b) || (97...122).contains(b) }

// Match a complete destination name, not \moMathPara or \moMathParaPr.
func wordRange(_ data: Data) throws -> Int? {
  var p = data.startIndex
  var first: Int?
  while let match = data.range(of: ImportedEquation.omath, in: p..<data.endIndex) {
    p = match.upperBound
    if p < data.endIndex, letter(data[p]) { continue }
    guard first == nil else { throw multiple }
    first = match.lowerBound
  }
  return first
}

func readWord(_ data: Data, at start: Int) throws -> String {
  let header = String(decoding: data[..<start].prefix(512_000), as: UTF8.self)
  var parser = WordMath(bytes: Bytes(data[start...].prefix(256_000)))
  let pattern = try NSRegularExpression(pattern: #"\\f(\d+)[^{}]{0,100}?\\fcharset(\d+)"#)
  let table = header as NSString
  for row in pattern.matches(in: header, range: NSRange(location: 0, length: table.length)) {
    if let n = Int(table.substring(with: row.range(at: 1))),
      let charset = Int(table.substring(with: row.range(at: 2)))
    {
      parser.fonts[n] = charset
    }
  }
  // Our RTF reserves 7... for explicit runs. Require the complete signature
  // before interpreting indices: Word can freely renumber its own font table.
  parser.hasInlineTable = header.contains(FontProfile.inlineTable)
  let root = try parser.group(0, Style(charset: header.contains("\\ansicpg936") ? 134 : 0))
  return try editableMath("<math>" + root.xml() + "</math>")
}

private struct Style {
  var charset: Int
  var italic = false, bold = false
  var family: String?
  var fallback = 1
  var encoding: String.Encoding? {
    switch charset {
    case 0, 1: return .windowsCP1252
    case 161: return .windowsCP1253
    case 134: return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(0x0632))
    default: return nil
    }
  }
}

private struct Group {
  var name = "", text = ""
  var normal = false
  var local: InlineStyle?
  var children: [Group] = []
  func child(_ name: String) -> Group? { children.first { $0.name == name } }
  func xml() throws -> String {
    func slot(_ key: String) throws -> String {
      let items = children.filter { $0.name == key }
      guard items.count == 1 else { throw unsupported }
      return try "<mrow>" + items[0].xml() + "</mrow>"
    }
    func escaped(_ s: String) -> String {
      s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;")
    }
    switch name {
    case "mr":
      guard children.isEmpty else { throw unsupported }
      let tag = normal ? "mtext" : "mi"
      let attr = local.map { " data-phys=\"\($0.id)\"" } ?? ""
      return "<" + tag + attr + ">" + escaped(text) + "</" + tag + ">"
    case "mf": return try "<mfrac>" + slot("mnum") + slot("mden") + "</mfrac>"
    case "mlimLow": return try "<munder>" + slot("me") + slot("mlim") + "</munder>"
    case "mlimUpp":
      if let content = child("me"), content.children.count == 1,
        let below = content.child("mlimLow"), let base = below.child("me"),
        let lower = below.child("mlim") {
        return try "<munderover><mrow>" + base.xml() + "</mrow><mrow>" + lower.xml()
          + "</mrow>" + slot("mlim") + "</munderover>"
      }
      return try "<mover>" + slot("me") + slot("mlim") + "</mover>"
    case "msPre":
      func pre(_ key: String) throws -> String {
        guard let node = child(key), !(try node.xml()).isEmpty else { return "<none/>" }
        return try slot(key)
      }
      return try "<mmultiscripts>" + slot("me") + "<mprescripts/>" + pre("msub") + pre("msup")
        + "</mmultiscripts>"
    case "msSup", "msSub", "msSubSup":
      let tag = ["msSup": "msup", "msSub": "msub", "msSubSup": "msubsup"][name]!
      var content = try slot("me")
      if name != "msSup" { content += try slot("msub") }
      if name != "msSub" { content += try slot("msup") }
      return "<" + tag + ">" + content + "</" + tag + ">"
    case "macc":
      guard let mark = child("maccPr")?.child("mchr")?.text,
        ["→", "\u{20d7}", "\u{0302}", "^", "ˆ"].contains(mark)
      else { throw unsupported }
      if ["\u{0302}", "^", "ˆ"].contains(mark) {
        return try "<mover>" + slot("me") + "<mo>^</mo></mover>"
      }
      return try "<mover>" + slot("me") + "<mo>→</mo></mover>"
    case "mrad":
      let index = try child("mdeg")?.xml() ?? ""
      if index.isEmpty { return try "<msqrt>" + slot("me") + "</msqrt>" }
      return try "<mroot>" + slot("me") + "<mrow>" + index + "</mrow></mroot>"
    case "md":
      let props = child("mdPr")
      let l = props?.child("mbegChr")?.text ?? "("
      let r = props?.child("mendChr")?.text ?? ")"
      guard ["(": ")", "[": "]", "{": "}", "|": "|"][l] == r || (l == "{" && r.isEmpty) || (l.isEmpty && r == "|")
      else { throw unsupported }
      return try "<mfenced open=\"\(l)\" close=\"\(r)\">" + slot("me") + "</mfenced>"
    case "mm", "meqArr":
      let rows = children.filter { $0.name == (name == "mm" ? "mmr" : "me") }
      let table = try rows.map { row -> String in
        let cells = name == "mm" ? row.children.filter { $0.name == "me" } : [row]
        return try "<mtr>" + cells.map { try "<mtd>" + $0.xml() + "</mtd>" }.joined() + "</mtr>"
      }.joined()
      return "<mtable>" + table + "</mtable>"
    case "moMath", "mlim", "me", "msub", "msup", "mnum", "mden", "mdeg", "":
      // Word sometimes leaves the last character in a plain formatting group.
      if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        guard name.isEmpty, children.isEmpty else { throw unsupported }
        let tag = normal ? "mtext" : "mi"
        let attr = local.map { " data-phys=\"\($0.id)\"" } ?? ""
      return "<" + tag + attr + ">" + escaped(text) + "</" + tag + ">"
      }
      return try children.map { try $0.xml() }.joined()
    default: throw unsupported
    }
  }
}

// Parse only the selected Office Math group. Do not render RTF, follow links,
// load pictures or evaluate any embedded data.
private struct WordMath {
  let bytes: Bytes
  var index = 0, count = 0
  var fonts: [Int: Int] = [:]
  var hasInlineTable = false
  var peek: UInt8 { index < bytes.count ? bytes[index] : 0 }
  mutating func group(_ depth: Int, _ inherited: Style) throws -> Group {
    count += 1
    guard depth < 64, count <= 3500, peek == 123 else { throw unsupported }
    index += 1
    var g = Group()
    var style = inherited
    var fallback = 0
    var buffer = Bytes()
    func flush() throws {
      if buffer.isEmpty { return }
      let enc = buffer.allSatisfy { $0 < 128 } ? .ascii : style.encoding
      guard let enc, let s = String(bytes: buffer, encoding: enc) else { throw unsupported }
      g.text += s
      buffer.removeAll(keepingCapacity: true)
    }
    func append(_ c: UInt8) {
      if fallback > 0 { fallback -= 1 } else { buffer.append(c) }
    }
    while index < bytes.count {
      let c = peek
      index += 1
      switch c {
      case 10, 13: continue
      case 123:
        try flush()
        index -= 1
        g.children.append(try group(depth + 1, style))
      case 125:
        try flush()
        if g.name.isEmpty { g.normal = !style.italic }
        return g
      case 92:
        if peek == 39 {
          index += 1
          guard index + 2 <= bytes.count,
            let b = UInt8(String(decoding: bytes[index..<(index + 2)], as: UTF8.self), radix: 16)
          else { throw unsupported }
          index += 2
          append(b)
          continue
        }
        if !letter(peek) {
          if [92, 123, 125].contains(peek) {
            append(peek)
          } else if peek == 126 {
            append(32)
          } else if peek != 42 {
            throw unsupported
          }
          index += 1
          continue
        }
        try flush()
        let start = index
        while letter(peek) { index += 1 }
        let key = String(decoding: bytes[start..<index], as: UTF8.self)
        let from = index
        if peek == 45 { index += 1 }
        while (48...57).contains(peek) { index += 1 }
        guard index - from <= 12 else { throw unsupported }
        let n = Int(String(decoding: bytes[from..<index], as: UTF8.self)) ?? 1
        if peek == 32 { index += 1 }
        if g.name.isEmpty, key.hasPrefix("m") { g.name = key }
        switch key {
        case "f":
          style.charset = fonts[n] ?? inherited.charset
          style.family = hasInlineTable && InlineStyle.families.indices.contains(n - 7)
            ? InlineStyle.families[n - 7] : nil
        case "b": style.bold = n != 0
        case "mr":
          if let family = style.family {
            g.local = InlineStyle(family: family, flags: (style.bold ? 1 : 0) + (style.italic ? 2 : 0))
          }
        case "i": style.italic = n != 0
        case "mnor": g.normal = !style.italic
        case "msty": g.normal = n < 2
        case "uc":
          guard (0...8).contains(n) else { throw unsupported }
          style.fallback = n
        case "u":
          guard (-32768...65535).contains(n),
            let scalar = UnicodeScalar(UInt16(truncatingIfNeeded: n))
          else { throw unsupported }
          g.text.unicodeScalars.append(scalar)
          fallback = style.fallback
        case "bin", "pict", "object", "field": throw unsupported
        default: break
        }
      default: append(c)
      }
    }
    throw unsupported
  }
}
