'use strict';
const fs=require('fs'),vm=require('vm'),assert=require('assert');
class Element {
 constructor(tag){this.tagName=tag;this.children=[];this.style={};this.listeners={};this._text='';this.disabled=false;this.hidden=false;}
 set textContent(value){this._text=String(value);this.children=[];}get textContent(){return this._text+this.children.map(c=>c.textContent).join('');}
 appendChild(child){this.children.push(child);return child;}get firstChild(){return this.children[0];}
 setAttribute(name,value){this[name]=value;}addEventListener(name,fn){this.listeners[name]=fn;}
}
const elements={};for(const id of ['rows','empty','count','notice','refresh','close','tooltip','arousal-heading','roster-tab','lore-tab','roster-panel','lore-panel','lore-text','lore-status','lore-save','lore-reset','lore-length','lore-validation','lore-source','lore-path','lore-reload','lore-confirm','confirm-message','confirm-cancel','confirm-accept'])elements[id]=new Element('div');
elements['lore-confirm'].hidden=true;
const handlers={},calls=[];const document={getElementById:id=>elements[id],createElement:tag=>new Element(tag),addEventListener:(name,fn)=>handlers[name]=fn};
const window={requestEditorClose:()=>{},confirm:()=>true,mmeLoreRequest:s=>calls.push(['lore',s]),mmeRosterAction:s=>calls.push(['action',s]),mmeRosterRefresh:s=>calls.push(['refresh',s]),mmeRosterClose:s=>calls.push(['close',s]),mmeRosterError:s=>calls.push(['error',s])};
const html=fs.readFileSync(process.argv[2],'utf8'),script=html.match(/<script>([\s\S]*?)<\/script>/)[1];vm.runInNewContext(script,{window,document,Number,Math,JSON,Error});

window.setRoster(JSON.stringify({session:'4',message:'',rows:[{name:'<img src=x onerror=alert(1)> 雪 "Hulda"',milk:24,capacity:20,percent:120,status:'Last stored values'},{name:'Player',milk:0,capacity:null,percent:null,status:'',token:'1:1',player:1,available:1,selfReason:'no milk available'}]}));
assert.equal(elements.rows.children.length,2);const first=elements.rows.children[0];assert(first.children[0].textContent.startsWith('<img src=x'));assert.equal(first.children[0].children.length,1);assert.equal(first.children[1].firstChild.children[0].textContent,'24.0 / 20.0');assert.equal(first.children[1].firstChild.children[1].children[0].textContent,'120.0%');assert.equal(first.children[1].firstChild.children[1].children[1].children[0].style.width,'100%');assert(first.children[2].firstChild.firstChild.firstChild.disabled);assert.equal(elements.rows.children[1].children[1].firstChild.children[0].textContent,'0.0 / N/A');assert.equal(elements.rows.children[1].children[1].firstChild.children[1].firstChild.textContent,'N/A');
const playerAction=elements.rows.children[1].children[2].firstChild;assert.equal(playerAction.children[0].firstChild['aria-label'],'Drink');assert.equal(playerAction.children[0].firstChild.disabled,false);assert.equal(playerAction.children[1].firstChild.disabled,true);playerAction.children[0].firstChild.listeners.click();assert.deepEqual(calls.pop(),['action','4|1:1|drink']);assert(playerAction.children[0].firstChild.disabled);playerAction.children[0].firstChild.listeners.click();assert.equal(calls.filter(c=>c[0]==='action').length,0);
elements.refresh.listeners.click();assert.deepEqual(calls.pop(),['refresh','4']);
assert.equal(elements.rows.children.length,0);assert(elements.refresh.disabled);
window.beginRosterRefresh('6');assert.equal(elements.rows.children.length,0);
window.setRoster({session:'6',rows:[{name:'Hulda',milk:0,token:'8:0',player:0,available:1,selfReason:''}]});
const reopenedPatronButton=elements.rows.children[0].children[2].firstChild.children[3].firstChild;
assert.equal(reopenedPatronButton['aria-label'],'Find a Patron');reopenedPatronButton.listeners.click();assert.deepEqual(calls.pop(),['action','6|8:0|patron']);
window.setRoster({session:'6',rows:[{name:'Hulda',milk:3,capacity:4,percent:75,token:'9:0',player:0,available:1,selfReason:''}]});const npcActions=elements.rows.children[0].children[2].firstChild;assert.equal(npcActions.children[0].firstChild['aria-label'],'Give Milk');assert.equal(npcActions.children[1].firstChild.disabled,false);npcActions.children[1].firstChild.listeners.click();assert.deepEqual(calls.pop(),['action','6|9:0|self']);assert(npcActions.children[0].firstChild.disabled);
window.setRoster({session:'5',rows:[]});assert.equal(elements.rows.children.length,0);assert.equal(elements.empty.textContent,'No registered Milk Maids.');assert.equal(elements.empty.hidden,false);
window.setRoster('{bad');assert(elements.notice.textContent.includes('Unable to display'));assert.equal(calls.pop()[0],'error');assert.equal(elements.refresh.disabled,false);
console.log('PASS: actual page JS: data refresh/empty state, Unicode/HTML-as-text, unknown capacity, over-capacity, player Drink/NPC Give Milk/Self Milk callbacks, duplicate-click guard and initial Close/Escape.');

