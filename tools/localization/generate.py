"""Build checked-in language data. No network access; identifiers remain English."""
from common import *
from inventory import catalog
import hashlib

BASE=ROOT/'SKSE/Plugins/StorageUtilData/MMEAlerts'
LANGUAGES={'ru':'russian','zh-CN':'chinese','ko':'korean'}
def write(path,obj):
 path.parent.mkdir(parents=True,exist_ok=True)
 path.write_text(json.dumps(obj,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

def generate(language,folder):
 OUT=ROOT/'fomod/choices'/folder
 tr=json.loads((ROOT/f'tools/localization/strings/{language}.json').read_text(encoding='utf-8'))
 tr.update(json.loads((ROOT/f'tools/localization/manual_{language}.json').read_text(encoding='utf-8')))
 # Explicit fallback preserves the existing English behavior without replacing translations.
 for english in json.loads((ROOT/'tools/localization/english-fallbacks.json').read_text(encoding='utf-8'))['strings']:
  tr.setdefault(english,english)
 # Future catalog packs may supply English labels until a translation is authored.
 for entry in json.loads((ROOT/'assets/sounds/Movement Loops/catalog.json').read_text(encoding='utf-8'))['sounds']:
  tr.setdefault(entry['label'],entry['label'])
 loc='SKSE/Plugins/StorageUtilData/MMEAlerts/Localization'
 write(ROOT/loc/'Active.json',dict(schemaVersion=1,language='en'))
 write(OUT/'core'/loc/'Active.json',dict(schemaVersion=1,language=language))
 write(OUT/'core'/loc/(language+'.json'),dict(schemaVersion=1,strings=tr))
 cat=catalog();defaults={};documents={}
 for id,meta in cat.items():
  value=translated_json(meta['default'],tr);defaults[id]=value
  if meta['default'] is None:continue
  file=meta['file']
  if file not in documents:documents[file]=json.loads((BASE/file).read_text(encoding='utf-8-sig'))
  node=documents[file]
  # Optional tier entries may be absent and inherit their parent normally.
  if meta.get('optionalTier'):continue
  for key in meta['path'][:-1]:node=node[key]
  node[meta['path'][-1]]=value
 for file,document in documents.items():write(OUT/'core'/'SKSE/Plugins/StorageUtilData/MMEAlerts'/file,document)
 write(OUT/'core'/loc/(language+'.catalog.json'),defaults)
 plugins=[('MMEAlert.esp','core'),('MME Extensions - Patron Encounters.esp','core'),('fomod/choices/maid-roster-ui/MME Extensions - Maid Roster.esp','roster'),('fomod/choices/milk-leaks/MME Extensions - Milk Leaks.esp','leaks'),('fomod/choices/elsie-compatibility/MME Extensions - Elsie LaVache Fix.esp','elsie')]
 for path,group in plugins:
  p=ROOT/path;out=OUT/group/p.name;out.parent.mkdir(parents=True,exist_ok=True);out.write_bytes(translate_plugin(p.read_bytes(),tr))
 view=Path('Magelight/mmeextensions/views/roster')
 # The observer changes display nodes only, never form values, actor names or edited text.
 runtime=(ROOT/'tools/localization/locale-runtime.js').read_text(encoding='utf-8')
 p=OUT/'roster'/view/'locale.js';p.parent.mkdir(parents=True,exist_ok=True)
 p.write_text('window.MMELocale='+json.dumps(dict(language=language,strings=tr),ensure_ascii=False)+';\n'+runtime,encoding='utf-8')
 write(OUT/'BuildManifest.json',dict(language=language,runtimeValidated=False,machineAssisted=True,files={str(p.relative_to(OUT)).replace('\\','/'):hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(OUT.rglob('*')) if p.is_file() and p.name!='BuildManifest.json'}))
 print('Generated',language,'option:',len(tr),'translations;',len(documents),'data files;',len(plugins),'plugins')
def main():
 for language,folder in LANGUAGES.items():generate(language,folder)
if __name__=='__main__':main()
