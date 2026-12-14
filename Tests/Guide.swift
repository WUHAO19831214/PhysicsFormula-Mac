import WebKit

// Snapshot only this test instance. No access to the user's desktop, documents,
// clipboard, keyboard shortcuts or saved user preferences is needed.
func guideScreenshots(_ web: EquationView) {
  let output = URL(fileURLWithPath: "docs/images", isDirectory: true)
  func save(_ bitmap: NSBitmapImageRep, as name: String) throws {
    guard let data = bitmap.representation(using: .png, properties: [:]) else { throw Issue(name) }
    try data.write(to: output.appendingPathComponent(name + ".png"))
    print("Captured", name, bitmap.pixelsWide, bitmap.pixelsHigh)
  }
  let help = delegate.usageAlert()
  help.window.appearance = NSAppearance(named: .aqua)
  help.layout()
  if let view = help.accessoryView,
    let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)
  {
    view.cacheDisplay(in: view.bounds, to: rep)
    do { try save(rep, as: "usage") } catch { print(error); exit(1) }
  }
  let bar = CompactPanel()
  let handle = bar.handle
  let rect = handle.bounds
  guard let bitmap = handle.bitmapImageRepForCachingDisplay(in: rect) else { exit(1) }
  handle.cacheDisplay(in: rect, to: bitmap)
  do { try save(bitmap, as: "compact") } catch {
    print(error)
    exit(1)
  }
  let examples = [
    ("editor", #"mf.setValue('v_{\\text{甲}}=v_0+at'); mf.position=mf.lastOffset; refresh()"#),
    ("scripts", #"""
      mf.setValue('');action('preBoth');typeLetter('6');step(false);typeLetter('1');typeLetter('4');
      step(false);typeLetter('C');typeLetter('+');action('preBoth');typeLetter('8');step(false);
      typeLetter('1');typeLetter('6');step(false);typeLetter('O');
      mf.position=5;setScript({pt:7,align:'center'});refresh();
      """#),
    ("arrange", "$('orderButton').click()"),
    ("calculus", #"""
      closeOrderMenu();current=groups.findIndex(g=>g.items.includes('unitvec'));render();
      mf.setValue('\\hat{e}_{x}+\\hat{e}_{y}\\qquad \\int_{0}^{2}x\\,\\mathrm{d}x=\\left.\\frac{x^2}{2}\\right|_{0}^{2}=2');
      mf.position=mf.lastOffset;refresh()
      """#),
    ("limits", #"""
      mf.setValue('\\lim\\limits_{x\\to0}\\frac{\\sin x}{x}=1\\qquad\\sum\\limits_{i=1}^{n}i=\\frac{n(n+1)}{2}');
      mf.position=mf.lastOffset;refresh()
      """#),
    ("matrix", #"""
      current=groups.findIndex(g=>g.items.includes('matrixOptions'));render();
      mf.setValue('A=\\begin{bmatrix}a&b\\\\c&d\\end{bmatrix}\\qquad\\begin{vmatrix}a&b\\\\c&d\\end{vmatrix}=ad-bc');
      mf.position=mf.lastOffset;refresh()
      """#),
    ("selection", #"""
      current=0;render();
      closeOrderMenu();
      mf.setValue('F_{\\text{安}}=NBIL=NB\\frac{E}{R}L=NB\\frac{\\Delta\\Phi}{\\Delta t}L');
      for(let j=1;j<=mf.lastOffset;j++){
        if(mf._mathfield.model.at(j).value==='Φ'){mf.selection={ranges:[[j-1,j]]};break}
      }
      $('fonts').value='Book Antiqua';$('fonts').onchange();$('bold').click();$('italic').click();
      """#),
    ("fonts", "openFonts()"),
    ("shortcuts", "closeFonts(false);openPrefs()"),
    (
      "subscript",
      "closePrefs();mf.setValue('F');mf.position=mf.lastOffset;action('textsub');$('plain').value='合'"
    ),
    (
      "fraction",
      #"cancelPlain();mf.setValue('g=9.8\\,\\frac{\\mathrm{m}}{\\mathrm{s}^2}');mf.position=mf.lastOffset;refresh()"#
    ),
    ("expanded", #"""
      current=groups.findIndex(g=>g.items.includes('fourScripts'));render();
      mf.setValue('\\text{ℒ}=T-V\\qquad x\\in\\text{ℝ}\\qquad {\\text{\u200b}}_{2}^{3}{X}_{1}^{4}');
      mf.position=mf.lastOffset;refresh()
      """#),
    ("numbered", "mf.setValue('E=mc^2');mf.position=mf.lastOffset;refresh();$('numChapter').value='1';openNumber()"),
  ]
  func capture(_ index: Int) {
    guard index < examples.count else { exit(0) }
    let (name, setup) = examples[index]
    let waitForDraw = """
      await document.fonts.ready;
      await new Promise(done => requestAnimationFrame(() => requestAnimationFrame(done)));
      return mf.shadowRoot.querySelector('.ML__base')?.textContent ?? '';
      """
    web.callAsyncJavaScript(setup + ";\n" + waitForDraw, arguments: [:], in: nil, in: .page) { result in
      print(name, result)
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
        let options = WKSnapshotConfiguration()
        options.snapshotWidth = 678
        web.takeSnapshot(with: options) { _, _ in
          DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            web.takeSnapshot(with: options) { image, error in
              guard let data = image?.tiffRepresentation, let rep = NSBitmapImageRep(data: data)
              else {
                print(error as Any)
                exit(1)
              }
              do { try save(rep, as: name) } catch {
                print(error)
                exit(1)
              }
              capture(index + 1)
            }
          }
        }
      }
    }
  }
  web.appearance = NSAppearance(named: .aqua)
  web.window?.level = .floating
  web.window?.orderFrontRegardless()
  capture(0)
}