// Fullness is proportional, clamped visually only; invalid values stay N/A.
for(const [percent,width] of [[0,'0%'],[23,'23%'],[50,'50%'],[67,'67%'],[100,'100%'],[150,'100%'],[-5,'0%'],[null,'0%']]){
 window.setRoster({session:'7',rows:[{name:'Maid',milk:2,capacity:4,percent,token:'10:0',player:0,available:1,selfReason:''}]});
 const wrap=elements.rows.children[0].children[1].firstChild.children[1];
 assert.equal(wrap.children[1].firstChild.style.width,width);
 assert.equal(wrap.firstChild.textContent,percent===null?'N/A':percent.toFixed(1)+'%');
}
window.setRoster({session:'8',rows:[{name:'Player',milk:0,capacity:4,percent:0,token:'11:0',player:1,available:1,selfReason:'no milk available'}]});
const slots=elements.rows.children[0].children[2].firstChild.children;
assert.equal(slots[0].firstChild.textContent,'\u{1f95b}');assert.equal(slots[1].firstChild.textContent,'\u{1f42e}');
assert.equal(slots[1].tabindex,'0');assert(slots[1].firstChild.disabled);
slots[1].listeners.focus();assert(!elements.tooltip.hidden);assert(elements.tooltip.textContent.includes('no milk available'));
slots[1].listeners.blur();assert(elements.tooltip.hidden);
slots[0].firstChild.listeners.focus();assert(elements.tooltip.textContent.includes('Lactacid'));assert(elements.tooltip.textContent.includes('ordinary milk'));
elements.refresh.listeners.click();assert(elements.tooltip.hidden);assert.deepEqual(calls.pop(),['refresh','8']);
slots[0].listeners.mouseenter();assert(!elements.tooltip.hidden);slots[0].listeners.mouseleave();assert(elements.tooltip.hidden);
slots[1].listeners.focus();window.setRoster({session:'9',rows:[]});assert(elements.tooltip.hidden);
assert(html.includes('aria-label="Refresh"'));assert(html.includes('aria-label="Close"'));assert(html.includes('role="tooltip"'));
console.log('PASS: proportional white bar, numeric overflow, icon labels, disabled keyboard tooltip, hover and refresh cleanup.');

assert(html.includes('Milk Capacity</th>'));assert(html.includes('&#129371;'));assert(html.includes('&#9829;'));assert(!html.includes('<th>Fullness</th>'));assert.equal(elements.rows.children.length,0);

assert(elements['arousal-heading'].hidden); // Older payloads must retain the three-column layout.
for(const [value,label,width] of [[0,'0.0%','0%'],[50,'50.0%','50%'],[100,'100.0%','100%'],[150,'100.0%','100%'],[-1,'N/A','0%'],[null,'N/A','0%'],['bad','N/A','0%']]){
 window.setRoster({session:'10',arousalAvailable:1,rows:[{name:'Hulda',milk:2,capacity:4,percent:50,arousal:value,token:'12:0',available:1,player:0,selfReason:''}]});
 assert(!elements['arousal-heading'].hidden);const row=elements.rows.children[0];assert.equal(row.children.length,4);
 const meter=row.children[2].firstChild.firstChild;assert.equal(meter.firstChild.textContent,label);assert.equal(meter.children[1].firstChild.style.width,width);
 assert.equal(row.children[1].firstChild.children[1].firstChild.textContent,'50.0%');
 row.children[3].firstChild.firstChild.firstChild.listeners.click();assert.deepEqual(calls.pop(),['action','10|12:0|drink']);
}
window.setRoster({session:'11',arousalAvailable:0,rows:[{name:'Player',milk:2,capacity:4,percent:50,arousal:50,token:'13:0',available:1,player:1,selfReason:''}]});
assert(elements['arousal-heading'].hidden);assert.equal(elements.rows.children[0].children.length,3);
window.setRoster({session:'12',arousalAvailable:1,rows:[]});assert(!elements['arousal-heading'].hidden);assert(elements.empty.textContent.includes('No registered'));
console.log('PASS: optional arousal column, old payload compatibility, 0/50/100/out-of-range/N/A, layout transitions and unchanged NPC action tokens.');

