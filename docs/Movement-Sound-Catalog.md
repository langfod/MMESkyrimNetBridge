# Movement sound catalog

The catalog is `assets/sounds/Movement Loops/catalog.json`. It is the source of
stable sound IDs, menu labels, WAV paths and reserved Skyrim sound record IDs.
Runtime data is generated at `SKSE/Plugins/MMEExtensions/MovementSounds.json`.
The DLL loads it once after game data is available; movement performs no catalog I/O.

## Add a family

1. Prepare three seamless, non-silent, unclipped mono 44.1 kHz PCM16 WAV loops.
   Four seconds is recommended; the supported duration is up to 60 seconds.
2. Copy `tools/templates/movement-sound-family.json`, choose a unique key/label,
   and enter the three filenames. Keep the WAVs in an input folder.
   Optional `pitchVariance` is 0–100%; omit it to inherit the old template.
3. Run `python tools/add_movement_sound_family.py family.json --audio-dir INPUT`.
4. Run the ordinary native-enabled project package build. For later catalog-only
   additions the existing catalog-v2 DLL can be reused: no gameplay-code edits or
   native recompilation are necessary. New sound records and runtime data must ship.
   Restart the game to load an updated catalog; live registry reloading is deliberately excluded.

The builder assigns unused compact FormIDs and retains them in the author catalog.
Commit the resulting catalog assignments with the WAVs. Never renumber an existing
sound ID or change a stable key to reuse an identity. Mark an entry `retired: true`
instead of deleting it; its ID/forms remain reserved and it leaves the menu. New
labels can fall back to English until translations are added to the manual tables.
The catalog supports 127 sounds plus Off (SkyUI/Papyrus array bound).

Menu order can change without changing saved IDs. Missing saved sounds remain saved,
show Unavailable sound, and safely fail playback with a deduplicated alarm. Existing
custom selections and volumes are preserved; they override new default families.
Choice 0 remains Off. Never use None or blank display captions: SkyUI terminates the
menu at those captions. The helper preserves existing files instead of overwriting.

## Current fullness and movement defaults

| Fullness | Walk/sneak | Run | Sprint |
|---|---|---|---|
| Below threshold (default 50%) | Slow flops | Fast flops | Faster flops |
| Threshold to below full | Slow slaps | Fast slaps | Faster slaps |
| Full or overflowing | Slow plops | Plops | Faster plops |

Full capacity is checked first. The legacy threshold setting key is retained for
save compatibility but its MCM label is Slap Fullness Threshold. Route IDs 0..5 keep
their low/mid/pace meaning; full walk/run/sprint append 6/7/8. Sound IDs 1..6 retain
all previous sound identities; the moan family retains 7/8/9; Plops append 10/11/12. Volume, sneak and NPC
multipliers, master controls, scene guards and stationary cleanup remain shared.
No narration/fullness notification thresholds or MME maid arrays are changed.

## API and diagnostics

Movement catalog API v2 on MMEExtensionsNative:
- GetMovementAudioAPIVersion(): capability handshake.
- GetMovementSoundIDs()/GetMovementSoundNames(): parallel presentation arrays, Off first.
- GetMovementSoundName(id)/GetMovementSoundForm(id): stable-ID lookup.

The native configuration call accepts old six-route arrays or new nine-route arrays.
Install the updated DLL/scripts/runtime catalog/plugin together for the full tier.
Malformed catalogs fall back to the original six records with a startup error.
Missing records never get substituted for a different saved sound.
Master-gated catalog/route footprints show stable IDs and gains; playback failures
use existing deduplicated native/Papyrus alarms. There is no new polling loop.

The retained moan/slap family's three four-second loops were prepared from the accepted original, half-speed
and 25%-faster WAVs, downmixed/resampled with crossfaded seams and a shared gain.
The failed bubble-removal preview was not used. Objective format, duration, peak and
routing checks do not replace a listening/game test.

## Plop family defaults

- Full-capacity walk/sneak: 2x pitch-preserved 2–14 second source clip.
- Full-capacity run: 4x pitch-preserved 2–14 second source clip.
- Full-capacity sprint: 15–17 second source clip.
- Prepared as mono 44.1 kHz PCM16, with 20 ms tail/head crossfades.
- Catalog `pitchVariance: 0` disables the template's random pitch variation for these loops only. New families may set this optional percentage.
- Existing choices, including moan slaps, Off and route volumes, stay saved.
- Reset a full-capacity sound row to select its new default; no forced migration.
- Existing master diagnostics/alarms and movement owner apply. No new script,
  native rebuild, actor scan or polling loop.
