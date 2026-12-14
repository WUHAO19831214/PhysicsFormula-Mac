import Foundation

typealias Bytes = [UInt8]
func word16(_ i: Int) -> Bytes {
  [UInt8(truncatingIfNeeded: i), UInt8(truncatingIfNeeded: i >> 8)]
}
func word32(_ i: Int) -> Bytes { word16(i) + word16(i >> 16) }
func ints(_ items: Int...) -> Bytes { items.flatMap(word32) }
func zeros(_ n: Int) -> Bytes { Bytes(repeating: 0, count: n) }
func z(_ s: String) -> Bytes { Bytes(s.utf8) + [0] }
func label(_ s: String) -> Bytes { word32(s.utf8.count + 1) + z(s) }
extension Array where Element == UInt8 {
  var hex: String {
    let table = Bytes("0123456789abcdef".utf8)
    var s = Bytes()
    s.reserveCapacity(2 * count)
    for b in self {
      s.append(table[Int(b >> 4)])
      s.append(table[Int(b & 15)])
    }
    return String(decoding: s, as: UTF8.self)
  }
}
let greekMap = Dictionary(
  uniqueKeysWithValues: zip(
    "ΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΣΤΥΦΧΨΩαβγδεζηθικλμνξοπρστυφχψω".map { String($0) },
    Bytes("ABGDEZHQIKLMNXOPRSTUFCYWabgdezhqiklmnxoprstufcyw".utf8)))
let symbolMap: [String: UInt8] = [
  "−": 45, "±": 177, "×": 180, "÷": 184, "≤": 163, "≥": 179, "≠": 185, "≈": 187, "∈": 206, "∉": 207,
  "∂": 182, "∇": 209, "∞": 165, "→": 174, "←": 172, "↔": 171, "∑": 229, "∏": 213, "∫": 242,
  "∪": 200, "∩": 199, "⊂": 204, "⊆": 205, "⋅": 215, "·": 215, "°": 176, "∠": 208, "⊥": 94, "∝": 181,
  "⇒": 222, "′": 162,
]

func mchar(_ str: String, _ face: Int, _ opt: UInt8? = nil) -> Bytes {
  let code = Int(str.utf16.first ?? 0)
  var v: Bytes = [2, opt == nil ? 0 : 4, UInt8(128 + face)]
  v += word16(code)
  if let g = opt { v.append(g) }
  return v
}

