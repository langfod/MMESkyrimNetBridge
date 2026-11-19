# Movement sound catalog preflight

Status: baseline implemented; saved-setting migration bug remains (see Fixes-Preflight-2026-11-18.md); native build, Papyrus/optional variants, focused regressions and complete package validation passed. Not installed or game-tested. 2026-11-18.

## Behavior

| Fullness | Default family |
|---|---|
| Below the adjustable boundary (default 50%) | Flops |
| At the boundary to below full capacity | Slaps |
| Full capacity or above | Plops (walk 2x, run 4x, sprint 15–17s clip) |

Walking/sneaking uses Slow, normal running uses Fast, and sprinting uses Faster.
Use the unfiltered moan/slap WAVs prepared in E:/Video, including half-speed and
25%-faster variants. Prepare seamless game-format loops and review loudness.
Retain masters, NPC controls, sneak multiplier, per-route volume and scene guards.

## Scalable design

- One authoring catalog and family template: stable key, display label and three pace WAVs.
- Builder validates audio, reserves persistent sound/Form IDs, generates sound records,
  runtime catalog, localization inputs and package assets. Never renumber existing IDs.
- Native registry loads/resolves the catalog after game data is ready; no disk reads
  or form searches in the movement hot path. Reuse existing JSON infrastructure.
- Read-only lookup API supplies IDs, labels, counts and resolved sounds to scripts/MCM.
  Menu positions map to stable saved IDs rather than acting as saved identities.
- Separate sound catalog from fullness/pace routing. Expand six route selectors to nine;
  append the full-capacity routes without reinterpreting existing saved route keys.
- Preserve saved custom selections, mute values and volumes. Retire IDs without reuse;
  unavailable entries fall back safely without erasing the saved preference.
- Check script/native capability compatibility; retain old configuration support where safe.
- Future family additions: WAVs + template entry + record/package build; no manual
  gameplay-script edits or native DLL recompilation. SkyPatcher is not required.

## Ownership and regression controls

MMEMovementSounds owns settings/routing/cache; MMEMovementSoundPlayback and the player
controller retain eligibility ownership. Native movement playback owns the cached registry
and playback. The MCM owns menu presentation; the existing sound builder owns records/assets.

Master-gated footprints: catalog load, chosen stable ID, tier/pace transitions and cleanup.
Deduplicated alarms: invalid catalog/configuration, missing forms/assets and playback failure.
Build validation rejects duplicate IDs, collisions, missing WAVs, invalid formats and reserved
SkyUI labels. Use Off, never None or an empty menu label.

Verify 50%/100% boundaries, bad capacity, custom-setting persistence, menu reorder/removal,
adding a family without gameplay-code edits, all nine routes, clipping/loop seams, player/NPC
independence, stationary/menu/load cleanup and native compatibility. Rebuild and verify all
optional variants. No new save expected; runtime acceptance remains to be tested.

Before installation, resolve the actual winning DLL: the Dungeon Surprises test overlay
currently overrides Development. Preserve its newer trap functionality and coordinate with
its active tester. No README/AGENTS changes, installation or playtest authorized by this plan.

- Follow-up: Plops use stable IDs 10/11/12 as full-capacity defaults; moan/slap IDs 7/8/9 remain selectable. Saved choices and volumes are preserved. No new scripts/native logic; existing diagnostics apply.
