import Foundation

struct Issue: Error, CustomStringConvertible {
  let description: String
  init(_ text: String) { description = text }
}
// These mathematical letters have single, standardized BMP code points.
// A classic MTEF CHAR record cannot carry a supplementary Unicode scalar.
let mathLetters = Set("ℬℰℱℋℐℒℳℛℯℊℴℓℂℍℕℙℚℝℤℏ".map(String.init))

enum Face: Int {
  case normal = 1
  case upright, variable, greek, capital, symbol
  case number = 8
  case extra = 11
  case chinese
  case space = 24
  var italic: Bool { self == .variable || self == .greek }
}

struct ScriptFormat {
  let points: Int?
  let alignment: String
  init(_ element: XMLElement?, left: Bool) throws {
    let raw = element?.attribute(forName: "data-pt")?.stringValue
    points = raw.flatMap(Int.init)
    alignment = element?.attribute(forName: "data-align")?.stringValue ?? (left ? "right" : "left")
    guard raw == nil || (4...24).contains(points ?? 0),
      ["left", "center", "right"].contains(alignment) else { throw Issue("上下标格式无效") }
  }
  var fraction: CGFloat { alignment == "right" ? 1 : alignment == "center" ? 0.5 : 0 }
  var rtfSize: String { points.map { "\\fs\($0 * 2) " } ?? "" }
}
struct ScriptPair {
  let left: Bool
  let low: ScriptFormat
  let high: ScriptFormat
  init(_ left: Bool, _ low: XMLElement?, _ high: XMLElement?) throws {
    self.left = left
    self.low = try ScriptFormat(low, left: left)
    self.high = try ScriptFormat(high, left: left)
  }
}