extension Formula {
  func mtef() throws -> Bytes {
    var styles = [InlineStyle]()
    return try mtef(0, &styles)
  }
  func mtef(_ level: Int, _ styles: inout [InlineStyle], _ renderer: Typesetter = Typesetter()) throws -> Bytes {
    let size = UInt8(10 + min(level, 2))
    func slot(_ node: Formula?, _ step: Int = 0) throws -> Bytes {
      guard let node else { return [1, 1] }
      return [1, 0] + (try node.mtef(level + step, &styles, renderer)) + [0]
    }
    switch self {
    case .token(let s, let face, let local):
      if let local = local ?? (mathLetters.contains(s) ? InlineStyle.mathFace : nil) {
        if !styles.contains(local) { styles.append(local) }
        return mchar(s, -1 - styles.firstIndex(of: local)!)
      }
      if face == .variable && s == "v" { return mchar(s, 9) }
      var v: UInt8?
      if face == .capital || face == .greek { v = greekMap[s] }
      if face == .symbol {
        v = symbolMap[s]
        if v == nil && "+=<>/".contains(s) { v = s.utf8.first }
        if "()[]{}.,:;".contains(s) { return mchar(s, 2) }
      }
      return mchar(s, face.rawValue, v)
    case .row(let list): return try list.flatMap { try $0.mtef(level, &styles, renderer) }
    case .fraction(let a, let b): return try [3, 0, 11, 0, 0] + slot(a) + slot(b) + [0]
    case .limits(let x, let low, let high):
      let flags: UInt8 = (low == nil ? 0 : 1) | (high == nil ? 0 : 2)
      var bytes: Bytes = [3, 0, 23, flags, 0]
      bytes += try slot(x)
      bytes += [min(12, size + 1)]
      bytes += try slot(low, 1)
      bytes += try slot(high, 1)
      return bytes + [0, size]
    case .hat(let x): return try [3, 0, 33, 0, 0] + slot(x) + mchar("\u{0302}", 22) + [0]
    case .vector(let x): return try [3, 0, 31, 2, 0] + slot(x) + mchar("\u{20d7}", 22) + [0]
    case .radical(let x, let n):
      var bytes: Bytes = [3, 0, 10, n == nil ? 0 : 1, 0]
      bytes += try slot(x)
      bytes += [min(12, size + 1)]
      bytes += try slot(n, 1)
      return bytes + [0, size]
    case .script(let x, let sub, let sup, let pair):
      let selector: UInt8 = sub == nil ? 28 : sup == nil ? 27 : 29
      let small = min(12, size + 1)
      var bytes: Bytes = pair.left ? [] : try x.mtef(level, &styles, renderer)
      // tvSU_PRECEDES puts the script template before the scripted element.
      bytes += [3, 0, selector, pair.left ? 1 : 0, 0, small]
      if selector == 29 && !pair.left { bytes += [1, 1] }
      let normal: CGFloat = pair.left ? 1 : 0
      var difference: CGFloat = 0
      if let sub, let sup, pair.low.fraction != normal || pair.high.fraction != normal {
        let automatic = renderer.pointSize * (level == 0 ? 0.58 : 0.42)
        let w1 = try renderer.layout(sub).width * (pair.low.points.map { CGFloat($0) } ?? automatic)
        let w2 = try renderer.layout(sup).width * (pair.high.points.map { CGFloat($0) } ?? automatic)
        difference = w2 - w1
      }
      func scriptSlot(_ node: Formula?, _ style: ScriptFormat, _ extra: CGFloat) throws -> Bytes {
        guard let node else { return [1, 1] }
        let shift = Int((max(0, extra) * (style.fraction - normal) * 32).rounded())
        guard abs(shift) <= 32767 else { throw Issue("标注过宽，请缩短上下标") }
        var line: Bytes = [1, 0]
        if shift != 0 {
          line = [1, 8]
          if (-127...127).contains(shift) { line += [UInt8(128 + shift), 128] }
          else { line += [128, 128] + word16(shift) + word16(0) }
        }
        if let pt = style.points { line += [9, 101] + word16(-32 * pt) }
        line += try node.mtef(level + 1, &styles, renderer)
        if style.points != nil { line.append(small) }
        return line + [0]
      }
      bytes += try scriptSlot(sub, pair.low, difference)
      bytes += try scriptSlot(sup, pair.high, -difference)
      bytes += [0, size]
      if pair.left { bytes += try x.mtef(level, &styles, renderer) }
      return bytes
    case .fence("", let x, "|"):
      return try [3, 0, 4, 2, 0] + slot(x) + mchar("|", 22) + [0]
    case .fence(let l, let x, let r):
      guard let k: [UInt8] = ["(": [1], "{": [2], "[": [3], "|": [4]][l] else {
        throw Issue("此括号暂未支持")
      }
      var bytes: Bytes = [3, 0, k[0], r.isEmpty ? 1 : 3, 0]
      bytes += try slot(x)
      bytes += mchar(l, 22)
      if !r.isEmpty { bytes += mchar(r, 22) }
      return bytes + [0]
    case .matrix(let rows):
      let nr = rows.count
      let nc = rows[0].count
      var b: Bytes = [5, 0, 1, 1, 1, UInt8(nr), UInt8(nc)]
      b += zeros((nr + 4) / 4 + (nc + 4) / 4)
      for line in rows { for cell in line { b += try slot(cell) } }
      return b + [0]
    }
  }
  func native(_ pt: Int, _ fonts: FontProfile = FontProfile()) throws -> Bytes {
    guard (8...24).contains(pt) else { throw Issue("字号须在 8 到 24 磅之间") }
    var pref: Bytes = [5, 1, 0, 4, 0]
    pref += z("PhysProbe")
    pref += [1, 19]
    pref += z("WinAllBasicCodePages")
    try fonts.validate()
    var styles = [InlineStyle]()
    let content = try mtef(0, &styles, Typesetter(fonts, size: pt))
    let velocityUsed = Data(content).range(of: Data(mchar("v", 9))) != nil
    // Slots 3, 8, 9 and 12 are Variable, Number, User 1 and Far East text.
    // Keep the verified four-font prefix when a velocity override isn't needed.
    var families = [fonts.variable.family, "Symbol", "MT Extra", fonts.chinese.family]
    func index(_ s: LetterStyle) -> Bytes {
      if !families.contains(s.family) { families.append(s.family) }
      return [UInt8(families.firstIndex(of: s.family)! + 1), s.italic ? 2 : 0]
    }
    let variable = index(fonts.variable)
    let numbers = index(fonts.number)
    let units = index(fonts.unit)
    let velocity: Bytes = velocityUsed ? index(fonts.velocity) : [0]
    let explicit: [Bytes] = styles.map { [8, index($0.letter)[0], UInt8($0.id & 3)] }
    for (i, font) in families.enumerated() {
      let n = i == 1 ? 3 : i == 2 ? 4 : 5
      pref += [17, UInt8(n)]
      pref += z(font)
    }
    // MTEF dimension arrays use nibbles. Set true internal size as well as Word display size.
    var dims: Bytes = [2] + String(pt).utf8.map { $0 - 48 }
    dims += [15, 4, 5, 8, 15, 4, 4, 2, 15]
    if dims.count % 2 == 1 { dims.append(0) }
    pref += [18, 0, 3]
    for j in stride(from: 0, to: dims.count, by: 2) { pref.append(dims[j] << 4 | dims[j + 1]) }
    pref += [0, 12]
    pref += units + units + variable
    pref += [2, 2, 2, 0, 2, 0, 1, 1]
    pref += numbers + velocity + [0, 3, 0, 4, 0]
    for record in explicit { pref += record }
    pref += [10, 1, 0]
    pref += content
    pref += [0, 0]
    var header = word16(28) + word32(0x20000) + word16(0xc000)
    header += word32(pref.count) + zeros(16)
    return header + pref
  }
}

