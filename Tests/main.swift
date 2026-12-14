import CoreText
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let out = root.appendingPathComponent(".build/samples")
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let samples = root.appendingPathComponent("Tests/Fixtures")
let data = try FileManager.default.contentsOfDirectory(at: samples, includingPropertiesForKeys: nil)
  .filter { $0.pathExtension == "mathml" }.sorted { $0.path < $1.path }
precondition(data.count == 6)
for (n, url) in data.enumerated() {
  let f = try Formula.read(String(contentsOf: url, encoding: .utf8))
  for pt in [10, 12, 15] {
    let p = try Preview(Typesetter().layout(f), pt)
    let stem = out.appendingPathComponent("\(n+1)-\(pt)")
    try Data(storage(f.native(pt))).write(to: stem.appendingPathExtension("bin"))
    try Data(p.wmf).write(to: stem.appendingPathExtension("wmf"))
    try JSONEncoder().encode([p.width, p.height, p.drop]).write(
      to: stem.appendingPathExtension("json"))
    for (id, isMT) in [("word", false), ("mt", true)] {
      try exportRTF(f, size: pt, classic: isMT).write(to: stem.appendingPathExtension("\(id).rtf"))
    }
  }
}
for extra in CommandLine.arguments.dropFirst() {
  let xml = try String(contentsOfFile: extra, encoding: .utf8)
  let f = try Formula.read(xml)
  print(extra)
  try Data(storage(f.native(15))).write(
    to: out.appendingPathComponent(URL(fileURLWithPath: extra).lastPathComponent + ".bin"))
  _ = try exportRTF(f, size: 12, classic: true)
}
let defaults = try JSONDecoder().decode(
  Settings.self, from: Data(contentsOf: root.appendingPathComponent("config/defaults.json")))
try defaults.validate(defaults)
for n in 1...6 {
  for pt in [10, 12, 15] {
    let d = try Data(contentsOf: out.appendingPathComponent("\(n)-\(pt).mt.rtf"))
    let latex = try readObject(d)
    if pt == 12 { print(latex) }
  }
}
// The velocity override is semantic. Explicit text and capital V must remain untouched.
let fontTest = try Formula.read(
  "<math><mi>v</mi><mi>V</mi><mtext>v</mtext><mn>9.8</mn><mtext>合</mtext><mi>ν</mi></math>")
