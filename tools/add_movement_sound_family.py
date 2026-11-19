"""Add three prepared PCM16/44.1k mono loop WAVs using one JSON template.
Usage: python tools/add_movement_sound_family.py family.json --audio-dir path/to/wavs
Then run the normal package builder. Never edits gameplay code or installs a mod.
"""
import argparse,json,shutil
from pathlib import Path
from movement_sound_catalog import SOURCE,load,validate

def add(doc,family):
    # Retired entries remain in the catalog: IDs and keys are never reused.
    nextid=max((e['id'] for e in doc['sounds']),default=0)+1
    key=family['key'];label=family['label']
    for offset,pace in enumerate(('slow','fast','faster')):
        suffix=''.join(x.title() for x in (pace+'_'+key).split('_'))
        doc['sounds'].append(dict(id=nextid+offset,key=pace+'_'+key,label=(('Slow ' if pace=='slow' else 'Faster ' if pace=='faster' else '')+label),file=family[pace],editorSuffix=suffix))
    if "pitchVariance" in family:
        for e in doc["sounds"][-3:]:e["pitchVariance"]=family["pitchVariance"]
    validate(doc)
    return doc

def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('template',type=Path);ap.add_argument('--audio-dir',type=Path,required=True);a=ap.parse_args()
    family=json.loads(a.template.read_text(encoding='utf-8'));doc=add(load(),family)
    # Validate incoming formats before copying or changing the author catalog.
    validate({'schemaVersion':1,'sounds':doc['sounds'][-3:]},a.audio_dir)
    for e in doc['sounds'][-3:]:
        dst=SOURCE.parent/e['file']
        if dst.exists():raise ValueError('Refusing to overwrite '+str(dst))
    for e in doc['sounds'][-3:]:shutil.copy2(a.audio_dir/e['file'],SOURCE.parent/e['file'])
    SOURCE.write_text(json.dumps(doc,indent=2)+'\n',encoding='utf-8');print('Added family. Run build-package.ps1; no gameplay code edits required.')
if __name__=='__main__':main()
