import Foundation

// Never activate an embedded object. Only decode a bounded, complete equation.
private let invalid = Issue("无法识别此 MathType 对象。请在 Word 单击公式外框，按 ⌘C 后重试")
let multiple = Issue("一次只能读入一个公式，请在 Word 单独选中它再复制")
private let marker = Data("\\objdata".utf8)

func readObject(_ data: Data) throws -> String {
  guard data.count < 16_000_000, let hit = data.range(of: marker) else { throw invalid }
  guard data.range(of: marker, in: hit.upperBound..<data.endIndex) == nil else { throw multiple }
  let raw = Bytes(data[hit.upperBound...].prefix(2_000_000))
  var i = 0
  var bytes = Data()
  while i < raw.count, [9, 10, 13, 32].contains(raw[i]) { i += 1 }
  if raw[i...].starts(with: "\\bin".utf8) {
    i += 4
    var size = 0
    while i < raw.count, (48...57).contains(raw[i]) {
      size = size * 10 + Int(raw[i] - 48)
      guard size < 1_000_000 else { throw invalid }
      i += 1
    }
    if i < raw.count, raw[i] == 32 { i += 1 }
    guard size > 0, i + size <= raw.count else { throw invalid }
    bytes = Data(raw[i..<(i + size)])
  } else {
    var hi: UInt8?
    for c in raw[i...] {
      if c == 125 { break }
      if [9, 10, 13, 32].contains(c) { continue }
      let n: UInt8
      switch c {
      case 48...57: n = c - 48
      case 65...70: n = c - 55
      case 97...102: n = c - 87
      default: throw invalid
      }
      if let h = hi {
        bytes.append(h * 16 + n)
        hi = nil
      } else {
        hi = n
      }
    }
    guard hi == nil else { throw invalid }
  }
  return try readNative(bytes)
}

// Word can relocate sectors when it adds an OlePres preview. Follow both
// allocation tables, even if an Equation Native header is visible in raw data.
private struct EquationStorage {
  static let signature = Data([208, 207, 17, 224, 161, 177, 26, 225])
  private static let end = 0xfffffffe
  let bytes: Bytes

  private func number(_ b: Bytes, _ p: Int, _ width: Int = 4) throws -> Int {
    guard p >= 0, p <= b.count - width else { throw invalid }
    return (0..<width).reduce(0) { $0 | Int(b[p + $1]) << (8 * $1) }
  }

  func extract() throws -> Data {
    let shift = try number(bytes, 30, 2)
    guard bytes.count >= 512, shift == 9 || shift == 12,
      try number(bytes, 28, 2) == 0xfffe, try number(bytes, 32, 2) == 6,
      try number(bytes, 56) == 4096 else { throw invalid }
    let sector = 1 << shift
    func block(_ file: Bytes, _ start: Int, _ width: Int) throws -> ArraySlice<UInt8> {
      guard start >= 0, start <= file.count - width else { throw invalid }
      return file[start..<(start + width)]
    }
    // The input limit is 1 MB, well within the 109 inline FAT pointers.
    let count = try number(bytes, 44)
    guard (1...109).contains(count) else { throw invalid }
    var fat = Bytes()
    for i in 0..<count {
      let id = try number(bytes, 76 + i * 4)
      fat += try block(bytes, (id + 1) * sector, sector)
    }
    func chain(_ id: Int, _ length: Int?, _ file: Bytes, _ table: Bytes,
               _ width: Int, _ base: Int) throws -> Bytes {
      var next = id, seen = Set<Int>(), result = Bytes()
      while next != Self.end {
        guard seen.insert(next).inserted, result.count < (length ?? file.count) else { throw invalid }
        result += try block(file, base + next * width, width)
        next = try number(table, next * 4)
      }
      if let length {
        guard length <= result.count else { throw invalid }
        return Array(result.prefix(length))
      }
      return result
    }
    func stream(_ start: Int, _ size: Int?) throws -> Bytes {
      try chain(start, size, bytes, fat, sector, sector)
    }
    let dir = try stream(number(bytes, 48), nil)
    guard dir.count >= 128, dir[66] == 5 else { throw invalid }
    let name = ("Equation Native\0").utf16.flatMap { word16(Int($0)) }
    let hits = stride(from: 128, to: dir.count, by: 128).filter {
      dir[$0 + 66] == 2 && dir[$0 + 64] == name.count && dir[$0...].starts(with: name)
    }
    guard hits.count == 1, let e = hits.first else { throw invalid }
    let start = try number(dir, e + 116), size = try number(dir, e + 120)
    guard (28...32796).contains(size), try number(dir, e + 124) == 0 else { throw invalid }
    if size >= 4096 { return try Data(stream(start, size)) }
    let mini = try stream(number(dir, 116), number(dir, 120))
    let miniFAT = try stream(number(bytes, 60), number(bytes, 64) * sector)
    return try Data(chain(start, size, mini, miniFAT, 64, 0))
  }
}

