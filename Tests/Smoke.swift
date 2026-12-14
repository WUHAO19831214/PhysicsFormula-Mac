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
  // Optional local Word captures stay out of the repository and the app.
  if let path = ProcessInfo.processInfo.environment["WORD_DRAG_SAMPLE"] {
    board.setData(try Data(contentsOf: URL(fileURLWithPath: path)), forType: .rtf)
    try expect(web.draggingEntered(info) == .copy && web.performDragOperation(info), "Word capture")
    print("Word drag sample passed")
    board.clearContents()
    board.setData(mt, forType: .rtf)
  }
  let commands = delegate.settingsMenu().items.filter { !$0.isSeparatorItem }
  try expect(commands.map(\.action) == [
    #selector(App.preferences), #selector(App.editFonts), #selector(App.helpGuide),
    #selector(App.about), #selector(App.quit),
  ], "settings commands")
  try expect(commands.allSatisfy { $0.target === delegate && $0.image != nil },
    "settings actions and icons")
  try expect(commands[3].title.contains(delegate.version) && commands.last?.title == "退出物理公式",
    "version and direct exit")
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
  board.setData(Data(#"{\*\objdata 00}"#.utf8), forType: .rtf)
  let raw = try Data(Formula.read("<math><mi>v</mi></math>").native(12))
  board.setData(raw, forType: ImportedEquation.native[0])
  try expect(try ImportedEquation.read(board)?.value == "v", "second representation")
  board.setData(mt + mt, forType: .rtf)
  try expect((try? ImportedEquation.read(board)) == nil, "refuse multiple representations")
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
    if($('settings').title!=='设置'||$('settings').getAttribute('aria-haspopup')!=='menu'||
       $('settings').onclick!==showSettings||$('collapse').oncontextmenu!==showSettings)
      throw Error('settings entry points');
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
    // A single setValue() already combines scripts, so reproduce the actual input order.
    function label(s) {action('textsub');$('plain').value=s;enterPlain()}
    function power(n) {action('sup');typeLetter(n);navigate('moveAfterParent')}
    function resetForTyping(){mf.setValue('');mf.mode='math';mf.position=0}
    function scripts(s,expected) {
      const prior=mf.value,position=mf.position;
      get('scripts '+s);
      const raw=data[data.length-1][2];
      if(mf.value!==prior||mf.position!==position)throw Error('export changed selection');
      if((raw.match(/<msubsup>/g)||[]).length!==expected)throw Error(s+' '+raw);
    }
    resetForTyping();typeLetter('v');power('3');label('Te');scripts('upper first',1);
    resetForTyping();typeLetter('v');label('Te');power('3');scripts('lower first',1);
    resetForTyping();typeLetter('v');action('sub');typeLetter('0');navigate('moveAfterParent');power('2');scripts('number',1);
    resetForTyping();typeLetter('F');power('2');label('合');scripts('Chinese',1);
    resetForTyping();typeLetter('v');action('both');label('Te');step(false);typeLetter('3');scripts('label in sub slot',1);
    resetForTyping();typeLetter('F');label('安');typeLetter('=');action('frac');action('root');
    function product(){typeLetter('B');power('2');typeLetter('L');power('2');typeLetter('v');power('3');label('Te')}
    product();navigate('moveAfterParent');product();step(false);typeLetter('4');scripts('nested',2);
    resetForTyping();typeLetter('B');power('2');typeLetter('v');label('Te');scripts('separate',0);
    resetForTyping();typeLetter('v');action('both');typeLetter('0');
    let rejected=false;try{xml()}catch{rejected=true}
    if(!rejected)throw Error('unfilled script accepted');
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
    const defaultProfile=JSON.stringify(cfg.fonts);
    function selectChar(value,n=1) {
      for(let i=1;i<=mf.lastOffset;i++){
        const a=mf._mathfield.model.at(i);
        if(a.value===value && --n===0){mf.selection={ranges:[[i-1,i]]};refresh();return}
      }
      throw Error('missing letter '+value+mf.value)
    }
    function menuFont(name){$('fonts').value=name;$('fonts').onchange()}
    function expectStyle(id,letter,name){
      const m=xml();
      if(!m.includes('data-phys="'+id+'">'+letter+'<')||m.split('data-phys').length!==2||m.includes('#1a2b'))
        throw Error(name+' wrong run '+mf.value+' '+m);
      get('local '+name);
    }
    mf.setValue('F_{\\text{安}}=NBIL=NB\\frac{E}{R}L=NB\\frac{\\Delta\\Phi}{\\Delta t}L');
    selectChar('Φ');menuFont('Book Antiqua');$('bold').click();$('italic').click();
    expectStyle(7,'Φ','Phi');
    const formatted=mf.value;
    action('undo');expectStyle(5,'Φ','undo');
    action('redo');expectStyle(7,'Φ','redo');
    mf.setValue('');loadEquation(formatted);expectStyle(7,'Φ','reload');
    selectChar('Φ');$('autoStyle').click();
    if(xml().includes('data-phys'))throw Error('reset failed '+mf.value);
    mf.setValue('9.8^{2}');selectChar('8');$('bold').click();expectStyle(1,'8','number');
    mf.setValue('F_{\\text{安安}}');selectChar('安',2);menuFont('KaiTi');expectStyle(12,'安','Chinese');
    mf.setValue('\\alpha+\\alpha');selectChar('α',2);$('italic').click();expectStyle(0,'α','alpha');
    mf.setValue('vv');selectChar('v',2);menuFont('Times New Roman');expectStyle(2,'v','velocity');
    mf.setValue('v');selectChar('v');$('bold').click();mf.position=mf.lastOffset;
    typeLetter('a');expectStyle(7,'v','next input');
    mf.setValue('x');selectChar('x');$('raise').click();
    if(!mf.value.includes('placeholder')||!mf.value.includes('x'))throw Error('selected base lost '+mf.value);
    mf.setValue('v0');selectChar('0');$('lower').click();get('selection sub');
    mf.setValue('t2');selectChar('2');$('raise').click();get('selection sup');
    mf.setValue('v9');mf.executeCommand('selectAll');$('bold').click();
    if(!xml().includes('data-phys="7">v')||!xml().includes('data-phys="1">9'))throw Error('mixed '+mf.value+xml());
    if(JSON.stringify(cfg.fonts)!==defaultProfile)throw Error('changed defaults');
    const order=commonItems(),originalSave=save;
    if(order.length!==27||$('symbols').lastElementChild.id!=='orderButton')throw Error('common tools layout');
    save=()=>render();
    $('orderButton').click();$('arrange').click();
    const from=$('symbols').children[0],dest=$('symbols').children[26].getBoundingClientRect();
    from.dispatchEvent(new MouseEvent('mousedown',{bubbles:true}));
    document.dispatchEvent(new MouseEvent('mousemove',{clientX:dest.left+10,clientY:dest.top+10}));
    document.dispatchEvent(new MouseEvent('mouseup'));$('orderButton').click();
    if(arranging||commonItems().at(-1)!==order[0]||commonItems()[0]!==order[1])throw Error('cross row sort');
    $('orderButton').click();$('resetOrder').click();
    if(commonItems().join()!==order.join())throw Error('restore order');
    save=originalSave;
    resetForTyping();action('preBoth');typeLetter('6');
    if($('scriptTools').hidden||$('scriptPart').value!=='subscript')throw Error('subscript toolbar');
    $('scriptPt').value=7;$('scriptPt').onchange();
    document.querySelector('[data-align=center]').click();step(false);typeLetter('1');typeLetter('4');
    $('scriptPt').value=9;$('scriptPt').onchange();step(false);typeLetter('C');
    if(!xml().includes('data-pt="7" data-align="center"')||!xml().includes('data-pt="9"'))throw Error('lost size '+xml());
    get('pre both');
    for(const [id,name] of [['preSub','low'],['preSup','high']]){
      mf.setValue('C');mf.executeCommand('selectAll');action(id);typeLetter('6');get('pre '+name)
    }
    resetForTyping();action('preBoth');typeLetter('6');step(false);typeLetter('1');typeLetter('4');
    let incomplete=false;try{xml()}catch{incomplete=true}
    if(!incomplete)throw Error('accepted missing nucleus');
    step(false);typeLetter('C');action('sup');typeLetter('2');get('pre charge');
    mf.setValue('x_{12}^3');selectChar('3');setScript({pt:8,align:'right'});
    get('right custom');
    $('scriptPart').value='subscript';$('scriptPart').onchange();setScript({pt:6,align:'center'});
    if(!xml().includes('data-pt="6"')||!xml().includes('data-pt="8"'))throw Error('change slot '+xml());
    $('scriptReset').click();
    if(xml().includes('data-pt="6"')||!xml().includes('data-pt="8"'))throw Error('reset slot '+xml());
    action('undo');if(!xml().includes('data-pt="6"'))throw Error('undo slot '+xml());
    resetForTyping();action('unitvec');typeLetter('e');get('hat');
    mf.setValue('x');mf.executeCommand('selectAll');action('unitvec');get('hat selected');
    mf.setValue('\\frac{x^2}{2}');mf.executeCommand('selectAll');action('evaluate');
    typeLetter('0');step(false);typeLetter('2');get('evaluate');
    resetForTyping();action('evaluate');typeLetter('x');step(false);typeLetter('a');step(false);typeLetter('b');get('evaluate blank');
    for(const [op,content] of [['sumLimits','1ni'],['productLimits','1ni'],['limit','x0x'],['overUnder','Xab'],['det','abcd']]){
      resetForTyping();action(op);
      for(const c of content){typeLetter(c);if(mf.value.includes('placeholder'))step(false)}
      get('operator '+op);
    }
    for(const kind of ['vmatrix','pmatrix','bmatrix','matrix']){
      resetForTyping();action('matrixOptions');$('gridKind').value=kind;
      $('gridRows').value=3;$('gridCols').value=2;$('gridInsert').click();
      const n=kind==='vmatrix'?9:6;
      for(let i=1;i<=n;i++){typeLetter(String(i));if(i<n)step(false)}
      get('operator '+kind)
    }
    mf.setValue('\\hat{e}_x+\\hat{e}_y');get('operator vectors');
    mf.setValue('\\int_{0}^{2}x\\,\\mathrm{d}x=\\left.\\frac{x^2}{2}\\right|_{0}^{2}=2');get('operator integral');
    for(const chosen of [false,true]){
      resetForTyping();
      if(chosen){mf.setValue('X');mf.executeCommand('selectAll')}
      action('fourScripts');
      for(const c of chosen?'2314':'23X14'){typeLetter(c);if(c!=='4')step(false)}
      get('corners '+chosen)
    }
    for(const id of specialLetters){resetForTyping();action(id);get('math letter '+id)}
    mf.setValue('\\text{ℒ}=T-V\\qquad x\\in\\text{ℝ}');get('special sample');
    mf.setValue('\\text{ℬℰℱℋℐℒℳℛℯℊℴℓ}');get('script sample');
    mf.setValue('\\text{ℂℍℕℙℚℝℤℏ}');get('double sample');
    mf.setValue('E=mc^2');
    const unnumbered=xml();
    openNumber();
    $('numChapter').value=1;$('numSection').value=2;$('numIndex').value=3;
    $('numBrackets').value='[]';showNumber();
    if($('numberPanel').hidden||$('numberLabel').textContent!=='[1.2.3]'||$('numberCopy').disabled)throw Error('number panel');
    $('numSection').value=0;showNumber();
    if(!$('numberCopy').disabled)throw Error('invalid section');
    closeNumber();if(xml()!==unnumbered)throw Error('number changed formula');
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
        if ["corners false","special sample","script sample","double sample"].contains(row[0]) {
          for classic in [true,false] {
            let number = EquationNumber(chapter: 1, section: nil, index: 1, widthMM: 145,
                                        separator: ".", brackets: "()", automatic: true)
            let out = try exportRTF(f, size: 12, classic: classic, number: number)
            let value = classic ? try readObject(out) : try ImportedEquation.richText(out)?.value
            guard value == latex else { throw Issue("numbered \(latex) / \(value ?? "")") }
            let stem = row[0].split(separator: " ")[0]
            try out.write(to: URL(fileURLWithPath: ".build/seq-\(stem)-\(classic).rtf"))
          }
        }
        if row[0].hasPrefix("math letter ") || row[0].hasPrefix("corners ") {
          let expected = row[0].hasPrefix("corners ") ? "{\\text{\u{200b}}}_{2}^{3}X_{1}^{4}" : "\\text{\(row[0].last!)}"
          let word = try exportRTF(f, size: 12, classic: false)
          let back = try ImportedEquation.richText(word)?.value
          guard latex == expected, back == latex else { throw Issue("\(latex) / \(back ?? "") vs \(expected)") }
        }
        if let expected = ["hat": #"\hat{e}"#, "hat selected": #"\hat{x}"#,
                           "evaluate": #"\left.\frac{x^{2}}{2}\right|_{0}^{2}"#,
                           "evaluate blank": #"\left.x\right|_{a}^{b}"#][row[0]] {
          let word = try exportRTF(f, size: 12, classic: false)
          let back = try ImportedEquation.richText(word)?.value
          guard latex == expected, back == latex else { throw Issue("\(latex) / \(back ?? "")") }
        }
        if row[0].hasPrefix("pre ") || row[0] == "right custom" {
          let word = try exportRTF(f, size: 12, classic: false)
          let doc = String(decoding: word, as: UTF8.self)
          let back = try ImportedEquation.richText(word)?.value
          let anchor = "{\\text{\u{200b}}}"
          let expected = ["pre both": anchor + "_{6}^{14}C", "pre low": anchor + "_{6}C",
                          "pre high": anchor + "^{6}C", "pre charge": anchor + "_{6}^{14}C^{2}",
                          "right custom": "x_{12}^{3}"]
          guard latex == expected[row[0]], back == latex,
            doc.contains(#"\msPre"#) == row[0].hasPrefix("pre ") else {
              throw Issue("prescripts \(latex) vs \(back ?? "")")
          }
          if row[0] == "pre both" {
            let body = try Data(f.mtef())
            guard doc.contains(#"\msub\fs14 "#), doc.contains(#"\msup\fs18 "#),
              body.starts(with: [3,0,29,1,0,11,1,8]),
              body.range(of: Data([9,101] + word16(-224))) != nil else { throw Issue("script style") }
          }
        }
        if row[0].hasPrefix("operator ") {
          let word = try exportRTF(f, size: 12, classic: false)
          let back = try ImportedEquation.richText(word)?.value
          guard back == latex else { throw Issue("operation \(latex) vs \(back ?? "")") }
          let expected = ["operator sumLimits": #"\sum\limits_{1}^{n}i"#,
                          "operator productLimits": #"\prod\limits_{1}^{n}i"#,
                          "operator overUnder": #"\overset{b}{\underset{a}{X}}"#,
                          "operator limit": #"\lim\limits_{x→0}x"#]
          if let ref = expected[row[0]], latex != ref { throw Issue("operator mismatch " + latex) }
          if row[0] == "operator vmatrix" && !latex.contains(#"1&2&3\\4&5&6\\7&8&9"#) { throw Issue(latex) }
        }
        if row[0].hasPrefix("local ") {
          let word = try exportRTF(f, size: 12, classic: false)
          let back = try ImportedEquation.richText(word)?.value
          guard latex.contains(#"\textcolor{#1a2b"#), back == latex else {
            throw Issue("inline styles: \(latex) vs \(back ?? "")")
          }
        }
        if row[0] == "selection sub" && latex != "v_{0}" { throw Issue(latex) }
        if row[0] == "selection sup" && latex != "t^{2}" { throw Issue(latex) }
        if row[0].hasPrefix("scripts ") {
          let wordRTF = try exportRTF(f, size: 12, classic: false)
          let expected = [
            "scripts upper first": #"v_{\mathrm{T}\mathrm{e}}^{3}"#,
            "scripts lower first": #"v_{\mathrm{T}\mathrm{e}}^{3}"#,
            "scripts number": "v_{0}^{2}",
            "scripts Chinese": #"F_{\text{合}}^{2}"#,
            "scripts label in sub slot": #"v_{\mathrm{T}\mathrm{e}}^{3}"#,
            "scripts nested":
              #"F_{\text{安}}=\frac{\sqrt{B^{2}L^{2}v_{\mathrm{T}\mathrm{e}}^{3}}B^{2}L^{2}v_{\mathrm{T}\mathrm{e}}^{3}}{4}"#,
            "scripts separate": #"B^{2}v_{\mathrm{T}\mathrm{e}}"#,
          ]
          guard latex == expected[row[0]], try ImportedEquation.richText(wordRTF)?.value == latex
          else { throw Issue("script round trip: " + latex) }
        }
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
