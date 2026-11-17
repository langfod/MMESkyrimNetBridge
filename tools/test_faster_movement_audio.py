"""Verify 25% faster impact cadence and unchanged sample rate/hit pitch construction."""
import array,hashlib,json,wave,unittest
from pathlib import Path
from prepare_faster_movement_audio import interleave
ROOT=Path(__file__).resolve().parents[1]
class FasterAudio(unittest.TestCase):
 def test_exact_interleave_no_resampling_clipping_or_seam_jump(self):
  reference=json.loads((ROOT/'tools/faster-movement-audio-reference.json').read_text())
  for family,hits in [('slaps',10),('flops',8)]:
   source=ROOT/'assets/sounds/Movement Loops'/f'fast {family} loop.wav'
   output=source.with_name(f'faster {family} loop.wav')
   with wave.open(str(source)) as w:
    original=array.array('h',w.readframes(w.getnframes()));params=w.getparams()
   with wave.open(str(output)) as w:
    actual=array.array('h',w.readframes(w.getnframes()));self.assertEqual(w.getparams()[:3],params[:3]);self.assertEqual(w.getnframes(),round(params.nframes/1.25))
   expected,offset,gain=interleave(original,hits)
   self.assertEqual(actual,expected);self.assertEqual(gain,1.0)
   self.assertLess(max(map(abs,actual)),32767);self.assertEqual((actual[0],actual[-1]),(0,0))
   self.assertEqual(reference[output.name]['sha256'],hashlib.sha256(output.read_bytes()).hexdigest())
   # Count measured impacts, not just advertised file names/manifest values.
   def impacts(samples):
    hop=220;energy=[sum(x*x for x in samples[i:i+hop])/hop for i in range(0,len(samples),hop)]
    # Flops have a quiet secondary tail; use the same family threshold for both files.
    level=.12 if family=='flops' else .03
    active=[i for i,e in enumerate(energy) if e>max(energy)*level]
    return sum(i==0 or index-active[i-1]>12 for i,index in enumerate(active))
   self.assertEqual(impacts(original),hits)
   self.assertEqual(impacts(actual),hits)
   self.assertAlmostEqual(len(original)/len(actual),1.25,places=4)
if __name__=='__main__':unittest.main()