func readNative(_ container: Data) throws -> String {
  guard container.count < 1_000_000 else { throw invalid }
  let object: Data
  if let offset = container.range(of: EquationStorage.signature)?.lowerBound,
    offset - container.startIndex < 512 {
    object = try EquationStorage(bytes: Bytes(container[offset...])).extract()
  } else {
    object = container
  }
  // Equation Native header: cbHdr, version, clipboard format, cbObject, reserved.
  // The clipboard format number and writing application's name vary across hosts.
  let prefix = Data(word16(28) + word32(0x20000))
  var p = object.startIndex
  while let header = object.range(of: prefix, in: p..<object.endIndex) {
    let h = header.lowerBound
    let start = h + 28
    guard start < object.endIndex else { break }
    p = header.upperBound
    if object[start] != 5 { continue }
    let size = (0..<4).reduce(0) { $0 + (Int(object[h + 8 + $1]) << (8 * $1)) }
    guard (10...32768).contains(size), start + size <= object.endIndex else { continue }
    return try readMTEF(Data(object[start..<(start + size)]))
  }
  throw invalid
}

func readMTEF(_ data: Data) throws -> String {
  guard data.count <= 32768 else { throw invalid }
  var r = Reader(data: Bytes(data))
  try r.expect(5)
  guard try r.take() <= 1 else { throw invalid }
  try r.expect(0)
  _ = try r.take()
  _ = try r.take()
  try r.cstring()
  guard try r.take() <= 1 else { throw invalid }
  try r.definitions()
  let result = try r.slot(0)
  try r.expect(0)
  guard !result.isEmpty, r.pos == r.data.count else { throw invalid }
  return result
}

