import Foundation

// A separate clipboard action for display equations. Only validated digits and
// punctuation enter RTF. No access to the destination document is needed.
struct EquationNumber: Codable {
  let chapter, section: Int?  // nil omits that part
  let index, widthMM: Int
  let separator, brackets: String
  let automatic: Bool

  func wrap(_ content: String) throws -> String {
    guard [chapter, section].compactMap({ $0 }).allSatisfy({ (1...999).contains($0) }),
      (1...9999).contains(index), (80...220).contains(widthMM),
      [".", "-"].contains(separator), ["()", "（）", "[]", ""].contains(brackets)
    else { throw Issue("请检查章、节、序号和版心宽度") }
    let prefix = [chapter, section].compactMap { $0 }.map { String($0) + separator }.joined()
    let left = rtfText(String(brackets.prefix(1)) + prefix)
    let right = rtfText(String(brackets.suffix(1)))
    // Stable Word sequence per chapter/section. The field result is only a
    // display cache until Word updates fields in the recipient's document.
    let key = "PhysEqC\(chapter ?? 0)S\(section ?? 0)"
    let label = automatic
      ? #"{\field\flddirty{\*\fldinst SEQ \#(key) \\* ARABIC}{\fldrslt \#(index)}}"#
      : String(index)
    let width = Int((Double(widthMM) * 1440 / 25.4).rounded())
    return #"\ql\li0\ri0\fi0\tqc\tx\#(width / 2)\tqr\tx\#(width)\tab "#
      + content + #"\tab {\f0\i0\b0\dn0 \#(left)\#(label)\#(right)}\par "#
  }
}
