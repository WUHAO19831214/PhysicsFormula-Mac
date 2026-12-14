'use strict';
const $=id=>document.getElementById(id), mf=$('mf');
const send=(event, extra={})=>window.webkit.messageHandlers.host.postMessage({event,...extra});
MathfieldElement.fontsDirectory=new URL('vendor/fonts/',location.href).href;
MathfieldElement.soundsDirectory=null;
mf.mathVirtualKeyboardPolicy='manual';mf.smartFence=true;mf.smartSuperscript=false;
mf.menuItems=[];mf.mathModeSpace='\\,';mf.placeholderSymbol='▢';
mf.removeExtraneousParentheses=false;
const defs={
  show:['呼出 / 隐藏','全局切换公式窗口'],submit:['复制公式','按设置回填 Word 或保留在剪贴板'],
  frac:['分式','选中内容作为分子，Tab 转到分母','\\frac{#0}{#?}','<span class="fr"><span>□</span><span>□</span></span>'],
  sub:['下标','进入下标槽','_{#?}','<i>x</i><sub>□</sub>'],
  sup:['上标','进入上标槽','^{#?}','<i>x</i><sup>□</sup>'],
  both:['上下标','依次填写上下标','_{#?}^{#?}','<i>x</i><span class="stack">□<br>□</span>'],
  fourScripts:['四角上下标','左下、左上、主体、右下、右上','{\\text{\u200b}}_{#?}^{#?}{#0}_{#?}^{#?}','<span class="stack">□<br>□</span><i>x</i><span class="stack">□<br>□</span>'],
  preSub:['左下标','左下标，Tab 转到主体','{\\text{\u200b}}_{#?}{#0}','<sub>□</sub><i>x</i>'],
  preSup:['左上标','左上标，Tab 转到主体','{\\text{\u200b}}^{#?}{#0}','<sup>□</sup><i>x</i>'],
  preBoth:['左侧上下标','左下标、左上标、主体','{\\text{\u200b}}_{#?}^{#?}{#0}','<span class="stack">□<br>□</span><i>x</i>'],
  root:['平方根','选中内容可直接套入根号','\\sqrt{#0}','√<span class="box">□</span>'],
  nroot:['任意次根','填写根指数与被开方数','\\sqrt[#?]{#?}','<sup>n</sup>√<span class="box">□</span>'],
  parens:['圆括号','随内容伸缩','\\left(#0\\right)','( <span class="box">□</span> )'],
  square:['方括号','随内容伸缩','\\left[#0\\right]','[ <span class="box">□</span> ]'],
  brace:['大括号','随内容伸缩','\\left\\{#0\\right\\}','{ <span class="box">□</span> }'],
  absolute:['绝对值','随内容伸缩','\\left|#0\\right|','| <span class="box">□</span> |'],
  unitvec:['单位向量','选中字母添加单位向量帽，或点击后输入字母','\\hat{#0}','<i>ê</i>'],
  evaluate:['定积分求值','选中原函数后添加求值竖线，依次填下限和上限','\\left.#0\\right|_{#?}^{#?}','<i>F</i>│<span class="stack">□<br>□</span>'],
  limit:['极限','填写趋近变量、趋近值和表达式','\\lim\\limits_{#?\\to #?} #0','<span class="bigOp">lim<small>□→□</small></span>'],
  sumLimits:['上下限求和','填写下限、上限和求和项','\\sum\\limits_{#?}^{#?} #0','<span class="bigOp"><small>□</small>∑<small>□</small></span>'],
  productLimits:['上下限连乘','填写下限、上限和乘积项','\\prod\\limits_{#?}^{#?} #0','<span class="bigOp"><small>□</small>∏<small>□</small></span>'],
  overUnder:['正上方和正下方标注','主体、下方标注、上方标注','\\overset{#?}{\\underset{#?}{#0}}','<span class="bigOp"><small>□</small><i>x</i><small>□</small></span>'],
  det:['二阶行列式','依次填写四个元素','\\begin{vmatrix}#?&#?\\\\#?&#?\\end{vmatrix}','│<span class="stack">□□<br>□□</span>│'],
  matrixOptions:['自定义矩阵或行列式','选择括号和行列数',null,'<span class="gridIcon">⊞ ⌄</span>'],
  vec:['矢量','在选中内容上方添加箭头','\\vec{#0}','<i>F⃗</i>'],
  cases:['二元方程组','插入左侧大括号与两行等式','\\left\\{\\begin{array}{rcl}#?&=&#?\\\\#?&=&#?\\end{array}\\right.','<span style="font-size:26px">{</span><span class="stack">□ = □<br>□ = □</span>'],
  three:['三行方程组','插入三行等式','\\left\\{\\begin{array}{rcl}#?&=&#?\\\\#?&=&#?\\\\#?&=&#?\\end{array}\\right.','{ ⋮'],
  matrix:['二阶矩阵','插入两行两列矩阵','\\begin{pmatrix}#?&#?\\\\#?&#?\\end{pmatrix}','(<span class="stack">□ □<br>□ □</span>)'],
  greek:['希腊字母前缀','再按 A 得 α、W 得 ω，按住 Shift 输入大写'],
  textsub:['中文下标','输入中文或说明性下标，回车确认',null,'<i>F</i><sub>合</sub>'],
  roman:['正体文字','插入单位或正体文字',null,'<span style="font-size:16px">Aa</span>'],
  integral:['定积分','填写积分上下限','\\int_{#?}^{#?} #?\\,\\mathrm{d}#?','∫<span class="stack">□<br>□</span>'],
  derivative:['微分','正体微分号和分式','\\frac{\\mathrm{d}#?}{\\mathrm{d}#?}','<span class="fr"><span>d<i>y</i></span><span>d<i>x</i></span></span>'],
  partial:['偏微分','偏微分式','\\frac{\\partial #?}{\\partial #?}','<span class="fr"><span>∂<i>y</i></span><span>∂<i>x</i></span></span>'],
  diff:['微分号','插入正体 d','\\mathrm{d}','d']
};
const greek=Object.fromEntries([...'abgdezhqiklmnxoprstufcyw'].map((c,i)=>[c,[...'αβγδεζηθικλμνξοπρστυφχψω'][i]]));
const glyphs={'·':'\\cdot ','×':'\\times ','÷':'\\div ','∫':'\\int ','∑':'\\sum ', '∏':'\\prod ','{':'\\{','}':'\\}','%':'\\%','°':'\\degree ','∥':'\\parallel ','∠':'\\angle ','∗':'\\ast ','φ':'\\varphi ','∇':'\\nabla '};
const specialLetters='ℬℰℱℋℐℒℳℛℯℊℴℓℂℍℕℙℚℝℤℏ';
const specialNames=['花体 B','花体 E','花体 F','花体 H','花体 I','花体 L','花体 M','花体 R','花体 e','花体 g','花体 o','花体 l','约化普朗克常量','双线 C','双线 H','双线 N','双线 P','双线 Q','双线 R','双线 Z'];
for(const c of specialLetters)glyphs[c]='\\text{'+c+'}';
let cfg,defaults,groups,current=0,canPaste=false,recorder='',prefix=false,composing=false,plainMode='',lastSubmitted=false,busy=false;
let timer,literal=false,barActive=false;
function syncInput(){
  const active=!!plainMode||mf.mode==='text';
  if(literal!==active||barActive!==!!plainMode){literal=active;barActive=!!plainMode;send('literal',{active,bar:barActive})}
}
function navigate(command){
  if(plainMode)return;
  mf.focus();mf.executeCommand(command);refresh()
}
function step(backward){
  if(mf.value.includes('\\placeholder'))navigate(backward?'moveToPreviousPlaceholder':'moveToNextPlaceholder');
  else navigate(backward?'moveBeforeParent':'moveAfterParent')
}
function typeLetter(s){
  if(plainMode){
    const field=$('plain');field.setRangeText(s,field.selectionStart,field.selectionEnd,'end');return
  }
  mf.focus();
  if(prefix){
    prefix=false;const ch=greek[s.toLowerCase()];
    if(ch)add(s===s.toUpperCase()?ch.toUpperCase():ch);
    notify()
  }else mf.executeCommand(['typedText',s,{simulateKeystroke:true}]);
  refresh()
}

