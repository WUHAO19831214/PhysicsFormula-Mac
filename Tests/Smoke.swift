import WebKit

private final class TestDrag: NSObject, NSDraggingInfo {
  var draggingDestinationWindow: NSWindow?
  var draggingSourceOperationMask: NSDragOperation = .copy
  var draggingLocation = NSPoint.zero
  var draggedImageLocation = NSPoint.zero
  var draggedImage: NSImage? { nil }
  let draggingPasteboard = NSPasteboard.withUniqueName()
  var draggingSource: Any? { nil }
  var draggingSequenceNumber = 1
  var draggingFormation: NSDraggingFormation = .none
  var animatesToDestination = false
  var numberOfValidItemsForDrop = 1
  var springLoadingHighlight: NSSpringLoadingHighlight = .none
  func slideDraggedImage(to screenPoint: NSPoint) {}
  override func namesOfPromisedFilesDropped(atDestination dropDestination: URL) -> [String]? { nil }
  func resetSpringLoading() {}
  func enumerateDraggingItems(
    options: NSDraggingItemEnumerationOptions, for view: NSView?,
    classes: [AnyClass], searchOptions: [NSPasteboard.ReadingOptionKey: Any] = [:],
    using block: (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void
  ) {}
}

private func testDrop(_ web: EquationView) throws {
  let info = TestDrag()
  let board = info.draggingPasteboard
  defer { board.releaseGlobally() }
  func expect(_ ok: Bool, _ name: String) throws {
    guard ok else { throw Issue(name) }
  }
  let mt = try Data(contentsOf: URL(fileURLWithPath: ".build/samples/1-12.mt.rtf"))
  let word = try Data(contentsOf: URL(fileURLWithPath: ".build/samples/2-12.word.rtf"))
  board.clearContents()
  board.setString("v", forType: .string)
  try expect(try ImportedEquation.read(board, paste: true) == nil, "text passthrough")
  board.clearContents()
  board.setData(mt, forType: .rtf)
  let mini = CompactPanel()
  mini.handle.allowDrop = { true }
  mini.handle.receive = { board in
    (try? ImportedEquation.read(board)?.value) == "F_{\\text{合}}=ma"
  }
  if let screen = NSScreen.main {
    let bounds = screen.visibleFrame
    CompactPanel.position(mini, at: NSPoint(x: bounds.minX - 100, y: bounds.minY - 100), in: screen)
    try expect(bounds.contains(mini.frame), "compact panel at bottom left")
    CompactPanel.position(mini, at: NSPoint(x: bounds.maxX + 100, y: bounds.maxY + 100), in: screen)
    try expect(bounds.contains(mini.frame), "compact panel at top right")
  }
  info.draggingSourceOperationMask = .move
  try expect(
    mini.handle.draggingEntered(info).isEmpty && !mini.handle.performDragOperation(info),
    "no move to compact panel")
  try expect(web.draggingEntered(info).isEmpty && !web.performDragOperation(info), "move rejected")
  info.draggingSourceOperationMask = [.move, .copy]
  try expect(
    mini.handle.draggingEntered(info) == .copy && mini.handle.performDragOperation(info),
    "compact drop")
  try expect(web.draggingEntered(info) == .copy && web.prepareForDragOperation(info), "copy")
  try expect(web.performDragOperation(info), "MathType drag")
  web.concludeDragOperation(info)
  board.clearContents()
  board.setData(word, forType: .rtf)
  try expect(web.draggingEntered(info) == .copy && web.performDragOperation(info), "Word drag")
  board.clearContents()
  board.setData(Data([1]), forType: .png)
  try expect(!web.performDragOperation(info), "picture rejected")
  board.clearContents()
  board.setString("<math><mi>v</mi></math>", forType: .string)
  try expect(try ImportedEquation.read(board, paste: true)?.value == "v", "MathML")
}

func smoke(_ web: EquationView) {
  do { try testDrop(web) } catch {
    print("FAIL", error)
    exit(1)
  }
  let test = #"""
    (()=>{
    if(!$('dropHint').hidden||!$('status').textContent.includes('图片')||!mf.value.includes('frac'))throw Error('drop failed '+mf.value);
    action('undo');
    if(!mf.value.includes('合')||mf.value.includes('frac'))throw Error('undo '+mf.value);
    const current=mf.value;
    result(true,'',false);
    if(lastSubmitted||busy||mf.value!==current)throw Error('stay open');
    cfg.hideAfterCopy=true;render();
    if($('action').textContent!=='复制并隐藏')throw Error('hide option');
    cfg.hideAfterCopy=false;render();
    if($('action').textContent!=='复制公式')throw Error('copy option');
    const samples=[String.raw`F_{\text{合}}=ma`,String.raw`g=9.8\,\frac{\mathrm{m}}{\mathrm{s}^{2}}`,String.raw`E=n\left(\frac{\Delta\Phi}{\Delta t}\right)`,String.raw`\vec{F}_{1}+\vec{F}_{2}=0`,String.raw`\left\{\begin{array}{rcl}F-T&=&m_1a\\T-f&=&m_2a\end{array}\right.`,String.raw`g=9.8\,\mathrm{m}/\mathrm{s}^{2}`,String.raw`\sqrt{x_1^2+y^2}`,String.raw`v_{\text{max}}`,String.raw`\int_0^1 t\,\mathrm{d}t`,String.raw`F_{\text{浮}}=mg`];
    const data=[];
    function get(id){
        try{data.push([id,mf.value,xml()])}catch(e){data.push([id,mf.value,'error '+e.message])}
    }
    for(const [i,latex] of samples.entries()){mf.setValue(latex);get(String(i+1))}
    mf.setValue('');typeLetter('F');action('textsub');$('plain').value='合';enterPlain();typeLetter('=');typeLetter('m');typeLetter('a');get('1');
    mf.setValue('');action('frac');typeLetter('v');step(false);typeLetter('t');if(mf.value!=='\\frac{v}{t}')throw Error(mf.value);get('typed fraction');
    mf.setValue('');action('greek');typeLetter('a');get('greek');
    for(const id of ['frac','sub','sup','root','vec','cases','nroot','matrix','integral','derivative','parens','absolute','three','both','square','brace']){
      mf.setValue(['sub','sup','both'].includes(id)?'x':'');mf.position=mf.lastOffset;
      editor.action(id);const stem=mf.value;
      for(let i=0;i<8&&mf.value.includes('placeholder');i++){
         add('a');if(mf.value.includes('placeholder'))mf.executeCommand('moveToNextPlaceholder')
      }
      get(id+' '+stem)
    }
    for(const id of new Set(groups.flatMap(g=>g.items).filter(x=>!defs[x]&&!['(',')','[',']','{','}','|'].includes(x)))){
      mf.setValue('');editor.action(id);get('glyph '+id)
    }
    return data
    })()
    """#
  web.evaluateJavaScript(test) { value, error in
    guard let rows = value as? [[String]] else {
      print("JS failed", error as Any)
      exit(1)
    }
    var passed = 0
    for row in rows {
      do {
        let f = try Formula.read(row[2])
        let data = try exportRTF(f, size: 12, classic: true)
        let latex = try readObject(data)
        if let id = Int(row[0]), id <= 6 {
          let original = try Data(contentsOf: URL(fileURLWithPath: ".build/samples/\(id)-15.bin"))
          guard try Data(storage(f.native(15))) == original else {
            throw Issue("MTEF differs " + latex)
          }
        }
        if !row[0].hasPrefix("glyph") { print(row[0], latex) }
        passed += 1
      } catch { print("FAIL", row, error) }
    }
    print("Passed", passed, "/", rows.count)
    exit(passed == rows.count ? 0 : 1)
  }
}
