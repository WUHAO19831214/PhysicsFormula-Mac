import AppKit
import CoreText

// Coordinates are in em, relative to the surrounding text baseline.
// Negative y values are above the line. White borders stay outside the ink.
typealias Shape = [[CGPoint]]
struct Box {
  var width: CGFloat = 0, top: CGFloat = 0, bottom: CGFloat = 0, paths: [Shape] = []
  mutating func add(
    _ b: Box, _ x: CGFloat, _ y: CGFloat = 0, _ scale: CGFloat = 1, _ stretch: CGFloat = 1
  ) {
    width = max(width, x + b.width * scale)
    top = min(top, y + b.top * scale * stretch)
    bottom = max(bottom, y + b.bottom * scale * stretch)
    let t = CGAffineTransform(a: scale, b: 0, c: 0, d: scale * stretch, tx: x, ty: y)
    paths += b.paths.map { $0.map { $0.map { $0.applying(t) } } }
  }
  mutating func polygon(_ coords: [(CGFloat, CGFloat)]) {
    let pts = coords.map { CGPoint(x: $0.0, y: $0.1) }
    for p in pts {
      top = min(top, p.y)
      bottom = max(bottom, p.y)
      width = max(width, p.x)
    }
    paths.append([pts])
  }
  mutating func bar(_ x: CGFloat, _ y: CGFloat, _ end: CGFloat, _ thickness: CGFloat = 0.044) {
    polygon([(x, y), (end, y), (end, y + thickness), (x, y + thickness)])
  }
}
final class Typesetter {
  let fonts: FontProfile
  let pointSize: CGFloat
  init(_ fonts: FontProfile = FontProfile(), size: Int = 12) {
    self.fonts = fonts
    pointSize = CGFloat(size)
  }
  private var cache = [String: Box]()
  func glyph(_ s: String, _ face: Face, _ local: InlineStyle? = nil) throws -> Box {
    if face == .space { return Box(width: 0.175) }
    let style = local?.letter ?? fonts.style(s, face)
    let bold = local?.bold == true
    let east = FontLibrary.east.contains(style.family)
    var font: CTFont
    if !east, let exact = FontLibrary.font(style, bold: bold) {
      font = exact
    } else {
      font = try FontLibrary.required(LetterStyle(style.family, east ? false : style.italic))
    }
    let key = (CTFontCopyPostScriptName(font) as String) + s + String(local?.id ?? -1)
    if let g = cache[key] { return g }
    var code = s.utf16.first ?? 0
    var id = CGGlyph(0)
    if !CTFontGetGlyphsForCharacters(font, &code, &id, 1) {
      font = CTFontCreateForString(font, s as CFString, CFRange(location: 0, length: 1))
    }
    guard CTFontGetGlyphsForCharacters(font, &code, &id, 1),
      let path = CTFontCreatePathForGlyph(font, id, nil)
    else {
      throw Issue("无法找到字符 \(s) 的字体")
    }
    var advance = CGSize.zero
    CTFontGetAdvancesForGlyphs(font, .horizontal, &id, &advance, 1)
    let traits = CTFontGetSymbolicTraits(font)
    var shear = CGAffineTransform(a: 1, b: 0, c: 0.21, d: 1, tx: 0, ty: 0)
    let outline = local != nil && style.italic && !traits.contains(.italicTrait)
      ? (path.copy(using: &shear) ?? path) : path
    let bounds = outline.boundingBoxOfPath
    var box = Box(
      width: advance.width / 100, top: -bounds.maxY / 100, bottom: max(0, -bounds.minY / 100))
    var contours = Shape()
    var points = [CGPoint]()
    var pen = CGPoint.zero
    func add(_ p: CGPoint) {
      points.append(CGPoint(x: p.x / 100, y: -p.y / 100))
      pen = p
    }
    func close() {
      if points.count > 2 { contours.append(points) }
      points = []
    }
    outline.applyWithBlock { ptr in
      let element = ptr.pointee
      let a = element.points
      switch element.type {
      case .moveToPoint:
        close()
        add(a[0])
      case .addLineToPoint: add(a[0])
      case .addQuadCurveToPoint, .addCurveToPoint:
        let start = pen
        for j in 1...10 {
          let t = CGFloat(j) / 10
          let u = 1 - t
          let weights =
            element.type == .addCurveToPoint
            ? [u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t] : [u * u, 2 * u * t, t * t]
          var p = CGPoint(x: start.x * weights[0], y: start.y * weights[0])
          for k in 1..<weights.count {
            p.x += a[k - 1].x * weights[k]
            p.y += a[k - 1].y * weights[k]
          }
          add(p)
        }
      case .closeSubpath: close()
      @unknown default: break
      }
    }
    close()
    box.paths = [contours]
    if bold && !traits.contains(.boldTrait) {
      box.paths.append(contours.map { $0.map { CGPoint(x: $0.x + 0.02, y: $0.y) } })
      box.width += 0.02
    }
    if cache.count < 400 { cache[key] = box }
    return box
  }
  func layout(_ formula: Formula, _ depth: Int = 0) throws -> Box {
    var b = Box()
    func draw(_ part: Formula) throws -> Box { try layout(part, depth + 1) }
    switch formula {
    case .token(let s, let style, let local):
      var g = try glyph(s, style, local)
      if style == .symbol && "=+−±×÷≤≥≠≈⋅∝∈⇔→⇒∥⊥".contains(s) {
        let pad: CGFloat = "=≤≥≠≈".contains(s) ? 0.17 : 0.115
        b.add(g, pad)
        b.width += pad
      } else {
        if (local?.letter ?? fonts.style(s, style)).italic { g.width += 0.018 }
        return g
      }
    case .row(let group):
      for (i, child) in group.enumerated() {
        let box = try draw(child)
        if i == 0, case .token(let op, .symbol, _) = child, ["−", "+"].contains(op) {
          b.add(box, -0.115)
        } else {
          b.add(box, b.width)
        }
      }
    case .script(let base, let low, let high, let pair):
      let a = try draw(base)
      let k: CGFloat = depth >= 4 ? 0.73 : 0.63
      let lo = try low.map(draw), hi = try high.map(draw)
      let kl = pair.low.points.map { CGFloat($0) / pointSize } ?? k
      let kh = pair.high.points.map { CGFloat($0) / pointSize } ?? k
      let wl = (lo?.width ?? 0) * kl, wh = (hi?.width ?? 0) * kh
      let width = max(wl, wh), start = pair.left ? 0 : a.width
      b.add(a, pair.left ? width + 0.045 : 0)
      if let d = lo {
        b.add(d, start + (width - wl) * pair.low.fraction,
          max(0.19, max(a.bottom + 0.085, -d.top * kl - 0.28)), kl)
      }
      if let d = hi {
        let gap: CGFloat = pair.left ? 0 : 0.038
        b.add(d, start + gap + (width - wh) * pair.high.fraction,
          min(-0.39, a.top + 0.25) - d.bottom * kh, kh)
      }
    case .fraction(let num, let den):
      let n = try draw(num)
      let d = try draw(den)
      let k: CGFloat = 0.89
      let width = max(n.width, d.width) * k + 0.18
      b.add(n, (width - n.width * k) / 2, -0.423 - n.bottom * k, k)
      b.bar(0, -0.27, width)
      b.add(d, (width - d.width * k) / 2, -0.09 - d.top * k, k)
    case .fence(let l, let inside, let r):
      let inner = try draw(inside)
      let h = max(0.92, max(0.25 + inner.bottom, -inner.top - 0.25) * 2 + 0.13)
      func side(_ s: String) throws {
        if s.isEmpty { return }
        let g = try glyph(s, .symbol)
        let scale = min(1.3, 1 + max(0, h - 1) * 0.12)
        let stretch = h / max(0.1, g.bottom - g.top)
        b.add(g, b.width, -0.25 - (g.top + g.bottom) * 0.5 * stretch, scale, stretch / scale)
      }
      try side(l)
      b.add(inner, b.width + 0.025)
      b.width += 0.04
      try side(r)
    case .limits(let base, let low, let high):
      let g = try draw(base), lo = try low.map(draw), hi = try high.map(draw)
      var m: CGFloat = 1
      if case .token(let op, _, _) = base, ["∑", "∏"].contains(op) { m = 1.35 }
      let k: CGFloat = 0.64
      let w = max(g.width * m, (lo?.width ?? 0) * k, (hi?.width ?? 0) * k)
      b.add(g, (w - g.width * m) / 2, 0, m)
      if let lo { b.add(lo, (w - lo.width * k) / 2, g.bottom * m + 0.1 - lo.top * k, k) }
      if let hi { b.add(hi, (w - hi.width * k) / 2, g.top * m - 0.1 - hi.bottom * k, k) }
      b.width = w + 0.12
    case .hat(let x):
      let inner = try draw(x)
      b.add(inner, 0)
      let half = min(0.27, max(0.15, inner.width * 0.35))
      let mid = max(half, inner.width * 0.5 + 0.05)
      let y = inner.top - 0.085
      b.polygon([(mid - half, y), (mid - 0.027, y - 0.154), (mid + 0.027, y - 0.154),
                 (mid + half, y), (mid + half - 0.066, y), (mid, y - 0.085), (mid - half + 0.066, y)])
    case .vector(let x):
      let inner = try draw(x)
      let w = max(0.67, inner.width)
      let y = inner.top - 0.191
      b.add(inner, 0)
      b.bar(0.09, y, w + 0.07, 0.041)
      b.polygon([
        (w - 0.117, y - 0.092), (w + 0.132, y + 0.02), (w - 0.117, y + 0.134), (w - 0.04, y + 0.02),
      ])
      b.width = w
    case .radical(let x, let index):
      let inner = try draw(x)
      if let index { b.add(try draw(index), 0, -0.39, 0.52) }
      let left = max(0, b.width - 0.23)
      let y = inner.top - 0.14
      let base = inner.bottom + 0.052
      b.polygon([
        (left, -0.30), (left + 0.16, -0.39), (left + 0.32, base - 0.16), (left + 0.57, y),
        (left + 0.62, y), (left + 0.35, base), (left + 0.29, base), (left + 0.115, -0.31),
        (left + 0.02, -0.26),
      ])
      b.add(inner, left + 0.69)
      b.bar(left + 0.57, y, b.width + 0.07)
    case .matrix(let rows):
      let equations = rows.allSatisfy { row in
        if row.count == 3, case .token("=", _, _) = row[1] { return true }
        return false
      }
      let boxes = try rows.map { try $0.map(draw) }
      let cols = boxes[0].indices.map { j in boxes.map { $0[j].width }.max()! }
      let asc = boxes.map { row in max(0.68, -row.map(\.top).min()!) }
      let desc = boxes.map { row in max(0.16, row.map(\.bottom).max()!) }
      let height = asc.reduce(0, +) + desc.reduce(0, +) + 0.255 * CGFloat(rows.count - 1)
      var y = -height / 2 - 0.25
      for (i, line) in boxes.enumerated() {
        var x: CGFloat = 0
        y += asc[i]
        for (j, g) in line.enumerated() {
          let pad = equations ? (j == 0 ? cols[j] - g.width : 0) : (cols[j] - g.width) / 2
          b.add(g, x + pad, y)
          x += cols[j] + (equations ? 0.058 : 0.38)
        }
        y += desc[i] + 0.255
      }
    }
    return b
  }
}

