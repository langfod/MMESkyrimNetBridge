# Repository Instructions

## Environment & Tools

- **Workspace:** MME Extensions, `E:\SkyrimModDev\MMESkyrimNetBridge`, branch `main`.
- **MO2:** `E:\Mod Organizer 2\ModOrganizer.exe`
- **Instance/Profile:** `C:\Users\Donald\AppData\Local\ModOrganizer\VortexToMO2` / `Default`.
- **Game:** `E:\Steam\steamapps\common\Skyrim Special Edition`
- **MCP Tools:**
  - **houseCARL:** Records, scripts, assets and conflicts.
  - **Skyrim.Net:** Prompts and narration.
  - **SkyLink AI:** Engine and Papyrus.
  - **MO2 Agent Control:** Mod Organizer management.
- **In-game Tools:** Computer use and screenshots for the game and MCM. Gameplayer for controls.
  - Use keyboard navigation for dialogue menus when mouse clicks are unreliable.

## General

- **Concurrency:** Multiple agents may work on `main`.
  - Claim active work in local `TASK.md` before editing.
  - Review recent commits and local changes affecting the task.
- **Boundaries:** Edit `AGENTS.md` and `README.md` only when requested.

## MME Compatibility

- **Context:** Built on original MME. Read its implementation before changing dependent behavior.
- **Original Source:** Inspect original or installed MME before changing `MilkQuest`. Verify signatures, property types and array syntax.
- **Actors:** Verify actor lookup and bounds before accessing parallel arrays.
  - Treat indices as potentially unstable.
  - Prevent wrong targets, stale or unsynchronized arrays and accidental conversion.
- **Preserve:** Keep existing MME behavior unless explicitly changed.
  - Preserve maid slots, levels, capacity, conversion, milking and inventory behavior.
  - Reuse MME functions and calculations.

## General Mod Techniques

- **Optional Integrations:** Keep integrations optional unless designated required. Unrelated features must work when an integration is absent.
  - Skyrim.Net, SexLab/P+, OStim, DD, Elsie LaVache, JUGS and supported armor mods.
- **Overrides:** Use only when necessary. Isolate by target or FOMOD option.
- **Ownership:** Prefer focused scripts and reusable APIs.
- **Lines of Code:** Keep changes localized and minimal. Try to keep files under 600 lines when possible.

## Diagnostics

- **Context:** Help developers follow execution.
  - When evidence is insufficient, add footprints at key points to locate failures.
- **Footprints:** Gate Papyrus traces and similar diagnostics behind the master Papyrus logging switch.
  - Track key events and execution routes.
  - Write code comments in plain language that describe what the player sees or experiences.
  - Use low-tech terms the player can recognize from the game.
  - Prefer moments when something activates, takes an action, or changes state.
- **Alarms:** Log genuine failures, broken prerequisites and impossible states regardless of master logging.
  - Include the subsystem, operation, relevant actor and reason.
  - Deduplicate or rate-limit repeated alarms.
- **Regression Suite:**
  - Added late in development.
  - `MMERegressionTests.psc` is the master runner.
  - New features should have a companion test script.
  - Reuse an existing companion when it covers the feature.
- **Comments, in-game MCM tooltips, and JSON metadata**
  - Use plain, easy-to-understand language with minimal technical jargon. Write with players in mind.
  - Give every MCM setting a tooltip and every editable JSON entry metadata.

---

# Workflow

## Plan

- **Define:** Specify the feature or bug fix and expected behavior.
- **Feasibility:** Check compatibility, risks and likely failure points.

## Preflight

- **Research:** Inspect affected code, dependencies and original MME behavior.
- **Regression Controls:** Identify these before implementation.
  - **Footprints:** Gated diagnostics needed for the change.
  - **Alarms:** Genuine failures needing ungated, deduplicated logging.
  - **Script Ownership:** Existing owner or exact new filename and responsibility.
  - **Companion Tests:** State whether to add a test script, update an existing one or mark this **NA**.
  - **Not Applicable:** Mark controls that do not apply as **NA**.

## Implementation

- **Changes:** Implement the agreed scope using the compatibility and diagnostics rules above.

## Verification

- **Checks:** Compile affected scripts and rebuild the package.
- **Plugins** — Check for dirty edits.
- **Results:** Report passed, failed and untested checks.
- **Commit:** Use structured shorthand. Summarize the main change and purpose. Omit minor implementation details.

## Player-Facing Changelog

- **Context:** Short, silly summaries of player-visible changes.
- **Style:** Review [example-changelog.md](docs/example-changelog.md) before writing entries.
  - **Tone:** Silly.
  - **Emojis:** Yes.

## Install in MO2

- **When:** Installation, full testing or gameplay testing is requested.
- **Install:** Use a separate test mod. Verify the instance, profile, enabled state and file priority.

## In-game Testing

- **When:** Only when full testing or gameplay testing is requested.
- **Coverage:** Run the smallest test that covers the changed behavior and likely regressions.
- **Data:** Gather necessary runtime data through MCP.
- **Cleanup:** Close the game if launched for testing.
- **Logs:** Review relevant logs for errors and unexpected behavior.
- **Report:** State coverage, results, relevant errors and remaining issues.
  - **Status:** Pass, Fail or Needs attention.
