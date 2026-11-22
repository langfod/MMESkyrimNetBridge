"""Exercise the production converter with the failed tavern ID and uint64 boundaries."""
import unittest
from pathlib import Path
from types import SimpleNamespace

from test_tentacle_tiers import translate

source = (Path(__file__).resolve().parents[1] / "Source/Scripts/MMEShoutBreastfeedingBridge.psc").read_text()
namespace = {"StringUtil": SimpleNamespace(GetLength=len, Find=str.find, Substring=lambda s, i, length: s[i:i + length])}
# Papyrus integer division truncates. All operands here are nonnegative.
exec(translate("NarratorUUIDHex", "decimalID", source).replace(" / ", " // "), namespace)
convert = namespace["NarratorUUIDHex"]

class NarratorID(unittest.TestCase):
    def test_tavern_dispatch(self):
        self.assertEqual(convert("617976264374685724"), "8937E2365AD101C")
        self.assertIn("String narrator = NarratorUUIDHex(renderedID)", source)
        self.assertIn("SkyrimNetApi.DirectNarrationByUUID(fact, narrator)", source)

    def test_exact_through_uint64(self):
        for value in (1, 15, 16, 65535, 65536, 2**32, 2**53 + 1, 2**63, 2**64 - 1):
            self.assertEqual(convert(str(value)), format(value, "X"))

    def test_missing_invalid_and_overflow(self):
        for text in ("", "0", "invalid", "-1", str(2**64), "9" * 21):
            self.assertEqual(convert(text), "")

if __name__ == "__main__":
    unittest.main()