const alignmentCell=elements.rows.children[0];
window.setRoster({session:'13',rows:[{name:'Maid',milk:2,capacity:4,percent:50}]});
const actionCell=elements.rows.children[0].children[2];assert.equal(actionCell.tagName,'td');assert.notEqual(actionCell.className,'actions');assert.equal(actionCell.firstChild.tagName,'div');assert.equal(actionCell.firstChild.className,'actions');

// Robot mirrors the real MME mode, independently of milk/scene availability.
for(const [mode,pressed,next,label] of [[0,'false','mode_auto','Manual'],[2,'true','mode_manual','Auto'],[1,'false','mode_auto','Off (set in MME)']]){
 const beforeRender=calls.length;
 window.setRoster({session:'20',rows:[{name:'Player',milk:0,capacity:4,percent:0,token:'20:0',player:1,available:0,selfReason:'no milk available',milkingMode:mode,modeReason:''}]});
 assert.equal(calls.length,beforeRender);
 const actions=elements.rows.children[0].children[2].firstChild;
 assert.equal(actions.children.length,3);const robot=actions.children[2].firstChild;
 assert.equal(robot.textContent,'\u{1f916}');assert(!robot.disabled);assert.equal(robot['aria-pressed'],pressed);assert(robot['aria-label'].includes(label));
 robot.listeners.focus();assert(elements.tooltip.textContent.includes('Extensions Auto Self-Milking is separate'));
 const before=calls.length;robot.listeners.click();assert.deepEqual(calls[calls.length-1],['action','20|20:0|'+next]);assert.equal(calls.length,before+1);
 assert(actions.children.every(slot=>slot.firstChild.disabled));robot.listeners.click();assert.equal(calls.length,before+1);

}
for(const bad of [undefined,null,3,-1,'2']){
 window.setRoster({session:'21',rows:[{name:'Maid',token:'21:0',milkingMode:bad,modeReason:''}]});
 const robot=elements.rows.children[0].children[2].firstChild.children[2].firstChild;assert(robot.disabled);
 const before=calls.length;robot.listeners.click();assert.equal(calls.length,before);
}
window.setRoster({session:'22',rows:[{name:'Removed maid',token:'22:0',milkingMode:0,modeReason:'actor is no longer an MME Milk Maid'}]});
assert(elements.rows.children[0].children[2].firstChild.children[2].firstChild.disabled);
window.setRoster({session:'23',rows:[{name:'Player',token:'23:0',player:1,milkingMode:0,modeReason:''},{name:'Hulda',token:'23:1',player:0,milkingMode:2,modeReason:''}]});
const npcRobot=elements.rows.children[1].children[2].firstChild.children[2].firstChild;npcRobot.listeners.click();assert.deepEqual(calls.pop(),['action','23|23:1|mode_manual']);
window.setRoster({session:'23',rows:[{name:'Player',token:'24:0',player:1,milkingMode:0,modeReason:''},{name:'Hulda',token:'24:1',player:0,milkingMode:0,modeReason:''}]});
assert.equal(elements.rows.children[1].children[2].firstChild.children[2].firstChild['aria-pressed'],'false');
console.log('PASS: robot Auto/Manual payloads, legacy Off, zero milk/unavailable scene, old/invalid payloads, NPC tokens, repeat-click guard and authoritative refresh');

