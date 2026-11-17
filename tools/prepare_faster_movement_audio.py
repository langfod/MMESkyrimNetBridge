"""Increase Fast loop impact frequency by 25% without resampling or changing hit pitch.

Reposition unchanged impacts at 80% of their original intervals.
The four reference WAVs remain untouched. Outputs have 80% of the source loop duration.
"""
from pathlib import Path
import array,hashlib,json,wave
ROOT=Path(__file__).resolve().parents[1]

def interleave(samples,hits):
    # Keep each impact's samples intact; move impacts closer together.
    # Overlap decaying tails rather than speeding up the waveform/pitch.
    frames=round(len(samples)/1.25)
    combined=[0]*frames
    starts=[]
    for hit in range(hits):
        begin=round(hit*len(samples)/hits)
        end=round((hit+1)*len(samples)/hits)
        start=round(hit*frames/hits)
        starts.append(start)
        for index,value in enumerate(samples[begin:end]):
            combined[(start+index)%frames]+=value
    peak=max(map(abs,combined));gain=min(1.0,32000/peak) if peak else 1.0
    result=array.array('h',(round(v*gain) for v in combined))
    fade=min(220,len(result)//2)
    for i in range(fade):
        result[i]=round(result[i]*i/fade)
        result[-1-i]=round(result[-1-i]*i/fade)
    return result,starts,gain

def main():
    report={}
    for family,hits in [('slaps',10),('flops',8)]:
        source=ROOT/'assets/sounds/Movement Loops'/f'fast {family} loop.wav'
        target=source.with_name(f'faster {family} loop.wav')
        with wave.open(str(source),'rb') as f:
            params=f.getparams();assert params[:3]==(1,2,44100)
            data=array.array('h',f.readframes(f.getnframes()))
        result,offset,gain=interleave(data,hits)
        with wave.open(str(target),'wb') as f:f.setparams(params);f.writeframes(result.tobytes())
        report[target.name]={'sourceSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'sha256':hashlib.sha256(target.read_bytes()).hexdigest(),'impactStarts':offset,'outputGain':gain,'sourceHits':hits,'resultHits':hits,'cadenceMultiplier':1.25,'duration':len(result)/44100}
    (ROOT/'tools/faster-movement-audio-reference.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report,indent=2))

if __name__=='__main__':main()
