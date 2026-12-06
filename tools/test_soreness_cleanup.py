"""Exercise the production soreness cleanup against separate stored and visible overlays."""
from pathlib import Path
from types import SimpleNamespace as Namespace
import re
import unittest

from test_tentacle_tiers import translate

ROOT = Path(__file__).resolve().parents[1]
SOURCE = (ROOT / 'Source/Scripts/MMENippleSoreness.psc').read_text()
TEXTURE = r'MMEExtensions\soreness.dds'
DEFAULT = r'actors\character\overlays\default.dds'
SLOT = 'Body [ovl1]'


class Cleanup(unittest.TestCase):
    def setUp(self):
        self.store = {SLOT: TEXTURE}
        self.visible = {SLOT: TEXTURE}
        self.memory = {'MME.Soreness.Slot': SLOT}
        self.fail = True
        def apply(*_):
            if not self.fail:
                self.visible.update(self.store)
        def remove(_, female, slot, key, index):
            if key == 9:
                self.store.pop(slot, None)
        ni = Namespace(GetNumBodyOverlays=lambda: 3, ApplyNodeOverrides=apply,
                       GetNodePropertyString=lambda _, first, slot, *args: self.visible.get(slot, ''),
                       GetNodeOverrideString=lambda _, female, slot, *args: self.store.get(slot, ''),
                       AddNodeOverrideFloat=lambda *args: None,
                       AddNodeOverrideString=lambda _, female, slot, key, index, value, persist: self.store.update({slot: value}),
                       RemoveNodeOverride=remove)
        self.maid = Namespace(Is3DLoaded=lambda: True, GetLeveledActorBase=lambda: Namespace(GetSex=lambda: 1))
        storage = Namespace(GetIntValue=lambda _, key, default: self.memory.get(key, default), GetStringValue=lambda _, key, default: self.memory.get(key, default),
                            UnsetFloatValue=lambda _, key: self.memory.pop(key, None), UnsetStringValue=lambda _, key: self.memory.pop(key, None))
        self.wait = lambda: None
        self.ns = dict(StringUtil=Namespace(Find=lambda s, part: s.find(part), Substring=lambda s, offset: s[offset:]), Utility=Namespace(Wait=lambda seconds: self.wait(), CreateIntArray=lambda count: [0]*count), NiOverride=ni, StorageUtil=storage, SKSE=Namespace(GetPluginVersion=lambda _: 1))
        source = re.sub(r'(?m)^(\s*)MMELog\.[^\n]+',r'\1pass', SOURCE)
        source = source.replace('"Body [ovl" + i', '"Body [ovl" + str(i)')
        source = source.replace(' + radius + ', ' + str(radius) + ')
        for name, args in [('RadiusTexture','radius'),('SorenessPath','path,texture'),('OwnsVisual','stored,live,texture'),('CleanupStillCurrent','startingRevision,currentRevision,loaded'),('ClearVisual','maid,female,texture'),('ReadCleanup','maid,female,texture,count,phase'),('ApplyVisual','maid,tier')]:
            exec(translate(name, args, source), self.ns)

    def test_live_overlay_requires_node_texture_and_opacity(self):
        alpha = 0.75
        has_node = False
        self.ns.update(NetImmerse=Namespace(HasNode=lambda *_: has_node), Math=Namespace(Abs=abs))
        self.ns['NiOverride'].GetNodePropertyFloat = lambda *_: alpha
        exec(translate('VisualMatches', 'maid,slot,texture,expectedAlpha', SOURCE), self.ns)
        matches = self.ns['VisualMatches']
        self.assertFalse(matches(self.maid, SLOT, TEXTURE, 0.75))
        has_node = True
        self.assertTrue(matches(self.maid, SLOT, TEXTURE, 0.75))
        alpha = 0.0
        self.assertFalse(matches(self.maid, SLOT, TEXTURE, 0.75))
        alpha = 0.75
        self.visible[SLOT] = DEFAULT
        self.assertFalse(matches(self.maid, SLOT, TEXTURE, 0.75))

    def test_readback_retries_if_live_skin_is_still_red(self):
        self.assertFalse(self.ns['ApplyVisual'](self.maid, 1))
        self.assertIn('MME.Soreness.Slot', self.memory)
        self.fail = False
        self.assertTrue(self.ns['ApplyVisual'](self.maid, 1))
        self.assertEqual(self.visible[SLOT], DEFAULT)
        self.assertFalse(self.memory)

    def test_previous_radius_clears_from_same_slot(self):
        self.fail = False
        self.store[SLOT] = self.visible[SLOT] = r'MMEExtensions\soreness25.dds'
        self.assertTrue(self.ns['ApplyVisual'](self.maid, 1))
        self.assertEqual(self.visible[SLOT], DEFAULT)

    def test_reclaimed_slot_is_left_alone(self):
        self.store[SLOT] = self.visible[SLOT] = 'other.dds'
        self.assertTrue(self.ns['ApplyVisual'](self.maid, 1))
        self.assertEqual(self.store[SLOT], 'other.dds')
        self.assertEqual(self.visible[SLOT], 'other.dds')

    def test_cleans_both_owned_slots_in_one_pass(self):
        self.fail = False
        second = 'Body [ovl0]'
        foreign = 'Body [ovl2]'
        self.store.update({second: TEXTURE, foreign: 'other.dds'})
        self.visible.update(self.store)
        self.assertTrue(self.ns['ApplyVisual'](self.maid, 1))
        self.assertEqual([self.visible[key] for key in (SLOT, second, foreign)], [DEFAULT, DEFAULT, 'other.dds'])

    def test_delayed_material_update(self):
        self.wait = lambda: self.visible.update({SLOT: DEFAULT})
        self.assertTrue(self.ns['ApplyVisual'](self.maid, 1))

    def test_foreign_replacement_during_wait(self):
        def reclaim():
            self.store[SLOT] = self.visible[SLOT] = 'other.dds'
        self.wait = reclaim
        self.assertTrue(self.ns['ApplyVisual'](self.maid, 1))
        self.assertEqual(self.visible[SLOT], 'other.dds')
        self.assertEqual(self.store[SLOT], 'other.dds')

    def test_new_milking_cancels_delayed_cleanup(self):
        def completed():
            self.memory['MME.Soreness.Revision'] = 1
            self.store[SLOT] = self.visible[SLOT] = TEXTURE
        self.wait = completed
        self.assertFalse(self.ns['ApplyVisual'](self.maid, 1))
        self.assertEqual(self.store[SLOT], TEXTURE)
        self.assertEqual(self.memory['MME.Soreness.Slot'], SLOT)

    def test_old_save_with_only_live_texture(self):
        self.store.clear()
        self.memory.clear()
        self.fail = False
        self.assertTrue(self.ns['ApplyVisual'](self.maid, 1))
        self.assertEqual(self.visible[SLOT], DEFAULT)


if __name__ == '__main__':
    unittest.main()
