"""Validate the optional loose Voice 04 pack against the actual plugin routes."""
import argparse
from pathlib import Path

from prepare_movement_slap import ROOT, records, subrecords


def verify(plugin, data_directory=None):
    forms = {int.from_bytes(record[12:16], "little"): record
             for record in records(plugin.read_bytes())}
    markers = [record for form, record in forms.items() if form & 0xFFFFFF in range(0xE83, 0xE86)]
    assert len(markers) == 3
    for record in markers:
        tier_index = (int.from_bytes(record[12:16], "little") & 0xFFFFFF) - 0xE83
        tier = ("Mild", "Medium", "Hot")[tier_index]
        assert record[:4] == b"SOUN"
        marker = dict(subrecords(record[24:]))
        descriptor = forms[int.from_bytes(marker[b"SDSC"], "little")]
        assert descriptor[:4] == b"SNDR"
        paths = [value.rstrip(b"\0").decode() for tag, value in subrecords(descriptor[24:]) if tag == b"ANAM"]
        numbers = list(range(1, 16))
        if tier != "Hot":
            numbers.extend((30, 31))
        expected = [fr"fx\SexLab\VoiceSlot 04 (Female)\{tier} Sounds\{number:03}.wav" for number in numbers]
        assert paths == expected, tier
        if data_directory:
            for path in paths:
                wav = data_directory / "Sound" / path
                assert wav.read_bytes()[:4] == b"RIFF", wav


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--plugin", type=Path, default=ROOT / "MMEAlert.esp")
    parser.add_argument("--data-directory", type=Path)
    args = parser.parse_args()
    verify(args.plugin, args.data_directory)
    print("Voice 04 passed: three sound markers and 49 clip paths.")