func editableMath(_ xml: String) throws -> String {
  var styles = [InlineStyle]()
  let content = try Formula.read(xml).mtef(0, &styles)
  guard content.count < 32768 else { throw invalid }
  var reader = Reader(data: content + [0], styles: styles.map { $0 })
  let result = try reader.line(0)
  guard !result.isEmpty, reader.pos == reader.data.count else { throw invalid }
  return result
}
private struct Reader {
  let data: Bytes
  var fonts = [String]()
  var styles = [InlineStyle?]()
  var pos = 0
  mutating func take() throws -> Int {
    guard pos < data.count else { throw invalid }
    defer { pos += 1 }
    return Int(data[pos])
  }
  mutating func expect(_ x: Int) throws { guard try take() == x else { throw invalid } }
  @discardableResult mutating func cstring() throws -> String {
    let start = pos
    for _ in 0..<512 {
      if try take() == 0 { return String(decoding: data[start..<(pos - 1)], as: UTF8.self) }
    }
    throw invalid
  }
  mutating func integer() throws -> Int {
    let byte = try take()
    return byte < 255 ? byte : try take() + 256 * take()
  }
  mutating func dimensions() throws {
    let count = try take()
    var nibble = 2 * pos
    for _ in 0..<count {
      nibble += 1  // units
      while true {
        guard nibble < data.count * 2 else { throw invalid }
        let n = Int(data[nibble / 2]) >> (nibble % 2 == 0 ? 4 : 0)
        nibble += 1
        if n & 15 == 15 { break }
      }
    }
    pos = (nibble + 1) / 2
  }
  mutating func fontStyle() throws {
    let idx = try integer() - 1, flags = try take()
    guard fonts.indices.contains(idx), styles.count < 127 else { throw invalid }
    styles.append(InlineStyle(family: fonts[idx], flags: flags))
  }
  mutating func definitions() throws {
    while pos < data.count {
      switch data[pos] {
      case 1: return
      case 10...14: pos += 1
      case 8:
        pos += 1
        try fontStyle()
      case 17:
        pos += 1
        _ = try integer()
        let family = try cstring()
        fonts.append(family)
      case 18:
        pos += 1
        try expect(0)
        try dimensions()
        try dimensions()
        let styles = try take()
        for _ in 0..<styles { if try integer() != 0 { _ = try take() } }
      case 19:
        pos += 1
        try cstring()
      default: throw invalid
      }
    }
    throw invalid
  }
  mutating func char() throws -> String {
    let opt = try take()
    let face = try take() - 128
    let n = try take() + 256 * take()
    if opt == 4 { _ = try take() } else if opt != 0 { throw invalid }
    guard n >= 32, let scalar = UnicodeScalar(n) else { throw invalid }
    let s = String(scalar)
    if mathLetters.contains(s), face >= 0 || (styles.indices.contains(-face - 1) && (styles[-face - 1] == nil || styles[-face - 1] == .mathFace)) {
      return "\\text{" + s + "}"
    }
    if face == 24 { return "\\," }
    if face == 22 {
      guard "()[]{}|\u{20d7}→\u{0302}^".unicodeScalars.contains(scalar) else { throw invalid }
      return s
    }
    if let escaped = [
      "{": "\\{", "}": "\\}", "%": "\\%", "&": "\\&", "#": "\\#", "_": "\\_", "$": "\\$",
      "⋅": "\\cdot ", "·": "\\cdot ", "−": "-", "∫": "\\int ", "∑": "\\sum ", "∏": "\\prod ",
      "°": "\\degree ", "φ": "\\varphi ",
    ][s] {
      return escaped
    }
    if "\\^~".contains(s) { throw invalid }
    let chinese = (0x3400...0x9fff).contains(n)
    if face < 0 {
      let i = -face - 1
      guard styles.indices.contains(i) else { throw invalid }
      let body = chinese ? "\\text{" + s + "}" : s
      if let style = styles[i] { return "\\textcolor{" + style.marker + "}{" + body + "}" }
      return body
    }
    if face == 12 || face == 1 { return "\\text{" + s + "}" }
    if face == 2 && CharacterSet.letters.contains(scalar) { return "\\mathrm{" + s + "}" }
    return s
  }
  mutating func slot(_ d: Int) throws -> String {
    try expect(1)
    switch try take() {
    case 1: return ""
    case 0: return try line(d + 1)
    case 8:
      let dx = try take(), dy = try take()
      if dx == 128 && dy == 128 { for _ in 0..<4 { _ = try take() } }
      return try line(d + 1)
    default: throw invalid
    }
  }
  mutating func line(_ d: Int) throws -> String {
    guard d <= 40 else { throw invalid }
    var result = ""
    while true {
      switch try take() {
      case 0: return result
      case 10...14: continue
      case 9:
        try expect(101)
        _ = try take()
        _ = try take()
      case 8: try fontStyle()
      case 2: result += try char()
      case 3:
        try expect(0)
        let kind = try take()
        let v = try take()
        try expect(0)
        switch kind {
        case 4 where v == 2:
          let body = try slot(d)
          try expect(2)
          guard try char() == "|" else { throw invalid }
          result += "\\left." + body + "\\right|"
        case 1...4:
          let body = try slot(d)
          try expect(2)
          let left = try char()
          var right = "."
          if v == 3 {
            try expect(2)
            right = try char()
          }
          guard
            ["(": ")", "[": "]", "{": "}", "|": "|"][left] == right || (left == "{" && right == ".")
          else { throw invalid }
          result +=
            "\\left" + (left == "{" ? "\\{" : left) + body + "\\right"
            + (right == "}" ? "\\}" : right)
        case 10:
          let x = try slot(d)
          guard try (10...14).contains(take()) else { throw invalid }
          let index = try slot(d)
          result += "\\sqrt" + (index.isEmpty ? "" : "[" + index + "]") + "{" + x + "}"
        case 11: result += try "\\frac{" + slot(d) + "}{" + slot(d) + "}"
        case 23:
          let base = try slot(d)
          guard try (10...14).contains(take()) else { throw invalid }
          let low = try slot(d), high = try slot(d)
          guard !base.isEmpty, !low.isEmpty || !high.isEmpty else { throw invalid }
          let operatorName = ["\\sum ": "\\sum", "\\prod ": "\\prod",
                              "\\mathrm{l}\\mathrm{i}\\mathrm{m}": "\\lim"][base]
          if let name = operatorName {
            result += name + "\\limits"
            if !low.isEmpty { result += "_{" + low + "}" }
            if !high.isEmpty { result += "^{" + high + "}" }
          } else {
            let under = low.isEmpty ? base : "\\underset{" + low + "}{" + base + "}"
            result += high.isEmpty ? under : "\\overset{" + high + "}{" + under + "}"
          }
        case 27...29:
          guard try (10...14).contains(take()) else { throw invalid }
          guard v == 0 || v == 1 else { throw invalid }
          if v == 1 { result += "{\\text{\u{200b}}}" }
          // Accept the additional empty slot emitted by earlier right-side templates.
          if kind == 29 && data[pos...].starts(with: [1, 1]) { _ = try slot(d) }
          let low = try slot(d)
          let high = try slot(d)
          if !low.isEmpty { result += "_{" + low + "}" }
          if !high.isEmpty { result += "^{" + high + "}" }
        case 33:
          guard v == 0 else { throw invalid }
          result += try "\\hat{" + slot(d) + "}"
          try expect(2)
          guard try ["^", "\u{0302}"].contains(char()) else { throw invalid }
        case 31:
          guard v == 2 else { throw invalid }
          result += try "\\vec{" + slot(d) + "}"
          try expect(2)
          guard try ["→", "\u{20d7}"].contains(char()) else { throw invalid }
        default: throw invalid
        }
        try expect(0)
      case 5:
        try expect(0)
        try expect(1)
        try expect(1)
        try expect(1)
        let r = try take()
        let c = try take()
        guard (1...12).contains(r), (1...10).contains(c) else { throw invalid }
        for _ in 0..<((r + 4) / 4 + (c + 4) / 4) { try expect(0) }
        var rows = [String]()
        for _ in 0..<r {
          var cells = [String]()
          for _ in 0..<c { cells.append(try slot(d)) }
          rows.append(cells.joined(separator: "&"))
        }
        try expect(0)
        result +=
          "\\begin{array}{" + (c == 3 && rows.allSatisfy({ $0.contains("&=&") }) ? "rcl" : String(repeating: "c", count: c)) + "}"
          + rows.joined(separator: "\\\\") + "\\end{array}"
      default: throw invalid
      }
    }
  }
}