let profile = defaults.profile
precondition(profile == FontProfile())
let wordTest = fontTest.word(profile)
precondition(
  wordTest.contains(#"\f3\i1"#) && wordTest.contains(#"\f0\i1"#) && wordTest.contains(#"\f2\i0"#)
    && wordTest.contains(#"\f4\i0"#) && wordTest.contains(#"\f5\i0"#))
let body = try Data(fontTest.mtef())
for token in [mchar("v", 9), mchar("V", 3), mchar("v", 2), mchar("9", 8), mchar("合", 12)] {
  precondition(body.range(of: Data(token)) != nil)
}
let speed = try Formula.read(
  "<math><msub><mi>v</mi><mtext>甲</mtext></msub><mo>=</mo><msub><mi>v</mi><mn>0</mn></msub><mo>+</mo><mi>a</mi><mi>t</mi></math>"
)
for i in [7, 8] {
  var custom = profile
  if i == 7 { custom.velocity = custom.variable }
  let stem = out.appendingPathComponent("\(i)-12")
  let f = try FontLibrary.required(custom.velocity)
  print(
    "v", CTFontCopyPostScriptName(f), "中文",
    CTFontCopyPostScriptName(try FontLibrary.required(custom.chinese)))
  let p = try Preview(Typesetter(custom).layout(speed), 12)
  try JSONEncoder().encode([p.width, p.height, p.drop]).write(
    to: stem.appendingPathExtension("json"))
  try Data(p.wmf).write(to: stem.appendingPathExtension("wmf"))
  let native = try Data(speed.native(12, custom))
  precondition((native.range(of: Data("Book Antiqua".utf8)) != nil) == (i == 8))
  try Data(storage(Bytes(native))).write(to: stem.appendingPathExtension("bin"))
  let data = try exportRTF(speed, size: 12, classic: true, fonts: custom)
  let latex = try readObject(data)
  precondition(latex == "v_{\\text{甲}}=v_{0}+at")
}
var changed = profile
changed.variable = LetterStyle("Arial")
changed.chinese = LetterStyle("KaiTi")
changed.unit = LetterStyle("Verdana")
changed.number = LetterStyle("Georgia")
try changed.validate()
let customData = try exportRTF(fontTest, size: 12, classic: true, fonts: changed)
let customRead = try readObject(customData)
precondition(customRead.contains("合"))
let customNative = try Data(fontTest.native(12, changed))
for family in ["Arial", "KaiTi", "Georgia", "Book Antiqua", "Verdana"] {
  precondition(customNative.range(of: Data(family.utf8)) != nil)
}
var conflict = defaults
conflict.keys["vec"] = "Cmd+Q"
precondition((try? conflict.validate(defaults)) == nil)
print("Font & shortcut checks passed")

// Unattached or incomplete scripts and fractions still need user input.
for (broken, hint) in [
  ("<msub><mi>x</mi></msub>", "下标"),
  ("<msup><mi>x</mi></msup>", "上标"),
  ("<msubsup><mi>x</mi><mn>1</mn></msubsup>", "上下标"),
  ("<mfrac><mi>x</mi></mfrac>", "分子"),
] {
  do {
    _ = try Formula.read("<math>" + broken + "</math>")
    preconditionFailure("Accepted incomplete input: " + broken)
  } catch let issue as Issue { precondition(issue.description.contains(hint)) }
}

func inputTests() throws {
  var objects = [Data]()
  for n in 1...6 {
    let mt = try Data(contentsOf: out.appendingPathComponent("\(n)-12.mt.rtf"))
    let word = try Data(contentsOf: out.appendingPathComponent("\(n)-12.word.rtf"))
    let ref = try readObject(mt)
    let imported = try ImportedEquation.richText(word)
    guard imported?.value == ref, imported?.source == "Word" else {
      throw Issue("Word \(n): \(imported?.value ?? "--") vs \(ref)")
    }
    objects.append(mt)
    // Test the binary form and foreign writer identifiers without changing the body.
    var ole = try Data(contentsOf: out.appendingPathComponent("\(n)-12.bin"))
    let id = ole.range(of: Data("PhysProbe".utf8))!
    ole.replaceSubrange(id, with: "OtherName".utf8)
    let binary = Data("{\\*\\objdata\\bin\(ole.count) ".utf8) + ole + Data([125])
    let result = try readObject(binary)
    precondition(result == ref)
    precondition((try? ImportedEquation.richText(mt + word)) == nil)
    precondition((try? ImportedEquation.richText(word + word)) == nil)
  }
  precondition((try? readObject(objects[0] + objects[1])) == nil)
  precondition((try? readObject(objects[0].prefix(500))) == nil)
  let bad = Data(#"{\*\moMath {\mnary{\me{\mr x}}}}"#.utf8)
  precondition((try? ImportedEquation.richText(bad)) == nil)
  let cn = Data(
    #"{\rtf1\ansicpg936{\*\moMath {\mr\mnor \'ba\'cf}{\mr\mscr0\msty2 \u934\'d6}}}"#.utf8)
  let parsed = try ImportedEquation.richText(cn)
  precondition(parsed?.value == "\\text{合}Φ")
  let old = String(
    decoding: try Data(contentsOf: root.appendingPathComponent("config/defaults.json")),
    as: UTF8.self
  )
  .replacingOccurrences(of: "\"hideAfterCopy\": false,", with: "")
  var saved = try JSONDecoder().decode(Settings.self, from: Data(old.utf8))
  precondition(saved.hideAfterCopy != true && saved.keys == defaults.keys)
  saved.hideAfterCopy = true
  let again = try JSONDecoder().decode(Settings.self, from: try JSONEncoder().encode(saved))
  precondition(again.hideAfterCopy == true)
  print("Clipboard, Word math, profile migration checks passed")
}
try inputTests()
if let path = ProcessInfo.processInfo.environment["WORD_SAMPLES"] {
  for file in try FileManager.default.contentsOfDirectory(atPath: path).sorted() {
    let data = try Data(contentsOf: URL(fileURLWithPath: path).appendingPathComponent(file))
    do { print(file, try ImportedEquation.richText(data)?.value ?? "no equation") } catch {
      print("FAIL", file, error)
    }
  }
}

// Word may allocate a preview between sectors of the root mini stream.
// Move its second sector to the end, then exercise corrupt/cyclic variants.
func fragmentedObject() throws {
  let expr = try Formula.read("<math><mi>" + String(repeating: "NBIL", count: 9) + "</mi></math>")
  let native = try expr.native(12)
  var file = try storage(native)
  func u32(_ pos: Int) -> Int { (0..<4).reduce(0) { $0 + (Int(file[pos + $1]) << (8 * $1)) } }
  let fat = 512 * (1 + u32(76)), newID = file.count / 512 - 1
  let next = u32(fat + 4)
  precondition(u32(fat) == 1)
  file += Array(file[1024..<1536])
  file.replaceSubrange(1024..<1536, with: zeros(512))
  file.replaceSubrange(fat..<(fat + 8), with: ints(newID, -2))
  file.replaceSubrange((fat + 4 * newID)..<(fat + 4 * newID + 4), with: word32(next))
  let recovered = try readNative(Data(file))
  precondition(recovered == String(repeating: "NBIL", count: 9))
  for bad in [0, 999999, -2] {
    var broken = file
    broken.replaceSubrange(fat..<(fat + 4), with: word32(bad))
    precondition((try? readNative(Data(broken))) == nil)
  }
  let miniFat = 512 * (1 + u32(60))
  file.replaceSubrange((miniFat + 16)..<(miniFat + 20), with: word32(4))
  precondition((try? readNative(Data(file))) == nil)
  print("Fragmented storage and invalid chains passed")
}
try fragmentedObject()

let single = try Formula.read(#"<math><mi>Δ</mi><mi data-phys="7">Φ</mi><mi>Φ</mi></math>"#)
let styledData = try Data(single.native(12))
precondition(styledData.range(of: Data([8, 5, 3, 10, 1, 0])) != nil)
precondition(styledData.range(of: Data(mchar("Φ", -1))) != nil)
precondition(styledData.range(of: Data(mchar("Φ", 5, 70))) != nil)
let styledRTF = try exportRTF(single, size: 12, classic: false)
precondition(String(decoding: styledRTF, as: UTF8.self).contains(#"\f8\b1\i1\noproof {\mr\mnor \u934?"#))
precondition((try? Formula.read(#"<math><mi data-phys="99">x</mi></math>"#)) == nil)
print("Explicit font records and run isolation passed")

// Inspect actual WMF polygon extents, including italic overhang, across every supported size.
for last in ["f", "v", "L", "Φ", "合", "9"] {
  let tail = try Formula.read("<math><mi>F</mi><mo>=</mo><mi>\(last)</mi></math>")
  for size in 11...24 {
    let preview = try Preview(Typesetter(size: size).layout(tail), size)
    let bytes = preview.wmf
    func u16(_ pos: Int) -> Int { Int(bytes[pos]) + 256 * Int(bytes[pos + 1]) }
    let width = u16(10)
    var offset = 40, lastX = 0
    while offset + 6 <= bytes.count {
      let length = u16(offset) + 65536 * u16(offset + 2)
      precondition(length >= 3)
      if u16(offset + 4) == 0x538 {
        let start = offset + 8 + 2 * u16(offset + 6)
        for p in stride(from: start, to: offset + 2 * length, by: 4) { lastX = max(lastX, u16(p)) }
      }
      offset += length * 2
    }
    let gap = Double(width - lastX) * preview.width / Double(width)
    precondition(lastX > 0 && gap > 1.4)
  }
}
print("84 WMF trailing-edge checks passed")
var ordered = defaults
ordered.commonOrder = ["preSub", "both", "frac"]
let decoded = try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(ordered))
precondition(decoded.commonOrder == ordered.commonOrder)

let numberedFormula = try Formula.read("<math><mi>E</mi><mo>=</mo><mi>m</mi><msup><mi>c</mi><mn>2</mn></msup></math>")
for classic in [false, true] {
  let plain = try exportRTF(numberedFormula, size: 12, classic: classic)
  for auto in [false, true] {
    let number = EquationNumber(chapter: 1, section: 2, index: 3, widthMM: 145, separator: "-", brackets: "[]", automatic: auto)
    let sample = try exportRTF(numberedFormula, size: 12, classic: classic, number: number)
    let raw = String(decoding: sample, as: UTF8.self)
    precondition(raw.contains(#"\tqc\tx4110\tqr\tx8220\tab "#))
    precondition(raw.contains(#"\fldinst SEQ PhysEqC1S2 "#) == auto)
    precondition(raw.contains("[1-2-") && (auto || raw.contains("[1-2-3]")))
    precondition(!String(decoding: plain, as: UTF8.self).contains(#"\tqr"#))
    func imported(_ data: Data) throws -> String? {
      if classic { return try readObject(data) }
      return try ImportedEquation.richText(data)?.value
    }
    let before = try imported(plain), after = try imported(sample)
    precondition(before != nil && before == after)
    try sample.write(to: URL(fileURLWithPath: ".build/numbered-\(classic)-\(auto).rtf"))
  }
}
for (width, sep) in [(79, "."), (221, "-"), (150, "\\par")] {
  let bad = EquationNumber(chapter: nil, section: nil, index: 1, widthMM: width, separator: sep, brackets: "", automatic: true)
  precondition((try? bad.wrap("x")) == nil)
}
print("Numbered RTF, both formats, isolation and validation passed")