struct Preview {
  let wmf: Bytes
  let width: Double, height: Double, drop: Double
  init(_ box: Box, _ size: Int) throws {
    var bounds = CGRect.null
    for shape in box.paths {
      for path in shape { for p in path { bounds = bounds.union(CGRect(origin: p, size: .zero)) } }
    }
    guard !bounds.isNull, bounds.width > 0, bounds.height > 0 else { throw Issue("请先输入公式") }
    var rect = bounds.insetBy(dx: -0.028, dy: -0.027)
    // Word rounds the inline object width independently of its WMF viewport.
    // Allow an extra device pixel on the trailing side without changing height.
    if size >= 11 { rect.size.width += max(1.2 / Double(size), 0.07) }
    // Protect low scripts and limits from Word clipping the last device row.
    if bounds.maxY > 0.1 { rect.size.height += 1.1 / Double(size) }
    guard rect.width * Double(size) < 470, rect.height < 18 else {
      throw Issue("公式过宽或过高，请减小字号或分段插入")
    }
    width = rect.width * Double(size)
    height = rect.height * Double(size)
    drop = rect.maxY * Double(size)
    let scale = min(1100, floor(30000 / max(rect.width, rect.height)))
    let w = Int(ceil(rect.width * scale))
    let h = Int(ceil(rect.height * scale))
    var records = Bytes()
    var maxWords = 0
    func record(_ fn: Int, _ args: Bytes = []) {
      let length = 3 + args.count / 2
      maxWords = max(maxWords, length)
      records += word32(length) + word16(fn)
      records += args
    }
    record(0x103, word16(8))
    record(0x20b, word32(0))
    record(0x20c, word16(h) + word16(w))
    record(0x106, word16(1))
    record(0x2fa, word16(5) + zeros(8))
    record(0x12d, word16(0))
    record(0x2fc, zeros(8))
    record(0x12d, word16(1))
    for shape in box.paths {
      var args = word16(shape.count)
      for path in shape { args += word16(path.count) }
      for path in shape {
        for p in path {
          args += word16(Int(((p.x - rect.minX) * scale).rounded()))
          args += word16(Int(((p.y - rect.minY) * scale).rounded()))
        }
      }
      record(0x538, args)
    }
    record(0)
    var hdr: Bytes = [1, 0, 9, 0, 0, 3]
    hdr += word32(9 + records.count / 2) + word16(2) + word32(maxWords) + word16(0)
    var place = word32(0x9ac6_cdd7) + zeros(6) + word16(w) + word16(h)
    place += word16(Int((scale * 72 / Double(size)).rounded())) + zeros(4)
    var checksum = 0
    for i in stride(from: 0, to: 20, by: 2) { checksum ^= Int(place[i]) + (Int(place[i + 1]) << 8) }
    wmf = place + word16(checksum) + hdr + records
  }