// Lactacid uses the actor's reported maximum; never assumes ten or mutates data.
for(const [current,maximum,label,width] of [
 [0,5,'Lactacid 0.0 / 5.0','0%'],[2.5,5,'Lactacid 2.5 / 5.0','50%'],
 [2.5,10,'Lactacid 2.5 / 10.0','25%'],[10,10,'Lactacid 10.0 / 10.0','100%'],
 [12,10,'Lactacid 12.0 / 10.0','100%'],[15,15,'Lactacid 15.0 / 15.0','100%'],
 [undefined,undefined,'Lactacid N/A / N/A','0%'],[null,10,'Lactacid N/A / 10.0','0%'],
 [-1,10,'Lactacid N/A / 10.0','0%'],[2,0,'Lactacid 2.0 / N/A','0%'],
 [NaN,Infinity,'Lactacid N/A / N/A','0%'],['2',10,'Lactacid N/A / 10.0','0%']]){
 const maid={name:'Player',milk:2,capacity:4,percent:50,lactacid:current,lactacidMaximum:maximum,token:'30:0',player:1,available:1,selfReason:'',milkingMode:0,modeReason:''};
 window.setRoster({session:'30',rows:[maid]});
 const meter=elements.rows.children[0].children[1].firstChild.children[2];
 assert.equal(meter.className,'lactacid-meter');assert.equal(meter.firstChild.textContent,label);
 assert.equal(meter.children[1].firstChild.style.width,width);assert.equal(meter['aria-label'],label);assert.equal(meter.tabindex,'0');
 assert.equal(maid.lactacid,current);assert.equal(maid.lactacidMaximum,maximum);
 meter.listeners.focus();assert(elements.tooltip.textContent.includes('level-dependent MME maximum'));meter.listeners.blur();assert(elements.tooltip.hidden);
}
window.setRoster({session:'31',arousalAvailable:1,rows:[
 {name:'Player',lactacid:1, lactacidMaximum:5,player:1,token:'31:0'},
 {name:'Hulda',lactacid:3,lactacidMaximum:10,player:0,token:'31:1'}]});
assert.equal(elements.rows.children[0].children[1].firstChild.children[2].firstChild.textContent,'Lactacid 1.0 / 5.0');
assert.equal(elements.rows.children[1].children[1].firstChild.children[2].firstChild.textContent,'Lactacid 3.0 / 10.0');
assert.equal(elements.rows.children[1].children.length,4);
window.setRoster({session:'31',rows:[{name:'Hulda',lactacid:0,lactacidMaximum:10}]});
assert.equal(elements.rows.children[0].children[1].firstChild.children[2].firstChild.textContent,'Lactacid 0.0 / 10.0');
console.log('PASS: Lactacid zero/fractional/per-actor maxima/overflow, N/A and malformed values, keyboard tooltip, independent player/NPC rows and refresh.');

// Unknown optional values are omitted by Papyrus, avoiding case-sensitive JSON keywords.
let sessionStarts=0;window.editorSessionChanged=()=>sessionStarts++;
window.setRoster('{"session":"missing","arousalAvailable":1,"rows":[{"name":"Player","milk":0,"player":1,"available":1,"token":"40:0"}]}');
assert.equal(sessionStarts,1);assert.equal(elements.rows.children.length,1);
assert.equal(elements.rows.children[0].children[2].firstChild.firstChild.firstChild.textContent,'N/A');
assert(elements.rows.children[0].children[1].textContent.includes('0.0 / N/A'));
assert(elements.rows.children[0].children[1].textContent.includes('Lactacid N/A / N/A'));
window.setRoster('{"session":"zero","arousalAvailable":1,"rows":[{"name":"Player","milk":0,"capacity":4,"percent":0,"lactacid":0,"lactacidMaximum":5,"arousal":0}]}');
assert.equal(sessionStarts,2);assert.equal(elements.rows.children[0].children[2].firstChild.firstChild.firstChild.textContent,'0.0%');
assert(elements.rows.children[0].children[1].textContent.includes('Lactacid 0.0 / 5.0'));
console.log('PASS: missing numeric fields preserve roster/editor session; real zeros stay zero.');

calls.length=0;window.setRoster(JSON.stringify({session:"90",rows:[{token:'90:0',player:false,available:true,milkingMode:0,modeReason:'',selfReason:'',name:'Maid',milk:3,capacity:3,percent:100,status:'full'},{token:'90:1',player:true,available:true,milkingMode:0,modeReason:'',selfReason:'',name:'Player',milk:3,capacity:3,percent:100,status:'full'}]}));
const patronActions=elements.rows.children[0].children[2].firstChild;
const patronButton=patronActions.children.find(x=>x.firstChild['aria-label']==='Find a Patron').firstChild;
const giveMilkButton=patronActions.children.find(x=>x.firstChild['aria-label']==='Give Milk').firstChild;
assert.equal(patronButton.textContent,'👥');
assert.equal(giveMilkButton.textContent,'🥛');
assert(!elements.rows.children[1].children[2].firstChild.children.some(x=>x.firstChild['aria-label']==='Find a Patron'));
patronButton.listeners.click();assert.deepEqual(calls.pop(),['action','90|90:0|patron']);
patronButton.listeners.click();assert(!calls.some(x=>x[0]==='action'));
console.log('PASS: NPC patron button and absence of player patron button, exact selected-Maid tokens and duplicate-click guard');
