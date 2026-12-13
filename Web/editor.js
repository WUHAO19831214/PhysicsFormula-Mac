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
  root:['平方根','选中内容可直接套入根号','\\sqrt{#0}','√<span class="box">□</span>'],
  nroot:['任意次根','填写根指数与被开方数','\\sqrt[#?]{#?}','<sup>n</sup>√<span class="box">□</span>'],
  parens:['圆括号','随内容伸缩','\\left(#0\\right)','( <span class="box">□</span> )'],
  square:['方括号','随内容伸缩','\\left[#0\\right]','[ <span class="box">□</span> ]'],
  brace:['大括号','随内容伸缩','\\left\\{#0\\right\\}','{ <span class="box">□</span> }'],
  absolute:['绝对值','随内容伸缩','\\left|#0\\right|','| <span class="box">□</span> |'],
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
  $('status').textContent=text || (prefix?'再按一个字母，Esc 取消':cfg.format==='mt'?'MathType 对象 · Tab 切换槽位':'Word 可编辑公式 · Tab 切换槽位');
  if(text)timer=setTimeout(()=>notify(),4500);
}
function refresh() {
  syncInput();
  $('hint').hidden=!!mf.value||composing;
  $('mode').textContent=prefix?'希腊字母 · 等待按键':mf.mode==='latex'?'命令输入':mf.mode==='text'?'正体文字':'数学';
}
function render() {
  document.querySelectorAll('[data-format]').forEach(b=>b.classList.toggle('active',b.dataset.format===cfg.format));
  $('size').value=cfg.size;
  $('action').textContent=canPaste&&cfg.autoPaste?'插入 Word':cfg.hideAfterCopy?'复制并隐藏':'复制公式';
  $('submit').title=cfg.hideAfterCopy?'完成后隐藏窗口':'完成后保持窗口打开';
  $('submit').querySelector('kbd').textContent=shortcut('submit');
  Array.from($('groups').children).forEach((b,i)=>b.classList.toggle('active',i===current));
  $('symbols').replaceChildren();
  for (const id of groups[current].items) {
    const b=document.createElement('button'), d=defs[id];
    if(d){ b.innerHTML=d[3];b.className='special';b.title=d[0]+(shortcut(id)?'   '+shortcut(id):'');}
    else {b.textContent=id;b.title=id}
    b.setAttribute('aria-label',b.title);
    b.onmousedown=e=>e.preventDefault();
    b.onclick=()=>action(id);$('symbols').append(b)
  }
  refresh(); notify();
}
function configure(data) {
  cfg=data.config;defaults=data.defaults;families=data.families;applyDisplayFonts();groups=data.groups;canPaste=data.canPaste;
  $('groups').replaceChildren();
  groups.forEach((group,i)=>{const b=document.createElement('button');b.textContent=group.name;
    b.onmousedown=e=>e.preventDefault();b.onclick=()=>{current=i;render();mf.focus()};$('groups').append(b)});
  $('size').replaceChildren();
  for(let i=8;i<=24;i++) $('size').add(new Option(i+' 磅',String(i)));
  render();present(false,canPaste);
}
function save(){send('save',{config:cfg});render()}
function present(settings,ready) {
  canPaste=ready;busy=false;render();
  if(settings){openPrefs();return}
  if(!$('prefs').hidden||!$('fontPanel').hidden)return;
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
function action(id){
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
function xml() {
  if(!mf.value.trim())throw Error('请先输入公式');
  if(mf.value.includes('\\placeholder')||mf.mode==='latex'||mf.value.includes('\\right?'))throw Error('请填完整槽位和括号后再复制');
  const m=mf.getValue('math-ml').replaceAll('&ne;','≠');
  if(!m||/merror|<m[^<>]*>\?<\/|>\?</.test(m))throw Error('公式含未完成的结构');
  return '<math xmlns="http://www.w3.org/1998/Math/MathML">'+m+'</math>';
}
function submit(){
  if(busy||composing)return;
  if(plainMode){enterPlain();return}
  try {const math=xml();busy=true;send('export',{xml:math,latex:mf.value})}
  catch(e){notify(e.message,true);mf.focus()}
}
function result(ok,msg,hidden=false) {
  busy=false;lastSubmitted=ok&&hidden;
  if(msg)notify(msg,!ok);
  if(!hidden&&!plainMode&&$('prefs').hidden&&$('fontPanel').hidden)mf.focus()
}
function pasteTarget(ready){canPaste=ready;render()}
function dragging(active){$('dropHint').hidden=!active}
function loadEquation(value,source='MathType') {
  if(!value||composing||plainMode||!$('prefs').hidden||!$('fontPanel').hidden)return;
  prefix=false;lastSubmitted=false;
  mf.focus();
  mf.executeCommand('selectAll');
  mf.insert(value,{format:'latex',mode:'math',insertionMode:'replaceSelection',selectionMode:'after',focus:true,scrollIntoView:true});
  mf.position=mf.lastOffset;refresh();notify('已读入 '+source+' 公式 · ⌘Z 可撤销')
}
function escapeUI() {
  if(!$('fontPanel').hidden){closeFonts(false);return}
  if(recorder){recorder='';settingsRows();return}
  if(!$('prefs').hidden){closePrefs();return}
  if(prefix){prefix=false;refresh();notify();return}
  if(plainMode){cancelPlain();return}
  send('hide')
}
const switches=['enabled','hotkey','autoPaste','hideAfterCopy'];
function openPrefs(){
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
$('settings').onclick=openPrefs;$('done').onclick=closePrefs;
$('confirm').onclick=enterPlain;$('cancel').onclick=cancelPlain;
$('reset').onclick=()=>{cfg.keys={...defaults.keys};cfg.disabled=[];cfg.enabled=true;cfg.hotkey=true;openPrefs();save()};
for(const id of switches)$(id).onchange=()=>{cfg[id]=$(id).checked;save()};
$('access').onclick=()=>send('access');
for(const ev of ['input','change','selection-change','mode-change','mount'])mf.addEventListener(ev,refresh);
document.addEventListener('contextmenu',e=>e.preventDefault());
$('mathArea').addEventListener('mousedown',e=>{if(e.target===$('mathArea')){e.preventDefault();mf.focus()}});
window.editor={configure,dragging,pasteTarget,openFonts,renderFontPreview,bookFont,step,navigate,typeLetter,action,present,result,loadEquation,configResult,capture,escapeUI,notify,openPrefs};

let families,draft,showExample=true;
const fontNames={SimSun:'宋体',KaiTi:'楷体',SimHei:'黑体',FangSong:'仿宋'};
const roleNames={variable:['物理量字母','F、m、a、V'],velocity:['速度 v','仅小写变量 v'],chinese:['中文','合、浮、甲、滑'],number:['数字','9.8、上下标数字'],unit:['正体文字','单位、缩写、微分号']};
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
  svg.setAttribute('viewBox',box.view);svg.style.width=box.width*32+'px';svg.style.height=box.height*32+'px';
  for(const d of box.paths){
    const path=document.createElementNS('http://www.w3.org/2000/svg','path');path.setAttribute('d',d);svg.append(path)
  }
  $('fontHint').textContent=(actual?'当前公式':'样例')+'按 MathType 输出字形预览。设置对当前及以后输入的公式生效。'
}
function openFonts(){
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
function bookFont(italic,data){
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
$('fonts').onclick=openFonts;$('cancelFonts').onclick=()=>closeFonts(false);$('applyFonts').onclick=()=>closeFonts(true);
$('switchPreview').onclick=()=>{showExample=!showExample;requestPreview()};
$('resetFonts').onclick=()=>{draft=JSON.parse(JSON.stringify(defaults.fonts));fontRows();requestPreview()};
send('ready');
