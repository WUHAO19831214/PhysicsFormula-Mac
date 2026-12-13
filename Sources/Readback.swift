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

func readNative(_ object: Data) throws -> String {
  guard object.count < 1_000_000 else { throw invalid }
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
  let content = try Formula.read(xml).mtef()
  guard content.count < 32768 else { throw invalid }
  var reader = Reader(data: content + [0])
  let result = try reader.line(0)
  guard !result.isEmpty, reader.pos == reader.data.count else { throw invalid }
  return result
}
private struct Reader {
  let data: Bytes
  var pos = 0
  mutating func take() throws -> Int {
    guard pos < data.count else { throw invalid }
    defer { pos += 1 }
    return Int(data[pos])
  }
  mutating func expect(_ x: Int) throws { guard try take() == x else { throw invalid } }
  mutating func cstring() throws {
    for _ in 0..<512 { if try take() == 0 { return } }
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
  mutating func definitions() throws {
    while pos < data.count {
      switch data[pos] {
      case 1: return
      case 10...14: pos += 1
      case 17:
        pos += 1
        _ = try integer()
        try cstring()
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
    if face == 24 { return "\\," }
    if face == 22 {
      guard "()[]{}|\u{20d7}→".unicodeScalars.contains(scalar) else { throw invalid }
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
    if face == 12 || face == 1 { return "\\text{" + s + "}" }
    if face == 2 && CharacterSet.letters.contains(scalar) { return "\\mathrm{" + s + "}" }
    return s
  }
  mutating func slot(_ d: Int) throws -> String {
    try expect(1)
    switch try take() {
    case 1: return ""
    case 0: return try line(d + 1)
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
      case 2: result += try char()
      case 3:
        try expect(0)
        let kind = try take()
        let v = try take()
        try expect(0)
        switch kind {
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
        case 27...29:
          guard try (10...14).contains(take()) else { throw invalid }
          if kind == 29 { _ = try slot(d) }
          let low = try slot(d)
          let high = try slot(d)
          if !low.isEmpty { result += "_{" + low + "}" }
          if !high.isEmpty { result += "^{" + high + "}" }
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
          "\\begin{array}{" + (c == 3 ? "rcl" : String(repeating: "c", count: c)) + "}"
          + rows.joined(separator: "\\\\") + "\\end{array}"
      default: throw invalid
      }
    }
  }
}
