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