const keyName=k=>(k||'').replaceAll('Cmd+','⌘').replaceAll('Ctrl+','⌃').replaceAll('Alt+','⌥').replaceAll('Shift+','⇧').replace('Enter','↩');
const shortcut=id=>cfg.enabled&&!cfg.disabled.includes(id)?keyName(cfg.keys[id]):'';
function notify(text='',error=false) {
  clearTimeout(timer);
  $('status').classList.toggle('error',error);
  $('status').textContent=text || (arranging?'拖动按钮调整顺序 · 点「完成」退出':prefix?'再按一个字母，Esc 取消':cfg.format==='mt'?'MathType 对象 · Tab 切换槽位':'Word 可编辑公式 · Tab 切换槽位');
  if(text)timer=setTimeout(()=>notify(),4500);
}
function refresh() {
  syncInput();
  if(families){syncFormat();syncScript()}
  $('hint').hidden=!!mf.value||composing;
  $('mode').textContent=prefix?'希腊字母 · 等待按键':mf.mode==='latex'?'命令输入':mf.mode==='text'?'正体文字':'数学';
}
// Common tools are ordered by stable IDs. Keep newly added tools on upgrades.
let arranging=false,dragTool=null;
function commonItems(){
  const available=groups[0].items;
  const kept=(cfg.commonOrder||[]).filter(id=>available.includes(id));
  return [...new Set([...kept,...available])]
}
function closeOrderMenu(){
  $('orderMenu').hidden=true;
  $('orderButton')?.setAttribute('aria-expanded','false')
}
function stopDrag(commit){
  if(!dragTool)return;
  const {item,ghost}=dragTool;
  ghost.remove();item.classList.remove('moving');dragTool=null;
  if(commit){
    cfg.commonOrder=Array.from($('symbols').querySelectorAll('[data-tool]'),b=>b.dataset.tool);
    save()
  }else render()
}
function setArrange(active){
  stopDrag(false);arranging=active;closeOrderMenu();render();
  if(!active)mf.focus()
}
function orderButton(){
  const b=document.createElement('button');
  b.id='orderButton';b.title=arranging?'完成排序':'自定义常用工具';
  b.setAttribute('aria-label',b.title);b.setAttribute('aria-haspopup','menu');
  b.setAttribute('aria-expanded','false');b.textContent=arranging?'完成':'••• ⌄';
  b.onmousedown=e=>e.preventDefault();
  b.onclick=()=>{
    if(arranging){setArrange(false);return}
    $('orderMenu').hidden=!$('orderMenu').hidden;
    b.setAttribute('aria-expanded',!$('orderMenu').hidden)
  };
  $('symbols').append(b)
}
function startToolDrag(e,item){
  e.preventDefault();
  if(!arranging||e.button!==0||dragTool)return;
  const rect=item.getBoundingClientRect(),ghost=item.cloneNode(true);
  ghost.classList.add('toolGhost');ghost.setAttribute('aria-hidden','true');
  Object.assign(ghost.style,{width:rect.width+'px',height:rect.height+'px',left:rect.left+'px',top:rect.top+'px'});
  const grid=$('symbols');
  const slots=Array.from(grid.querySelectorAll('[data-tool]'),b=>b.getBoundingClientRect());
  grid.append(ghost);item.classList.add('moving');
  dragTool={item,ghost,slots,x:e.clientX-rect.left,y:e.clientY-rect.top}
}
document.addEventListener('mousemove',e=>{
  if(!dragTool)return;
  const {item,ghost,slots,x,y}=dragTool;
  ghost.style.left=(e.clientX-x)+'px';ghost.style.top=(e.clientY-y)+'px';
  const index=slots.findIndex(r=>e.clientX>=r.left&&e.clientX<r.right&&e.clientY>=r.top&&e.clientY<r.bottom);
  if(index<0)return;
  const grid=$('symbols'),other=grid.children[index];
  if(other===item)return;
  const before=Array.from(grid.children,n=>n.getBoundingClientRect());
  const nodes=Array.from(grid.children);
  grid.insertBefore(item,nodes.indexOf(item)<index?other.nextSibling:other);
  nodes.forEach((n,i)=>{
    if(n===item||n===ghost)return;
    const r=n.getBoundingClientRect(),dx=before[i].left-r.left,dy=before[i].top-r.top;
    if((dx||dy)&&!matchMedia('(prefers-reduced-motion: reduce)').matches)
      n.animate([{transform:'translate('+dx+'px,'+dy+'px)'},{transform:'none'}],{duration:120,easing:'ease-out'})
  })
});
document.addEventListener('mouseup',()=>stopDrag(true));
window.addEventListener('blur',()=>{stopDrag(false);closeOrderMenu()});
document.addEventListener('mousedown',e=>{
  if(!e.target.closest('#orderButton,#orderMenu'))closeOrderMenu()
},true);
$('orderMenu').onmousedown=e=>e.preventDefault();
$('arrange').onclick=()=>setArrange(true);
$('resetOrder').onclick=()=>{closeOrderMenu();delete cfg.commonOrder;save();mf.focus()};
function render() {
  document.querySelectorAll('[data-format]').forEach(b=>b.classList.toggle('active',b.dataset.format===cfg.format));
  $('size').value=cfg.size;
  $('action').textContent=canPaste&&cfg.autoPaste?'插入 Word':cfg.hideAfterCopy?'复制并隐藏':'复制公式';
  $('submit').title=cfg.hideAfterCopy?'完成后隐藏窗口':'完成后保持窗口打开';
  $('submit').querySelector('kbd').textContent=shortcut('submit');
  Array.from($('groups').children).forEach((b,i)=>b.classList.toggle('active',i===current));
  closeOrderMenu();
  if(current!==0)arranging=false;
  const items=current===0?commonItems():groups[current].items;
  $('symbols').style.gridTemplateColumns=current===0||items.length===26||items.length===28?'repeat('+Math.ceil((items.length+(current===0?1:0))/2)+',minmax(0,1fr))':'';
  $('symbols').classList.toggle('arranging',arranging);
  $('symbols').replaceChildren();
  for (const id of items) {
    const b=document.createElement('button'), d=defs[id];
    if(d){ b.innerHTML=d[3];b.className='special';b.title=d[0]+(shortcut(id)?'   '+shortcut(id):'');}
    else {
      b.textContent=id;b.title=id;
      if(id.length===1&&specialLetters.includes(id)){
        b.title=specialNames[specialLetters.indexOf(id)];b.className='mathLetter'
      }
    }
    b.setAttribute('aria-label',b.title);
    b.dataset.tool=id;
    b.onmousedown=e=>startToolDrag(e,b);
    b.onclick=()=>{if(!arranging)action(id)};$('symbols').append(b)
  }
  if(current===0)orderButton();
  refresh(); paintScripts(); notify();
}
function configure(data) {
  cfg=data.config;defaults=data.defaults;families=data.families;initFormat();applyDisplayFonts();groups=data.groups;canPaste=data.canPaste;
  $('groups').replaceChildren();
  groups.forEach((group,i)=>{const b=document.createElement('button');b.textContent=group.name;
    b.onmousedown=e=>e.preventDefault();b.onclick=()=>{current=i;$('gridPanel').hidden=true;render();mf.focus()};$('groups').append(b)});
  $('size').replaceChildren();
  for(let i=8;i<=24;i++) $('size').add(new Option(i+' 磅',String(i)));
  render();present(false,canPaste);
}
function save(){send('save',{config:cfg});render()}
function present(settings,ready) {
  canPaste=ready;busy=false;render();
  if(settings){openPrefs();return}
  if(!$('prefs').hidden||!$('fontPanel').hidden||!$('numberPanel').hidden)return;
  if(plainMode){$('plain').focus();return}
  mf.focus();
  requestAnimationFrame(()=>{if(!plainMode&&$('prefs').hidden)mf.focus()});
  if(lastSubmitted){mf.executeCommand('selectAll');lastSubmitted=false}
}
function add(latex) {
  mf.focus();
  mf.insert(latex,{format:'latex',mode:'math',selectionMode:'placeholder',focus:true,scrollIntoView:true});
  refresh()
}
function syncGrid(){
  const square=$('gridKind').value==='vmatrix';
  $('gridCols').disabled=square;
  if(square)$('gridCols').value=$('gridRows').value
}
for(let n=1;n<=8;n++)for(const id of ['gridRows','gridCols'])$(id).add(new Option(n,n));
$('gridRows').value=$('gridCols').value=3;
$('gridKind').onchange=$('gridRows').onchange=syncGrid;
$('gridCancel').onclick=()=>{$('gridPanel').hidden=true;mf.focus()};
$('gridInsert').onclick=()=>{
  syncGrid();const env=$('gridKind').value;
  const line=Array(Number($('gridCols').value)).fill('#?').join('&');
  const body=Array(Number($('gridRows').value)).fill(line).join('\\\\');
  $('gridPanel').hidden=true;add('\\begin{'+env+'}'+body+'\\end{'+env+'}')
};
function action(id){
  if(id==='matrixOptions'){
    if(plainMode)cancelPlain();
    $('gridPanel').hidden=false;syncGrid();$('gridKind').focus();return
  }
  if(id!=='escape')$('gridPanel').hidden=true;
  if(id==='submit'){submit();return}
  if(id==='escape'){escapeUI();return}
  if(id==='greek'){prefix=true;mf.focus();notify();refresh();return}
  if(id==='textsub'||id==='roman'){
    plainMode=id;syncInput();$('supLabel').textContent=defs[id][0];
    $('plain').value='';$('supplement').hidden=false;$('plain').focus();return
  }
  if(id==='import'){if(plainMode||composing)notify('请先完成当前文字输入',true);else send('read');return}
  if(id==='clear'){mf.focus();mf.executeCommand('selectAll');mf.executeCommand('deleteBackward');refresh();return}
  if(id==='undo'||id==='redo'){mf.focus();mf.executeCommand(id);refresh();return}
  if(plainMode)cancelPlain();
  const templ=defs[id]?.[2];
  if((id==='sub'||id==='sup')&&!mf.selectionIsCollapsed){scriptSelection(id);return}
  if(templ) add(mf.selectionIsCollapsed?templ.replaceAll('#0','#?'):templ);
  else add(glyphs[id]||id);
}
function cancelPlain(){plainMode='';syncInput();$('supplement').hidden=true;mf.focus()}
function enterPlain() {
  const text=$('plain').value.trim();
  if(!text){cancelPlain();return}
  if(/[\\{}$#&^_%~]/.test(text)){notify('正体输入仅接受普通文字，结构请用上方按钮。',true);return}
  const expr='\\text{'+text+'}',sub=plainMode==='textsub';
  cancelPlain();add(sub?'_{'+expr+'}':expr);setTimeout(()=>{if(!plainMode&&$('prefs').hidden){mf.blur();mf.focus()}},0)
}
// MathLive 0.111.4 sometimes emits a second, baseless script after a separate
// toolbar insertion. Repair only the exported tree, preserving the live selection.
function normalizeScripts(source) {
  if(!source.includes('<msub')&&!source.includes('<msup'))return source;
  const doc=new DOMParser().parseFromString(source,'application/xml');
  if(doc.querySelector('parsererror'))throw Error('无法解析公式，请检查输入的符号');
  let changed=false;
  for(const tail of doc.querySelectorAll('msub,msup')){
    const head=tail.previousElementSibling;
    if(!head||head.childElementCount!==2||tail.childElementCount!==1)continue;
    if(!['math','mrow','mstyle','msqrt','mtd','mpadded'].includes(tail.parentElement.localName))continue;
    if(head.localName!==(tail.localName==='msub'?'msup':'msub'))continue;
    const [base,first]=head.children,second=tail.firstElementChild;
    if(!base.textContent.trim()||!first.textContent.trim()||!second.textContent.trim())continue;
    const both=doc.createElementNS(head.namespaceURI,'msubsup');
    head.replaceWith(both);
    if(tail.localName==='msub')both.append(base,second,first);
    else both.append(base,first,second);
    tail.remove();
    changed=true;
  }
  // A zero-width anchor separates a left script from any preceding right script.
  for(const node of doc.querySelectorAll('msub,msup,msubsup')){
    if(node.firstElementChild?.textContent!=='\u200b')continue;
    const base=node.nextElementSibling;
    if(!base||base.localName==='mo'||!base.textContent.trim())throw Error('左侧标注后缺少主体');
    const multi=doc.createElementNS(node.namespaceURI,'mmultiscripts');
    const make=name=>doc.createElementNS(node.namespaceURI,name);
    const [,a,b]=node.children;
    if(!a||node.localName==='msubsup'&&!b)throw Error('请填完整左侧上下标');
    multi.append(base,make('mprescripts'),node.localName==='msup'?make('none'):a,
      node.localName==='msub'?make('none'):b||a);
    node.replaceWith(multi);changed=true
  }
  // The text-subscript command can itself be used inside a selected lower slot.
  // Only unwrap a baseless text label. Leave genuine nested scripts intact.
  for(const parent of doc.querySelectorAll('msub,msubsup')){
    const lower=parent.children[1];
    if(lower?.localName!=='msub'||lower.childElementCount!==1)continue;
    const label=lower.firstElementChild;
    if(label.localName!=='mtext'||!label.textContent.trim())continue;
    lower.replaceWith(label);
    changed=true;
  }
  return changed?new XMLSerializer().serializeToString(doc.documentElement):source;
}
function xml() {
  if(!mf.value.trim())throw Error('请先输入公式');
  if(mf.value.includes('\\placeholder')||mf.mode==='latex'||mf.value.includes('\\right?'))throw Error('请填完整槽位和括号后再复制');
  const m=styledMathML().replaceAll('&ne;','≠');
  if(!m||/merror|<m[^<>]*>\?<\/|>\?</.test(m))throw Error('公式含未完成的结构');
  return normalizeScripts('<math xmlns="http://www.w3.org/1998/Math/MathML">'+m+'</math>');
}
function numberOptions(){
  const val=id=>$(id).value===''?null:Number($(id).value);
  return {chapter:val('numChapter'),section:val('numSection'),index:val('numIndex'),
    separator:$('numSep').value,brackets:$('numBrackets').value,
    automatic:$('numKind').value==='seq',widthMM:Math.round(val('numWidth')*10)}
}
function showNumber(){
  const n=numberOptions();
  const good=[...$('numberFields').querySelectorAll('input')].every(el=>el.validity.valid);
  const parts=[n.chapter,n.section,n.index].filter(x=>x!==null);
  $('numberLabel').textContent=good?n.brackets.slice(0,1)+parts.join(n.separator)+n.brackets.slice(1):'—';
  $('indexLabel').textContent=n.automatic?'预览序号':'公式序号';
  $('numberCopy').disabled=!good||busy;
  $('numberHint').textContent=!good?'章、节可留空或填 1–999，序号填 1–9999，正文宽度填 8–22 厘米。':
    '请在 Word 空段落中常规粘贴，正文宽度为页面宽度减去左右页边距。'+
    (n.automatic?'同一章、节按 Word 域排序。序号仅供预览，粘贴或调整顺序后请更新域。':'固定编号不会随文档顺序改变。')
}
function openNumber(){
  if(busy||composing||plainMode){notify('请先完成当前输入',true);return}
  let math;
  try{math=xml()}catch(e){notify(e.message,true);return}
  prefix=false;$('gridPanel').hidden=true;closeOrderMenu();
  $('numberPanel').hidden=false;
  $('numberMode').textContent=cfg.format==='mt'?'MathType 7':'Word 原生';
  $('numberSample').replaceChildren();$('numberFallback').hidden=false;
  showNumber();send('preferences',{open:true});send('numberPreview',{xml:math});
  $('numKind').focus()
}
function renderNumber(box){
  $('numberFallback').hidden=!!box;
  if(box)drawSample($('numberSample'),box)
}
function closeNumber(){
  if($('numberPanel').hidden)return;
  $('numberPanel').hidden=true;send('preferences',{open:false});mf.focus()
}
function numberCopied(){
  busy=false;
  const auto=numberOptions().automatic;
  closeNumber();notify(auto?'已复制，请在 Word 空行粘贴并更新域':'已复制，请在 Word 空行粘贴')
}
$('number').onmousedown=e=>e.preventDefault();
$('number').onclick=openNumber;
$('numberFields').oninput=showNumber;
$('numberCancel').onclick=closeNumber;
$('numberCopy').onclick=()=>{
  if(busy||$('numberCopy').disabled)return;
  try{
    const math=xml();busy=true;$('numberCopy').disabled=true;
    send('export',{xml:math,number:numberOptions()})
  }catch(e){busy=false;showNumber();$('numberHint').textContent=e.message}
};
function submit(){
  if(!$('numberPanel').hidden)return;
  if(busy||composing)return;
  if(plainMode){enterPlain();return}
  try {const math=xml();busy=true;send('export',{xml:math,latex:mf.value})}
  catch(e){notify(e.message,true);mf.focus()}
}
function result(ok,msg,hidden=false) {
  busy=false;lastSubmitted=ok&&hidden;
  if(!$('numberPanel').hidden){showNumber();$('numberHint').textContent=msg;return}
  if(msg)notify(msg,!ok);
  if(!hidden&&!plainMode&&$('prefs').hidden&&$('fontPanel').hidden)mf.focus()
}
function pasteTarget(ready){canPaste=ready;render()}
function dragging(active){$('dropHint').hidden=!active}
function loadEquation(value,source='MathType') {
  if(!value||composing||plainMode||!$('prefs').hidden||!$('fontPanel').hidden||!$('numberPanel').hidden)return;
  $('gridPanel').hidden=true;
  prefix=false;lastSubmitted=false;
  for(const match of value.matchAll(/#1a2b([\da-f]{2})/ig))ensureBookStyle(parseInt(match[1],16));
  mf.focus();
  mf.executeCommand('selectAll');
  mf.insert(value,{format:'latex',mode:'math',insertionMode:'replaceSelection',selectionMode:'after',focus:true,scrollIntoView:true});
  mf.position=mf.lastOffset;refresh();notify('已读入 '+source+' 公式 · ⌘Z 可撤销')
}
function escapeUI() {
  if(!$('numberPanel').hidden){closeNumber();return}
  if(!$('gridPanel').hidden){$('gridCancel').click();return}
  if(!$('orderMenu').hidden){closeOrderMenu();return}
  if(arranging){setArrange(false);return}
  if(!$('fontPanel').hidden){closeFonts(false);return}
  if(recorder){recorder='';settingsRows();return}
  if(!$('prefs').hidden){closePrefs();return}
  if(prefix){prefix=false;refresh();notify();return}
  if(plainMode){cancelPlain();return}
  send('hide')
}
const switches=['enabled','hotkey','autoPaste','hideAfterCopy'];
function openPrefs(){
  closeNumber();
  if(!$('fontPanel').hidden)closeFonts(false);
  recorder='';prefix=false;
  $('prefs').hidden=false;
  for(const id of switches)$(id).checked=cfg[id];
  settingsRows();$('done').focus();send('preferences',{open:true})
}
function closePrefs(){recorder='';send('recording',{active:false});$('prefs').hidden=true;send('preferences',{open:false});mf.focus();render()}
function prefMessage(s,error=false){$('prefInfo').textContent=s;$('prefInfo').classList.toggle('error',error)}
function settingsRows() {
  send("recording",{active:!!recorder});
  prefMessage(recorder?'按下新组合键，Esc 取消。':'点击右侧按键即可修改。除呼出键外，其余只在公式编辑区生效。');
  const list=$('keyRows'),top=list.scrollTop;
  list.replaceChildren();
  for(const id of Object.keys(defs).filter(id=>id in cfg.keys)){
    const binding=cfg.keys[id];
    const row=document.createElement('div');row.className='keyrow';
    const check=document.createElement('input');check.type='checkbox';check.checked=!cfg.disabled.includes(id);
    check.setAttribute('aria-label','启用'+defs[id][0]);check.onchange=()=>{
      recorder='';cfg.disabled=cfg.disabled.filter(v=>v!==id);if(!check.checked)cfg.disabled.push(id);save();settingsRows()
    };
    let title=document.createElement('strong'),info=document.createElement('span'),btn=document.createElement('button');
    title.textContent=defs[id][0];info.textContent=defs[id][1];
    btn.textContent=recorder===id?'请按键…':keyName(binding);btn.classList.toggle('armed',recorder===id);
    btn.onclick=()=>{recorder=recorder===id?'':id;settingsRows()};
    row.append(check,title,info,btn);list.append(row)
  }
  list.scrollTop=top
}
function configResult(c,error) {
  cfg=c;applyDisplayFonts();
  if(!$('prefs').hidden){
    for(const id of switches)$(id).checked=cfg[id];
    if(error){settingsRows();prefMessage(error,true)}
  }
  render();if(error)notify(error,true)
}
function capture(binding) {
  if(!recorder)return;
  const occupied=Object.keys(cfg.keys).find(k=>k!==recorder&&cfg.keys[k]===binding);
  if(occupied){prefMessage('已用于“'+defs[occupied][0]+'”，请换一个组合键。',true);return}
  cfg.keys[recorder]=binding;recorder='';settingsRows();save()
}
function keydown(e) {
  if(e.isComposing||composing)return;
  const swallow=()=>{e.preventDefault();e.stopImmediatePropagation()};
  if(!$('numberPanel').hidden){
    if(e.key==='Escape'){swallow();closeNumber()}
    else if(e.metaKey&&e.key==='Enter'){swallow();$('numberCopy').click()}
    return
  }
  if(e.key==='Escape'&&mf.mode!=='latex'){swallow();escapeUI();return}
  if(!$('prefs').hidden) {
    if(!recorder||['Meta','Alt','Shift','Control'].includes(e.key))return;
    swallow();
    let key=e.code.replace(/^(Key|Digit)/,'');
    if(!/^(?:[A-Z0-9]|Enter)$/.test(key)||!(e.metaKey||e.ctrlKey||e.altKey)){prefMessage('请用修饰键加字母、数字或回车。',true);return}
    capture((e.ctrlKey?'Ctrl+':'')+(e.altKey?'Alt+':'')+(e.shiftKey?'Shift+':'')+(e.metaKey?'Cmd+':'')+key);return
  }
  if(!$('fontPanel').hidden)return;
  if(plainMode){if(e.key==='Enter'){swallow();enterPlain()}return}
  if(prefix&&e.code.startsWith('Key')){
    swallow();prefix=false;
    const s=greek[e.code.slice(-1).toLowerCase()];
    if(s)add(e.shiftKey?s.toUpperCase():s);notify();refresh();return
  }
  if(e.key==='Tab'){
    swallow();
    step(e.shiftKey)
  }
}
window.addEventListener('keydown',keydown,true);
window.addEventListener('compositionstart',()=>{composing=true;refresh();send('composing',{active:true})},true);
window.addEventListener('compositionend',()=>{composing=false;refresh();send('composing',{active:false})},true);
for(const id of ['undo','redo','clear','import','submit']){
  $(id).onmousedown=e=>e.preventDefault();$(id).onclick=()=>action(id)
}
for(const b of document.querySelectorAll('[data-format]'))b.onclick=()=>{cfg.format=b.dataset.format;save();mf.focus()};
$('size').onchange=()=>{cfg.size=Number($('size').value);save();mf.focus()};
$('collapse').onmousedown=e=>e.preventDefault();
$('collapse').onclick=()=>send('collapse');
function showSettings(event){
  event.preventDefault();
  const rect=event.currentTarget.getBoundingClientRect();
  send('settingsMenu',{right:rect.right,bottom:rect.bottom});
}
$('settings').onmousedown=e=>e.preventDefault();
$('settings').onclick=showSettings;
$('settings').oncontextmenu=$('collapse').oncontextmenu=showSettings;
$('done').onclick=closePrefs;
$('confirm').onclick=enterPlain;$('cancel').onclick=cancelPlain;
$('reset').onclick=()=>{cfg.keys={...defaults.keys};cfg.disabled=[];cfg.enabled=true;cfg.hotkey=true;openPrefs();save()};
for(const id of switches)$(id).onchange=()=>{cfg[id]=$(id).checked;save()};
$('access').onclick=()=>send('access');
for(const ev of ['input','change','selection-change','mode-change','mount'])mf.addEventListener(ev,refresh);
document.addEventListener('contextmenu',e=>e.preventDefault());
$('mathArea').addEventListener('mousedown',e=>{if(e.target===$('mathArea')){e.preventDefault();mf.focus()}});
window.editor={numberCopied,renderNumber,configure,dragging,pasteTarget,openFonts,renderFontPreview,bookFont,step,navigate,typeLetter,action,present,result,loadEquation,configResult,capture,escapeUI,notify,openPrefs};

let families,draft,showExample=true;
const fontNames={SimSun:'宋体',KaiTi:'楷体',SimHei:'黑体',FangSong:'仿宋'};
const roleNames={variable:['物理量字母','F、m、a、V'],velocity:['速度 v','仅小写变量 v'],chinese:['中文','合、浮、甲、滑'],number:['数字','9.8、上下标数字'],unit:['正体文字','单位、缩写、微分号']};
// MathLive 0.111.4 serializes colour runs in its undo history and LaTeX, but
// has no arbitrary font-family for math atoms. Reserve one internal colour
// range for local styles; CSS replaces it with ink and the selected typeface.
// Neither the marker nor LaTeX is passed to either Word renderer.
const marker=id=>'#1a2b'+id.toString(16).padStart(2,'0');
function localID(atom){
  const color=atom?.style?.color;
  if(!/^#1a2b[0-9a-f]{2}$/i.test(color))return;
  const id=parseInt(color.slice(-2),16);
  if(id<families.inline.length*4)return id
}
function formatID(atom){
  const id=localID(atom);
  if(id!==undefined)return id;
  const s=atom.value;
  let style;
  if(/\p{Script=Han}/u.test(s))style=cfg.fonts.chinese;
  else if(/[\d.]/.test(s))style=cfg.fonts.number;
  else if(atom.mode==='text'||atom.style.variantStyle==='up')style=cfg.fonts.unit;
  else if(/\p{Script=Greek}/u.test(s))style={family:'Times New Roman',italic:s===s.toLowerCase()};
  else style=s==='v'?cfg.fonts.velocity:cfg.fonts.variable;
  return 4*families.inline.indexOf(style.family)+(style.italic?2:0)
}
function selectedLetters(){
  if(mf.selectionIsCollapsed||!mf._mathfield)return [];
  const model=mf._mathfield.model,result=[];
  for(const [a,b] of mf.selection.ranges){
    for(let i=Math.min(a,b)+1;i<=Math.max(a,b);i++){
      const atom=model.at(i);
      if((atom.type==='mord'||atom.type==='text')&&atom.value&&/^[\p{L}\d.]$/u.test(atom.value))
        result.push([i,formatID(atom)])
    }
  }
  return result
}
function ensureBookStyle(id){
  if((id>>2)!==1)return;
  const italic=!!(id&2),bold=!!(id&1),key=bold?id:italic;
  if(!bookRequests.has(key)){bookRequests.add(key);send('fontData',{italic,bold})}
}
function syncFormat(){
  const selected=selectedLetters(),first=selected[0]?.[1]>>2;
  const mixed=selected.some(([,v])=>(v>>2)!==first);
  const title=$('fonts').options[0];
  if(!title)return;
  const family=families.inline[first];
  if(selected.length&&!mixed&&![...$('fonts').options].some(x=>x.value===family))
    $('fonts').add(new Option(fontNames[family]||family,family),1);
  title.text=mixed?'多种字体':'字体';
  $('fonts').value=selected.length&&!mixed?family:'';
  for(const [id,bit] of [['bold',1],['italic',2]]){
    const has=selected.filter(([,v])=>v&bit).length;
    $(id).setAttribute('aria-pressed',!has?'false':has===selected.length?'true':'mixed')
  }
}
function formatSelection(op,family){
  mf.focus();
  const selected=selectedLetters();
  if(!selected.length||plainMode||composing){notify('请先选中要调整的字母、数字或中文',true);syncFormat();return}
  const bit=op==='bold'?1:2,unset=selected.every(([,id])=>id&bit);
  const model=mf._mathfield.model;
  // Apply a mixed selection in one undo step while retaining its other traits.
  let changed=false;
  for(const [i,old] of selected){
    let id=op==='family'?families.inline.indexOf(family)*4+(old&3):unset?old&~bit:old|bit;
    ensureBookStyle(id);
    const color=op==='autoStyle'?'none':marker(id);
    if(localID(model.at(i))===(op==='autoStyle'?undefined:id))continue;
    changed=true;
    mf.applyStyle({color},{operation:'set',range:[i-1,i],silenceNotifications:true})
  }
  if(changed)mf._mathfield.snapshot();
  refresh();notify()
}
function scriptSelection(id){
  const [a,b]=mf.selection.ranges[0],base=mf._mathfield.model.at(Math.min(a,b));
  if(!base||['first','mrel','mbin','mopen'].includes(base.type)){
    add(id==='sub'?'#0_{#?}':'#0^{#?}');return
  }
  add(id==='sub'?'_{#0}':'^{#0}')
}
function initFormat(){
  // New keystrokes next to a formatted character must follow the defaults.
  const inherit=mf.onInsertStyle;
  mf.onInsertStyle=(...args)=>{
    const style={...inherit?.(...args)};
    if(/^#1a2b[0-9a-f]{2}$/i.test(style.color)){delete style.color;delete style.verbatimColor}
    return style
  };
  const menu=$('fonts');
  menu.replaceChildren(new Option('字体',''));
  menu.options[0].disabled=true;
  const available=[...families.latin,...families.east];
  for(const family of ['Times New Roman','Book Antiqua','SimSun','KaiTi','Arial','SimHei']){
    if(available.includes(family))menu.add(new Option(fontNames[family]||family,family))
  }
  menu.add(new Option('恢复自动格式','autoStyle'));
  menu.add(new Option('默认字体设置…','defaults'));
  menu.onchange=()=>{
    const value=menu.value;
    if(value==='defaults'){syncFormat();openFonts()}
    else if(value)formatSelection(value==='autoStyle'?value:'family',value)
  };
  for(const id of ['bold','italic','lower','raise','autoStyle']){
    $(id).onmousedown=e=>e.preventDefault();
    $(id).onclick=()=>id==='lower'||id==='raise'?action(id==='lower'?'sub':'sup'):formatSelection(id)
  }
  const sheet=document.createElement('style');
  const aliases={SimSun:'Songti SC',KaiTi:'Kaiti SC',SimHei:'Heiti SC',FangSong:'STFangsong'};
  for(const [i,family] of families.inline.entries()){
    const font=family==='Book Antiqua'?'"PhysBook","Book Antiqua"':'"'+family+'","'+(aliases[family]||'Times New Roman')+'"';
    for(let bits=0;bits<4;bits++){
      const selector=':host(#mf) .ML__base [style*="color:'+marker(4*i+bits)+'" i]';
      sheet.textContent+=selector+','+selector+' *{color:var(--ink)!important;font-family:'+font+',serif!important;font-style:'+(bits&2?'italic':'normal')+'!important;font-weight:'+(bits&1?'700':'400')+'!important;font-synthesis:weight style!important}\n'
    }
  }
  mf.shadowRoot.append(sheet)
}

// MathLive's MathML writer drops color and combines adjacent digits/text.
// Label only the explicitly styled glyphs for one synchronous serialization.
// Digits keep their numeric classification so superscripts stay on the number.
function styledMathML(){
  const model=mf._mathfield.model,marks=new Map();
  let source;
  const branches=[];
  try{
    for(let i=1;i<=mf.lastOffset;i++){
      const atom=model.at(i),id=localID(atom);
      if(id===undefined||!atom.value||!['text','mord'].includes(atom.type))continue;
      if(marks.size>=650)throw Error('公式太复杂，请分段输入');
      const key=String.fromCharCode(0xe000+marks.size);
      const digit=atom.isDigit();
      marks.set(key,{atom,id,digit,value:atom.value,command:atom.command});
      if(digit&&atom.mode!=='text')atom.asDigit=()=>key;
      else {atom.value=key;atom.command=key}
    }
    // Keep formatting attached to its actual slot even in matrices and nested scripts.
    for(const atom of allScripts()){
      for(const part of parts){
        const style=atom.style.scriptFormat?.[part],branch=atom[part];
        if(!branch||!style)continue;
        const key=String.fromCharCode(0xf000+branches.length);
        const mark={mode:'math',type:'mord',style:{},command:key,value:key,isDigit:()=>false};
        branch.splice(1,0,mark);
        branches.push({key,branch,style})
      }
    }
    source=mf.getValue('math-ml')
  }finally{
    for(const {branch} of branches)branch.splice(1,1);
    for(const {atom,digit,value,command} of marks.values()){
      if(digit&&atom.mode!=='text')delete atom.asDigit;
      else {atom.value=value;atom.command=command}
    }
  }
  if(!marks.size&&!branches.length)return source;
  const doc=new DOMParser().parseFromString('<math>'+source.replaceAll('&ne;','≠')+'</math>','application/xml');
  for(const {key,style} of branches){
    const flag=[...doc.querySelectorAll('mi')].find(n=>n.textContent===key);
    const row=flag?.parentElement;
    if(!row||row.localName!=='mrow')throw Error('请检查上下标内容');
    if(flag.nextElementSibling?.textContent==='\u2062')flag.nextElementSibling.remove();
    flag.remove();
    if(style.pt)row.setAttribute('data-pt',style.pt);
    if(style.align)row.setAttribute('data-align',style.align)
  }
  for(const node of doc.querySelectorAll('mi,mn,mtext,mo')){
    if(![...node.textContent].some(ch=>marks.has(ch)))continue;
    const row=doc.createElement('mrow');
    for(const ch of node.textContent){
      const token=node.cloneNode(false),mark=marks.get(ch);
      token.textContent=mark?.value??ch;
      if(mark){token.setAttribute('data-phys',mark.id);marks.delete(ch)}
      row.append(token)
    }
    node.replaceWith(row.childElementCount===1?row.firstElementChild:row)
  }
  if(marks.size||doc.querySelector('parsererror'))throw Error('选区格式无法导出，请恢复自动格式后重试');
  return doc.documentElement.innerHTML
}
function fontRows(){
  $('fontRows').replaceChildren();
  for(const [key,[label,example]] of Object.entries(roleNames)){
    const row=document.createElement('div'),style=draft[key];
    row.className='fontrow';
    const name=document.createElement('strong'),hint=document.createElement('span');
    name.textContent=label;hint.textContent=example;
    const sel=document.createElement('select');sel.setAttribute('aria-label',label+'字体');
    const list=key==='chinese'?families.east:families.latin;
    for(const f of list)sel.add(new Option(fontNames[f]||f,f));
    if(!list.includes(style.family))sel.add(new Option(style.family+'（缺失）',style.family));
    sel.value=style.family;
    sel.onchange=()=>{style.family=sel.value;requestPreview()};
    const seg=document.createElement('div');seg.className='style';
    for(const it of (key==='chinese'?[false]:[false,true])){
      const b=document.createElement('button');b.textContent=it?'斜体':'正体';
      b.setAttribute('aria-label',label+b.textContent);b.setAttribute('aria-pressed',it===style.italic);
      b.classList.toggle('active',it===style.italic);
      b.onclick=()=>{style.italic=it;fontRows();requestPreview()};
      seg.append(b)
    }
    row.append(name,hint,sel,seg);$('fontRows').append(row)
  }
}
function requestPreview(){
  let current='';
  try {current=xml()}catch{}
  $('switchPreview').disabled=!current;
  $('switchPreview').textContent=!current?'输出示例':showExample?'示例 ⇄ 当前':'当前 ⇄ 示例';
  send('fontPreview',{fonts:draft,xml:showExample?'':current})
}
function renderFontPreview(box,actual){
  const svg=$('sample');svg.replaceChildren();
  $('applyFonts').disabled=!box;
  if(!box){$('fontHint').textContent='字体不可用，或公式中含缺少字形的字符。请选择其他字体。';return}
  drawSample(svg,box);
  $('fontHint').textContent=(actual?'当前公式':'样例')+'按 MathType 输出字形预览。默认设置只影响未单独指定格式的字符。'
}
function drawSample(svg,box){
  svg.replaceChildren();
  svg.setAttribute('viewBox',box.view);svg.style.width=box.width*32+'px';svg.style.height=box.height*32+'px';
  for(const d of box.paths){
    const path=document.createElementNS('http://www.w3.org/2000/svg','path');path.setAttribute('d',d);svg.append(path)
  }
}
function openFonts(){
  closeNumber();
  if(!$('prefs').hidden)closePrefs();
  draft=JSON.parse(JSON.stringify(cfg.fonts));prefix=false;
  $('fontPanel').hidden=false;send('preferences',{open:true});
  showExample=!mf.value;fontRows();requestPreview();$('applyFonts').focus()
}
function closeFonts(apply){
  $('fontPanel').hidden=true;send('preferences',{open:false});
  if(apply){cfg.fonts=draft;applyDisplayFonts();save()}
  mf.focus()
}
const bookSources=new Map(),bookRequests=new Set();
let fontSignature='',cssFaces=[];
function bookFont(italic,data,bold=false){
  const variant=new FontFace('PhysBook','url("data:font/ttf;base64,'+data+'")',{style:italic?'italic':'normal',weight:bold?'700':'400'});
  document.fonts.add(variant);variant.load().catch(()=>{});
  if(bold)return;
  bookSources.set(italic,'url("data:font/ttf;base64,'+data+'")');
  fontSignature='';applyDisplayFonts()
}
function applyDisplayFonts(){
  const f=cfg.fonts||defaults.fonts;
  if(!f||!mf.shadowRoot||fontSignature===JSON.stringify(f))return;
  fontSignature=JSON.stringify(f);
  for(const face of cssFaces)document.fonts.delete(face);
  cssFaces=[];
  const define=(key,range)=>{
    const role=f[key],family=role.family,it=role.italic;
    const names={'Times New Roman':['TimesNewRomanPSMT','TimesNewRomanPS-ItalicMT'],'Book Antiqua':['BookAntiqua','BookAntiqua-Italic'],Georgia:['Georgia','Georgia-Italic'],Arial:['ArialMT','Arial-ItalicMT'],Verdana:['Verdana','Verdana-Italic'],'Trebuchet MS':['TrebuchetMS','TrebuchetMS-Italic'],'Courier New':['CourierNewPSMT','CourierNewPS-ItalicMT']};
    if(!names[family])return;
    let src='local("'+names[family][Number(it)]+'")';
    if(family==='Book Antiqua'){
      if(bookSources.has(it))src=bookSources.get(it);
      else if(!bookRequests.has(it)){bookRequests.add(it);send('fontData',{italic:it})}
    }
    const face=new FontFace('Phys'+key,src,{unicodeRange:range});
    cssFaces.push(face);document.fonts.add(face);
    face.load().catch(()=>{})
  };
  define('velocity','U+0076');define('variable','U+0041-005A, U+0061-0075, U+0077-007A');define('number','U+0030-0039, U+002E');define('unit','U+0041-005A, U+0061-007A');
  const cn=({SimSun:'Songti SC',KaiTi:'Kaiti SC',FangSong:'STFangsong',SimHei:'Heiti SC'})[f.chinese.family];
  let sheet=mf.shadowRoot.getElementById('physStyles');
  if(!sheet){sheet=document.createElement('style');sheet.id='physStyles';mf.shadowRoot.append(sheet)}
  sheet.textContent='.ML__base .ML__mathit:not(.lcGreek){font-family:Physvelocity,Physvariable,"Times New Roman",serif!important;font-synthesis:none!important;font-style:normal!important}'+
    '.ML__base .ML__cmr{font-family:Physnumber,Physunit,"Times New Roman",serif!important;font-style:normal!important}'+
    '.ML__base .ML__text{font-family:Physnumber,Physunit,"'+f.chinese.family+'","'+cn+'","Times New Roman",serif!important;font-style:normal!important}';
}
$('defaultFonts').onclick=openFonts;$('cancelFonts').onclick=()=>closeFonts(false);$('applyFonts').onclick=()=>closeFonts(true);
$('switchPreview').onclick=()=>{showExample=!showExample;requestPreview()};
$('resetFonts').onclick=()=>{draft=JSON.parse(JSON.stringify(defaults.fonts));fontRows();requestPreview()};
const parts=['subscript','superscript'];
function allScripts(){
  const m=mf._mathfield.model,found=[];
  for(let i=1;i<=m.lastOffset;i++){
    const a=m.at(i);
    if(a.type==='subsup')found.push(a)
  }
  return found
}
function scriptAtCursor(){
  if(!mf._mathfield)return;
  let a=mf._mathfield.model.at(mf.position);
  while(a){
    if(parts.includes(a.parentBranch)&&a.parent?.type==='subsup')return [a.parent,a.parentBranch];
    if(a.type==='subsup')return [a,a.subscript?'subscript':'superscript'];
    a=a.parent
  }
}
function isLeftScript(a){return a.leftSibling?.body?.some(t=>t.value==='\u200b')}
function syncScript(){
  const active=scriptAtCursor();
  $('scriptTools').hidden=!active||!!plainMode;
  if(!active)return;
  const [a,part]=active,s=a.style.scriptFormat?.[part]||{};
  for(const opt of $('scriptPart').options)opt.disabled=!a[opt.value];
  $('scriptPart').value=part;
  $('scriptPt').value=s.pt||'';
  const align=s.align||(isLeftScript(a)?'right':'left');
  for(const b of $('scriptTools').querySelectorAll('[data-align]'))b.setAttribute('aria-pressed',b.dataset.align===align)
}
function paintScripts(){
  if(!mf._mathfield||!cfg)return;
  const root=mf.shadowRoot;
  for(const a of allScripts()){
    const left=isLeftScript(a);
    for(const part of parts){
      const id=a[part]?.[0]?.id;
      if(!id)continue;
      const row=root.querySelector('[data-atom-id="'+id+'"]')?.closest('.ML__vlist > span');
      if(!row||!row.closest('.ML__msubsup'))continue;
      const content=row.lastElementChild,s=a.style.scriptFormat?.[part];
      if(!content.dataset.normalSize)content.dataset.normalSize=content.style.fontSize||'70%';
      row.style.textAlign=s?.align||(left?'right':'left');
      content.style.fontSize=s?.pt?(100*s.pt/cfg.size)+'%':content.dataset.normalSize
    }
  }
}
function setScript(change){
  const active=scriptAtCursor();if(!active)return;
  const [atom,part]=active,format={...atom.style.scriptFormat};
  const style=change?{...format[part],...change}:{};
  if(style.pt||style.align)format[part]=style;else delete format[part];
  atom.style={...atom.style,scriptFormat:format};atom.isDirty=true;
  mf._mathfield.snapshot();mf.focus();syncScript();paintScripts()
}
$('scriptPt').add(new Option('自动字号',''));
for(let i=4;i<=24;i++)$('scriptPt').add(new Option(i+' 磅',i));
$('scriptPt').onchange=()=>setScript({pt:Number($('scriptPt').value)});
$('scriptPart').onchange=()=>{
  const a=scriptAtCursor()?.[0],branch=a?.[$('scriptPart').value];
  if(!branch)return;
  mf.focus();mf.position=mf._mathfield.model.offsetOf(branch.at(-1));syncScript()
};
for(const b of $('scriptTools').querySelectorAll('button')){
  if(b.dataset.align)b.innerHTML='<span></span>'.repeat(4);
  b.onmousedown=e=>e.preventDefault();
  b.onclick=()=>setScript(b.dataset.align?{align:b.dataset.align}:null)
}
new MutationObserver(paintScripts).observe(mf.shadowRoot,{childList:true,subtree:true});
send('ready');
