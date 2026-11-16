# Built-in Breastfeeding Shout

The voice-slot power is part of MME Extensions. Shadowman and a separate shout FOMOD choice are not required. MME and the selected supported animation framework remain the normal requirements.

Standing makes the NPC the milk source; sneaking makes the player the source. The source must already be an MME Milk Maid; shout requests also work when the source is empty. Casting starts MME breastfeeding through enabled OStim (7.2+) or the installed standard SexLab/P+ backend. The framework owns animation and cleanup. Scenes use the existing duration setting (20 seconds by default, bounded to 5–60 seconds), including when SexLab auto-advance is disabled.

Normal MME Mode 4 consumes source milk and supplies its existing random Hot start moan. Existing sound and volume preferences apply. No second start moan, custom FNIS scene, health restoration, Space ending, teleport or broad stripping is added. Locked armor protection is checked before framework startup.

Milk Drinking → Shout Breastfeeding controls the power, effects, notifications, narration and automatic learning. All optional shout preferences default on; existing off values are retained. Disabling integration blocks casting requests. Male or female players learn the power after drinking recognized MME or Hearthfire milk, without needing to be a Milk Maid. Lactacid and synthetic breastfeeding equips do not count. Loading, becoming a Milk Maid or enabling the toggle does not grant it. Disabling learning does not remove a learned power. Text is editable in Magelight.

Shout notification and optional Skyrim.Net reaction occur once at confirmed scene startup. Shared completion applies drink bonuses once, respecting the global and shout effect toggles. Generic completion feedback is suppressed for shout requests. Aborts do not grant completion bonuses; any milk already consumed follows normal MME behavior.

## Public Papyrus API v21

`MMEExtensionsAPI.RequestBreastfeeding(source, drinker)` returns a positive request ID when accepted, or 0 when rejected. Acceptance is asynchronous and does not prove scene startup. Query `GetBreastfeedingRequestState(id)`, `GetBreastfeedingRequestBackend(id)` and `GetBreastfeedingRequestFailure(id)`. States are accepted, started, completed, aborted and unknown. Only the latest accepted request report is retained; IDs expire on load.

`CancelBreastfeedingRequest(id)` affects only the matching owned request. Existing API signatures and the OStim-only convenience API are preserved. Existing lifecycle ModEvents carry source, drinker, backend and request ID (plus reason for aborted); generic requests use their own ID rather than a framework thread number.

Gameplay acceptance is recorded separately in TASK.md and build diagnostics.

## Legacy special armor cleanup

Troubleshoot → Recovery → Flush Special Armor asks for confirmation, then clears the original MME artisan armor-name lists, obsolete Dwemer base-form registrations and old artisan-name cache. Current per-item attachments, static compatibility, inventory/equipped armor, locks and Milk Maid data remain intact. Repeating the action reports zero entries. The obsolete JSON cache is shared between saves; save-local lists belong to the active save. A failed cache save leaves those save-local lists unchanged.

Upgrades: remove the former optional addon override files and disable Shadowman to use only the new power. Existing saves learn this distinct MME-owned power with a milk drink. No load/init/Maid-creation grant is performed. Finish active scenes before changing installed files.

Inspiration: [Shadowman's original breastfeeding power](https://www.nexusmods.com/skyrimspecialedition/mods/90938). No original assets or plugin records are redistributed.
