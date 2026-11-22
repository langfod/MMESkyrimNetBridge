# Milk fullness status API and optional idles

API version 22 adds read-only cached status. Original MME owns milk quantities,
capacity, levels and Maid registration. This feature never changes them.

`MMEExtensionsAPI.GetMilkFullnessState(actor)` returns:

| Value | State | Meaning |
|---|---|---|
| -1 | Unknown | Missing, invalid, removed or expired snapshot |
| 0 | Empty | Zero milk |
| 1 | BelowHalf | Greater than zero and below 50% |
| 2 | Half | Exactly 50% |
| 3 | AboveHalf | Greater than 50% and below 100% |
| 4 | Full | 100% or more |

Other public functions: `GetMilkFullnessPercent(actor)`,
`IsMilkFullnessStateValid(actor)`, `GetMilkFullnessAgeSeconds(actor)`, and
`GetMilkFullnessSnapshot(actor)`. Unknown numeric results are -1. Percentages are
not capped at 100. Snapshot JSON returns schemaVersion, valid, state, current,
maximum, percent and ageSeconds together under one cache read. Separate getters
can straddle a refresh; use the snapshot when consistency matters.

`MMEExtensions_MilkFullnessChanged` is a typed ModEvent carrying Actor, previous
Int state, new Int state and Float percentage, emitted on observed state changes.
Expiry is checked lazily by readers and does not emit an event from an animation
thread. Freshness is sample age, not a guarantee of real-time milk updates.

The existing capacity scan (default 15 seconds), production completion and milking
completion refresh the cache. No new polling timer is installed. Disabling
capacity polling does not disable other existing scans, but this tracker only
piggybacks capacity/reaction scans and explicit refresh paths. Entries expire
after twice the configured interval plus five seconds (35 seconds by default).
Long menus can expire snapshots; normal refreshes restore them. Cache is cleared
on load/new game or Extensions disable; it is not serialized. OAR and animations
are not required for the API. API consumers cannot publish snapshots through the
public wrapper API.

## Optional FOMOD: Milk Fullness Idles

Requires separately installed OAR 3.2.1 or newer. Modesty, its ESP, Detection, KID,
SPID, SexLab and OStim are not requirements of this addon. The existing native
plugin optionally registers `MMEFullMilkIdle` and `MMEAboveHalfMilkIdle` at
SKSE PostLoad. Animation evaluation reads copied scalar state without VM calls,
file reads, logging, scanning or milk calculations.

Four selected assets replace only female/mt_idle.hkx and sneakmtidle.hkx:
standing/sneaking, each normal or shield-equipped. All use adult female, sheathed,
noncombat/non-scene guards and validated free-arm eligibility. Shield-equipped
means OAR left-hand equipment type 11, including a sheathed shield; custom IED
shield placement and enlarged bodies need visual acceptance. No walking, running,
crafting, sitting, blocking or bottomless clips are included. They may apply while
clothed: this is fullness behavior, not exposure behavior.

Exactly 50% does not qualify. Above 50% and below full has a 50% OAR Random roll;
full/overflow bypasses that roll. Random state uses the default local clip scope
and disables loop/echo resets; a new active idle clip gets a new roll. Conditions
remain interruptible and are reevaluated so lost eligibility or reaching full can
change the replacement, rather than freezing the whole condition set.

Priorities 10000000-10000003 put installed Modesty above fullness, and fullness
above Aroused Sexy Idles (9001000-9001005). A failed fullness roll falls through to
ordinary replacement rules. Other custom packs can use different priorities.

Body MCM **Milk Fullness Idles** defaults on only as a missing preference; disabling
sets native eligibility false immediately and preserves the public status API.
OAR releases the replacement on its next eligibility reevaluation. The preference
survives reloads/upgrades. The control is disabled when addon marker is absent.
Cooperative MME animation owners, milking, and accepted breastfeeding requests
block idles separately, with request-specific tokens for both participants.

Routine status/toggle traces honor master Papyrus logging. Invalid MME quantity
snapshots alarm once per actor until recovery; optional OAR absence is quiet.

Exact asset sources and hashes are in tools/fullness-idle-assets.json. The selected
Modesty files identify Gunslicer animations edited by Kahvipannu84; attribution
and redistribution provenance are maintained by the project owner.
Official OAR API source and original license/exception notices are retained in
the package documentation (fetched at build time by the oar-api vcpkg port). Project source:
https://github.com/s709gaming/MMESkyrimNetBridge

Build checks do not establish visual pose quality, game performance, complete
third-party animation compatibility, or actual VR behavior; those need gameplay
acceptance testing.