indirect enum Formula {
  case token(String, Face, InlineStyle? = nil)
  case row([Formula])
  case fraction(Formula, Formula)
  case script(Formula, Formula?, Formula?, ScriptPair)
  case radical(Formula, Formula?)
  case vector(Formula)
  case hat(Formula)
  case limits(Formula, Formula?, Formula?)
  case fence(String, Formula, String)
  case matrix([[Formula]])

  static func read(_ xml: String) throws -> Formula {
    guard xml.utf8.count < 75000, !xml.contains("<!"), !xml.contains("<?") else {
      throw Issue("公式过长或含不支持的标记")
    }
    let doc = try XMLDocument(xmlString: xml, options: [.nodeLoadExternalEntitiesNever])
    guard let root = doc.rootElement() else { throw Issue("请先输入公式") }
    var count = 0
    func parse(_ e: XMLElement, _ depth: Int, _ normal: Bool = false) throws -> Formula {
      count += 1
      guard depth <= 32, count < 650 else { throw Issue("公式太复杂，请分段输入") }
      let tag = e.localName ?? ""
      let nodes = (e.children ?? []).compactMap { $0 as? XMLElement }
      let variant = e.attribute(forName: "mathvariant")?.stringValue
      let upright = normal || variant == "normal" || tag == "mtext"
      func sub(_ i: Int) throws -> Formula {
        guard nodes.indices.contains(i) else {
          switch tag {
          case "msub": throw Issue("下标缺少内容或对应的底数，请检查下标位置")
          case "msup": throw Issue("上标缺少内容或对应的底数，请检查上标位置")
          case "msubsup": throw Issue("请检查上下标中的底数、下标和上标")
          case "mfrac": throw Issue("请检查分式的分子和分母")
          case "mroot": throw Issue("请检查根指数和被开方数")
          default: throw Issue("请填完整公式槽位")
          }
        }
        return try parse(nodes[i], depth + 1, upright)
      }
      func build(_ x: [Formula]) throws -> Formula {
        guard !x.isEmpty else { throw Issue("还有空白槽位，请填完再复制") }
        return x.count == 1 ? x[0] : .row(x)
      }
      switch tag {
      case "math", "mrow", "mstyle", "mtd", "mpadded":
        let children = try nodes.indices.map(sub).filter {
          if case .row(let a) = $0 { return !a.isEmpty }
          return true
        }
        if children.count > 1, case .token(let l, _, _) = children[0] {
          if l == "{", children.count == 2, case .matrix = children[1] {
            return .fence(l, children[1], "")
          }
          if children.count >= 3, case .token(let r, _, _) = children.last!,
            ["(": ")", "[": "]", "{": "}", "|": "|"][l] == r
          {
            return .fence(l, try build(Array(children.dropFirst().dropLast())), r)
          }
        }
        if tag == "mrow", children.count > 1, case .token("|", _, _) = children.last! {
          return .fence("", try build(Array(children.dropLast())), "|")
        }
        return try build(children)
      case "mi", "mn", "mo", "mtext", "ms":
        let local: InlineStyle?
        if let raw = e.attribute(forName: "data-phys")?.stringValue {
          guard let code = Int(raw), let style = InlineStyle(code) else { throw Issue("选区字体无效") }
          local = style
        } else { local = nil }
        var chars = [Formula]()
        for c in (e.stringValue ?? "").unicodeScalars {
          let n = c.value
          if (0x2061...0x2064).contains(n) || [0x200B, 0xFE0F, 0xFE00].contains(n) { continue }
          guard n < 65536, n >= 32, !["□", "▢", "⬚", "�", "￼"].contains(String(c)) else {
            throw Issue("请填完整公式，或删除不支持的字符")
          }
          var s = String(c)
          if s == "-" { s = "−" }
          if s == "ϕ" { s = "φ" }
          let face: Face
          if mathLetters.contains(s) {
            face = .upright
          } else if CharacterSet.whitespaces.contains(c) {
            s = "\u{2009}"
            face = .space
          } else if (0x3400...0x9fff).contains(n) || (0x3000...0x303f).contains(n) {
            face = .chinese
          } else if CharacterSet.decimalDigits.contains(c) {
            face = .number
          } else if (0x370...0x3ff).contains(n)
            && (!upright || CharacterSet.uppercaseLetters.contains(c))
          {
            face = CharacterSet.uppercaseLetters.contains(c) ? .capital : .greek
          } else if s == "." {
            face = .upright
          } else if tag == "mo" || !CharacterSet.letters.contains(c) {
            face = .symbol
          } else if upright
            || (tag == "mi"
              && ["sin", "cos", "tan", "log", "ln", "lim", "max", "min"].contains(
                e.stringValue ?? ""))
          {
            face = .upright
          } else {
            face = .variable
          }
          chars.append(.token(s, face, local))
        }
        return chars.count == 1 ? chars[0] : .row(chars)
      case "mspace": return .token("\u{2009}", .space)
      case "mfrac": return try .fraction(sub(0), sub(1))
      case "msqrt": return try .radical(build(nodes.indices.map(sub)), nil)
      case "mroot": return try .radical(sub(0), sub(1))
      case "munder", "munderover":
        let original = try sub(0)
        let base: Formula = nodes[0].stringValue == "lim"
          ? .row("lim".map { .token(String($0), .upright) }) : original
        return try .limits(base, sub(1), tag == "munderover" ? sub(2) : nil)
      case "msub":
        return try .script(sub(0), sub(1), nil, ScriptPair(false, nodes[1], nil))
      case "msup":
        return try .script(sub(0), nil, sub(1), ScriptPair(false, nil, nodes[1]))
      case "msubsup":
        return try .script(sub(0), sub(1), sub(2), ScriptPair(false, nodes[1], nodes[2]))
      case "mmultiscripts":
        guard nodes.count == 4, nodes[1].localName == "mprescripts",
          nodes[2].localName != "none" || nodes[3].localName != "none"
        else { throw Issue("请检查左侧上下标和主体") }
        return try .script(sub(0), nodes[2].localName == "none" ? nil : sub(2),
          nodes[3].localName == "none" ? nil : sub(3), ScriptPair(true, nodes[2], nodes[3]))
      case "mover":
        if e.attribute(forName: "accent")?.stringValue != "true",
          nodes.count == 2, nodes[1].localName != "mo" {
          return try .limits(sub(0), nil, sub(1))
        }
        if nodes.count == 2, ["^", "\u{0302}", "ˆ"].contains(nodes[1].stringValue ?? "") {
          return try .hat(sub(0))
        }
        guard nodes.count == 2, ["→", "\u{20d7}", "⟶"].contains(nodes[1].stringValue ?? "") else {
          throw Issue("上方重音支持矢量箭头和单位向量帽")
        }
        return try .vector(sub(0))
      case "mfenced":
        return try .fence(
          e.attribute(forName: "open")?.stringValue ?? "(", build(nodes.indices.map(sub)),
          e.attribute(forName: "close")?.stringValue ?? ")")
      case "mtable":
        var rows = [[Formula]]()
        for tr in nodes {
          let cells = (tr.children ?? []).compactMap { $0 as? XMLElement }
          let row = try cells.map { try parse($0, depth + 1) }
          guard !row.isEmpty, row.count <= 10, row.count == (rows.first?.count ?? row.count) else {
            throw Issue("请补齐各行方程的槽位")
          }
          rows.append(row)
        }
        guard !rows.isEmpty, rows.count <= 12 else { throw Issue("方程组可输入 1–12 行") }
        // An explicit equation column keeps '=' aligned in both programs.
        if rows[0].count == 2
          && rows.allSatisfy({
            if case .row(let a) = $0[1], a.count > 1, case .token("=", _, _) = a[0] { return true }
            return false
          })
        {
          rows = rows.map { r in
            if case .row(let a) = r[1] { return [r[0], a[0], .row(Array(a.dropFirst()))] }
            return r
          }
        }
        return .matrix(rows)
      default: throw Issue("暂不支持 \(tag)，已保留原公式")
      }
    }
    return try parse(root, 0)
  }

  // Word consumes structured Office Math in RTF. Only the character runs use
  // the selected font profile, leaving spacing and operators to Word.
  func word(_ fonts: FontProfile) -> String {
    let ctrl = #"{\mctrlPr\f1 }"#
    switch self {
    case .token(let s, let f, let style):
      let t = rtfText(s)
      if let style {
        return #"{\f\#(7 + style.id / 4)\b\#(style.bold ? 1 : 0)\i\#(style.letter.italic ? 1 : 0)\noproof {\mr\mnor \#(t)}}"#
      }
      if f == .symbol { return #"{\f1\i {\mr\mscr0\msty2 \#(t)}}"# }
      return
        #"{\f\#(fonts.index(s,f))\i\#(fonts.style(s,f).italic ? 1 : 0)\noproof {\mr\mnor \#(t)}}"#
    case .row(let items): return items.map { $0.word(fonts) }.joined()
    case .fraction(let a, let b):
      return #"{\mf{\mfPr\#(ctrl)}{\mnum\#(a.word(fonts))}{\mden\#(b.word(fonts))}}"#
    case .limits(let x, let lower, let upper):
      var body = x.word(fonts)
      if let lower {
        body = #"{\mlimLow{\mlimLowPr\#(ctrl)}{\me\#(body)}{\mlim\#(lower.word(fonts))}}"#
      }
      if let upper {
        body = #"{\mlimUpp{\mlimUppPr\#(ctrl)}{\mlim\#(upper.word(fonts))}{\me\#(body)}}"#
      }
      return body
    case .hat(let x): return #"{\macc{\maccPr{\mchr \u770?}\#(ctrl)}{\me\#(x.word(fonts))}}"#
    case .vector(let x): return #"{\macc{\maccPr{\mchr \u8407?}\#(ctrl)}{\me\#(x.word(fonts))}}"#
    case .radical(let x, let n):
      return
        #"{\mrad{\mradPr{\mdegHide \#(n == nil ? "on":"off")}\#(ctrl)}{\mdeg\#(n?.word(fonts) ?? "")}{\me\#(x.word(fonts))}}"#
    case .fence(let l, let x, let r):
      return
        #"{\md{\mdPr{\mbegChr \#(rtfText(l))}{\mendChr \#(rtfText(r))}\#(ctrl)}{\me\#(x.word(fonts))}}"#
    case .script(let x, let b, let t, let pair):
      if pair.left {
        let low = b.map { pair.low.rtfSize + $0.word(fonts) } ?? ""
        let high = t.map { pair.high.rtfSize + $0.word(fonts) } ?? ""
        return #"{\msPre{\msPrePr\#(ctrl)}{\msub\#(low)}{\msup\#(high)}{\me\#(x.word(fonts))}}"#
      }
      let k = b == nil ? "msSup" : t == nil ? "msSub" : "msSubSup"
      let low = b.map { "{\\msub" + pair.low.rtfSize + $0.word(fonts) + "}" } ?? ""
      let high = t.map { "{\\msup" + pair.high.rtfSize + $0.word(fonts) + "}" } ?? ""
      return "{\\\(k){\\\(k)Pr\(ctrl)}{\\me\(x.word(fonts))}\(low)\(high)}"
    case .matrix(let rows):
      let parts = rows.map { r in "{\\mmr" + r.map { "{\\me" + $0.word(fonts) + "}" }.joined() + "}"
      }
      .joined()
      return
        #"{\mm{\mmPr{\mplcHide on}{\mcSp 0}{\mcGpRule 4}{\mcGp 0}{\mmcs{\mmc{\mmcPr{\mcount \#(rows[0].count)}{\mmcJc center}}}}\#(ctrl)}\#(parts)}"#
    }
  }
}
func rtfText(_ value: String) -> String {
  value.utf16.map { n in
    if [92, 123, 125].contains(n) { return "\\" + String(UnicodeScalar(n)!) }
    return n >= 32 && n < 127 ? String(UnicodeScalar(n)!) : "\\u\(Int16(bitPattern:n))?"
  }.joined()
}
func rtf(_ contents: String, _ size: Int, _ fonts: FontProfile = FontProfile()) -> Data {
  // Only an explicit run requests the extra font records.
  let inline = contents.contains(#"{\mmath"#)
    && (contents.contains(#"\b0\i"#) || contents.contains(#"\b1\i"#))
  let table = fonts.table + (inline ? FontProfile.inlineTable : "")
  return Data(
    (#"{\rtf1\ansi\ansicpg1252\deff0\uc1{\fonttbl\#(table)}\pard\plain\fs"#
      + "\(size*2) " + contents + "}").utf8)
}
