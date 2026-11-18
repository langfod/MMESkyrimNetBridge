"""Verify the completed archive carries the catalog-v2 inputs and exact prepared WAVs."""
import sys,json,zipfile,hashlib,struct
from pathlib import Path
from movement_sound_catalog import ROOT,load,runtime
from prepare_movement_slap import records,subrecords

def verify(path):
    with zipfile.ZipFile(path) as z:
        assert z.testzip() is None,'ZIP CRC failure'
        names={p.replace('\\','/'):p for p in z.namelist()}
        rt=json.loads(z.read(names['SKSE/Plugins/MMEExtensions/MovementSounds.json']))
        assert rt==runtime(load()),'Runtime catalog differs from source'
        plugin=z.read(names['MMEAlert.esp']);local={struct.unpack_from('<I',r,12)[0]&0xffffff:r for r in records(plugin)}
        for entry in load()['sounds']:
            if entry.get('retired',False):continue
            descriptor=local[int(entry['descriptor'],16)];marker=local[int(entry['marker'],16)]
            assert dict(subrecords(marker[24:]))[b'SDSC']==descriptor[12:16]
            relative=dict(subrecords(descriptor[24:]))[b'ANAM'].rstrip(b'\0').decode().replace('\\','/')
            source=ROOT/'assets/sounds/Movement Loops'/entry['file']
            assert hashlib.sha256(z.read(names['Sound/'+relative])).digest()==hashlib.sha256(source.read_bytes()).digest()
        for name in ('MMEMovementSounds','MMEAlertsMCM','MMEExtensionsNative'):
            assert z.read(names['Scripts/'+name+'.pex'])==(ROOT/'Scripts'/f'{name}.pex').read_bytes(),name
        dll=z.read(names['SKSE/Plugins/MMEExtensions.dll'])
        for api in ('GetMovementAudioAPIVersion','GetMovementSoundIDs','GetMovementSoundNames','GetMovementSoundForm'):
            assert api.encode() in dll,api
    print('PASS: movement catalog, native API, compiled consumers, record links, audio payloads and ZIP CRC')
if __name__=='__main__':verify(Path(sys.argv[1]))