private let clsid: Bytes = [3, 206, 2, 0, 0, 0, 0, 0, 192, 0, 0, 0, 0, 0, 0, 70]
private let signature: Bytes = [208, 207, 17, 224, 161, 177, 26, 225]
// Flat compound file, 512-byte sectors and a single FAT. The four streams
// use the mini stream. Directory entries are ordered by length then name.
func storage(_ native: Bytes) throws -> Bytes {
  guard native.count < 4096 else { throw Issue("公式超出行内对象长度限制，请拆分后复制") }
  var meta = ints(0xfffe_0001, 0xa03, -1) + clsid
  meta += label("MathType Equation") + label("MathType EF")
  meta += label("Equation.DSMT4") + ints(0x71b2_39f4, 0, 0, 0)
  let entries = [
    ("\u{1}Ole", ints(0x2000001, 0, 0, 0, 0)), ("\u{1}CompObj", meta),
    ("\u{3}ObjInfo", Bytes([0, 0, 3, 0, 1, 0])), ("Equation Native", native),
  ]
  func entry(
    _ name: String, _ type: UInt8, _ color: UInt8, _ left: Int, _ right: Int, _ child: Int,
    _ start: Int, _ length: Int
  ) -> Bytes {
    let title = (name + "\0").utf16.flatMap { word16(Int($0)) }
    var b = title + zeros(64 - title.count) + word16(title.count)
    b += [type, color]
    b += ints(left, right, child)
    b += (type == 5 ? clsid : zeros(16))
    b += zeros(20)
    return b + ints(start, length, 0)
  }
  var mini = Bytes()
  var chain = Bytes()
  var dir = Bytes()
  for (i, item) in entries.enumerated() {
    let start = mini.count / 64
    let n = (item.1.count + 63) / 64
    let tree = [(-1, -1), (1, -1), (2, 4), (-1, -1)][i]
    dir += entry(item.0, 2, i == 0 ? 0 : 1, tree.0, tree.1, -1, start, item.1.count)
    mini += item.1 + zeros(64 * n - item.1.count)
    for j in 0..<n { chain += word32(j == n - 1 ? -2 : start + j + 1) }
  }
  let n = (mini.count + 511) / 512
  dir = entry("Root Entry", 5, 1, -1, -1, 3, 0, mini.count) + dir
  let empty = zeros(68) + ints(-1, -1, -1) + zeros(48)
  dir += empty + empty + empty
  var head = signature + zeros(16) + [62, 0, 3, 0, 254, 255, 9, 0, 6, 0] + zeros(6)
  head += ints(0, 1, n + 1, 0, 4096, n, 1, -2, 0, n + 3)
  head += Bytes(repeating: 255, count: 512 - head.count)
  var fat = Bytes()
  for i in 0..<n { fat += word32(i == n - 1 ? -2 : i + 1) }
  fat += ints(-2, n + 2, -2, -3)
  fat += Bytes(repeating: 255, count: 512 - fat.count)
  chain += Bytes(repeating: 255, count: 512 - chain.count)
  let body = mini + zeros(n * 512 - mini.count)
  return head + body + chain + dir + fat
}
