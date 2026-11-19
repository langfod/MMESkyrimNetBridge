"""Single authoring catalog -> stable sound records and runtime data; no game install."""
from pathlib import Path
import json,re,struct,wave,array
from prepare_movement_slap import records
ROOT=Path(__file__).resolve().parents[1]
SOURCE=ROOT/'assets/sounds/Movement Loops/catalog.json'
RUNTIME=ROOT/'SKSE/Plugins/MMEExtensions/MovementSounds.json'

def validate(doc,folder=None):
    if doc.get('schemaVersion')!=1:raise ValueError('Unsupported movement catalog schema')
    entries=doc.get('sounds',[])
    if not 1<=len(entries)<=127:raise ValueError('Catalog supports 1..127 sounds plus Off')
    ids=set();keys=set();forms=set()
    for e in entries:
        i=e.get('id');key=e.get('key','');label=e.get('label','');name=e.get('file','')
        if type(i)!=int or not 1<=i<=2147483647 or i in ids:raise ValueError('Duplicate/invalid stable sound ID')
        if not re.fullmatch(r'[a-z][a-z0-9_]*',key) or key in keys:raise ValueError('Duplicate/invalid stable key')
        if not label.strip() or label.strip().lower() in ('none','off'):raise ValueError('Reserved or empty SkyUI sound label')
        if not re.fullmatch(r'[A-Za-z][A-Za-z0-9_]*',e.get('editorSuffix','')):raise ValueError('Invalid stable EditorID suffix')
        if Path(name).name!=name or not name.lower().endswith('.wav') or '/' in name or '\\' in name:raise ValueError('WAV must be directly inside Movement Loops')
        if "pitchVariance" in e and (type(e["pitchVariance"])!=int or not 0<=e["pitchVariance"]<=100):raise ValueError("Invalid pitch variance percentage")
        ids.add(i);keys.add(key)
        for field in ('descriptor','marker'):
            if field in e:
                value=e[field]
                if not re.fullmatch(r'[0-9A-Fa-f]{6}',value) or int(value,16)==0 or value.lower() in forms:raise ValueError('Duplicate/invalid reserved FormID')
                forms.add(value.lower())
        if folder is not None and not e.get('retired',False):
            with wave.open(str(Path(folder)/name),'rb') as w:
                if (w.getnchannels(),w.getsampwidth(),w.getframerate(),w.getcomptype())!=(1,2,44100,'NONE'):raise ValueError('Movement WAV must be mono 44.1 kHz PCM16: '+name)
                if not 0<w.getnframes()/44100<=60:raise ValueError('Invalid loop duration: '+name)
                pcm=array.array('h',w.readframes(w.getnframes()))
                peak=max(map(abs,pcm),default=0)
                if peak==0 or peak>=32767:raise ValueError('Silent or clipped loop: '+name)
    return entries

def reserve(doc,data):
    """Allocate once from the owning plugin; retain assignments in the author catalog."""
    validate(doc)
    rr=list(records(data));template=next(r for r in rr if r[:4]==b'SOUN' and struct.unpack_from('<I',r,12)[0]&0xffffff==0x8C5)
    prefix=struct.unpack_from('<I',template,12)[0]&0xff000000
    used={struct.unpack_from('<I',r,12)[0]&0xffffff for r in rr if struct.unpack_from('<I',r,12)[0]&0xff000000==prefix}
    reserved={int(e[f],16) for e in doc['sounds'] for f in ('descriptor','marker') if f in e}
    nextid=max(used|reserved|{0x800})+1
    for e in doc['sounds']:
        for field in ('descriptor','marker'):
            if field not in e:
                while nextid in used or nextid in reserved:nextid+=1
                # MMEAlert is a light plugin. Never escape its compact FormID range.
                if nextid>0xFFF:raise ValueError('No free compact FormID for movement sound')
                e[field]=f'{nextid:06X}';reserved.add(nextid);nextid+=1
    validate(doc)
    return doc

def runtime(doc):
    validate(doc)
    return {'schemaVersion':1,'sounds':[{'id':e['id'],'key':e['key'],'label':e['label'],'plugin':'MMEAlert.esp','form':e['marker']} for e in doc['sounds'] if not e.get('retired',False)]}

def load():return json.loads(SOURCE.read_text(encoding='utf-8'))
def routes(doc):return [(int(e['descriptor'],16),int(e['marker'],16),e['editorSuffix'],e['file']) for e in doc['sounds']]
def main():
    doc=reserve(load(),(ROOT/'MMEAlert.esp').read_bytes());validate(doc,SOURCE.parent)
    SOURCE.write_text(json.dumps(doc,indent=2)+'\n',encoding='utf-8')
    RUNTIME.parent.mkdir(parents=True,exist_ok=True);RUNTIME.write_text(json.dumps(runtime(doc),indent=2)+'\n',encoding='utf-8')
    english=ROOT/'tools/localization/strings/en.json'
    labels=set(json.loads(english.read_text(encoding='utf-8')))
    labels.update(e['label'] for e in doc['sounds']);labels.add('Unavailable sound')
    english.write_text(json.dumps(sorted(labels),ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('Movement catalog:',len(doc['sounds']),'stable sounds; runtime catalog generated')
if __name__=='__main__':main()