  func embed(_ data: Bytes) -> String {
    let tw = Int(ceil(width * 20))
    let th = Int(ceil(height * 20))
    let mw = Int(ceil(width * 2540 / 72))
    let mh = Int(ceil(height * 2540 / 72))
    var bytes = ints(0x501, 2) + label("Equation.DSMT4") + ints(0, 0, data.count)
    bytes += data
    bytes += ints(0x501, 5) + label("METAFILEPICT")
    bytes += ints(mw, -mh, wmf.count - 22 + 8)
    bytes += word16(8) + word16(mw) + word16(mh) + word16(0)
    bytes += wmf.dropFirst(22)
    let offset = Int((2 * drop).rounded())
    let baseline = offset >= 0 ? "\\dn\(offset)" : "\\up\(-offset)"
    let head =
      #"{\#(baseline){\object\objemb\objw\#(tw)\objh\#(th){\*\objclass Equation.DSMT4}{\*\oleclsid \'7b0002CE03-0000-0000-C000-000000000046\'7d}"#
    return head
      + #"{\*\objdata \#(bytes.hex)}{\result{\pict\picw\#(mw)\pich\#(mh)\picwgoal\#(tw)\pichgoal\#(th)\wmetafile8 \#(wmf.hex)}}}}"#
  }
}
func exportRTF(_ formula: Formula, size: Int, classic: Bool, fonts: FontProfile = FontProfile(),
  number: EquationNumber? = nil)
  throws -> Data
{
  func finish(_ content: String) throws -> Data {
    rtf(try number?.wrap(content) ?? content, size, fonts)
  }
  if !classic { return try finish(#"{\mmath{\*\moMath \#(formula.word(fonts))}}"#) }
  let blob = try storage(formula.native(size, fonts))
  let preview = try Preview(Typesetter(fonts, size: size).layout(formula), size)
  // Word carries the final run's baseline into text typed after a paste.
  // End with a zero-width normal-baseline run. The OLE payload is unchanged.
  return try finish(preview.embed(blob) + #"{\dn0\u8288?}"#)
}
