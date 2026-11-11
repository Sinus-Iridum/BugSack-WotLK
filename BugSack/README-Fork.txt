BugSack + BugGrabber — Sinus_Iridum Fork
Fork release: 1.01.003
Target client: World of Warcraft: Wrath of the Lich King 3.3.5a
Interface: 30300

ORIGINAL COMPONENT VERSIONS
---------------------------
BugSack:     3.3 (original author: Rabbit; packaged revision: r225)
BugGrabber:  2.2 (original author: Rabbit; packaged revision: r154)

The original Version, Author, Interface, credits, license notices, and
upstream packaging metadata are retained in the respective TOC files.
The fork's version and maintainer are recorded separately using X-Fork-*
and X-Maintainer metadata. The public fork maintainer is Sinus_Iridum.

INSTALLATION
------------
1. Extract this archive.
2. Copy both folders into your WoW 3.3.5a Interface\AddOns directory:
     !BugGrabber
     BugSack
3. Enable both addons in the AddOns list.
4. Do not delete your existing BugSackDB or BugGrabberDB SavedVariables.
   The new settings are added to those existing SavedVariables tables.

v1.01.003 OPTIONS LABEL CLEANUP HOTFIX
------------------------------------
- Removed the unnecessary "Existing settings" and "Additional features"
  section headings from the traditional Blizzard Interface Options panel.
- Removed the associated AceLocale lookups and unused enUS entries entirely,
  so these headings can no longer generate missing-entry warnings.
- All settings remain present and retain their existing order and behavior.
- The original Blizzard Interface Options category and scrolling layout remain.

v1.01.001 HOTFIX
----------------
- Corrected the Report and Search button vertical alignment in the error window.
- Fixed unnamed UIPanelButtonTemplate2 buttons in the diagnostic report and ignored-error manager.
- Rebuilt the Blizzard Interface Options panel as a single-column, vertically scrollable layout.
- Kept all original settings at the top and placed fork-added settings beneath them.
- Constrained option content to the actual panel width and added mouse-wheel scrolling.

FEATURES IN THIS FORK
---------------------
- Current Session is the initial BugSack view.
- Sound is enabled by default, but the sound selector defaults to None.
  Choose a sound explicitly to hear notifications. The Enable sound checkbox
  can mute/unmute notifications without clearing the selected sound.
- The sound selector is a custom, scrollable popup that opens above or below
  its button as space permits and is clamped to the screen.
- Throttling can be configured with an errors-per-second threshold and a
  numeric automatic-resume delay in seconds. The resume delay accepts positive whole numbers up to 2,147,483,647;
  1 means one second.
- Disabling throttling while capture is paused resumes capture immediately.
- The protected-action event filter preference survives throttle pauses and
  automatic resumes.
- The Filter addon mistakes tooltip explains ADDON_ACTION_BLOCKED and
  ADDON_ACTION_FORBIDDEN, and clarifies that ordinary Lua errors are unaffected.
- Individual errors can be ignored from the BugSack window. Ignore rules are
  persistent and can be reviewed or removed in Manage ignored errors.
- Ignored errors are hidden from ordinary error lists and notifications.
- Keep ignored errors on wipe is enabled by default. Wipe saved bugs then
  preserves the matching captured records while retaining the ignore rules.
- Right-click Previous or Next to open a shared, scrollable jump list for the
  currently selected section. The selected error is highlighted.
- Error retrieval returns independent filtered lists, avoiding the old
  shared-table interaction between historical navigation and LDB updates.
- Search is available from the error window and is scoped to the selected
  section. It checks the captured error message, stack trace and locals.
- A Diagnostic Report viewer presents client/build metadata, addon versions,
  error/session details, stack trace and captured locals for manual copying.
- Repeated errors retain a last-occurrence timestamp and move toward the end
  of the visible history, keeping the most recently recurring issue handy.
- Duplicate capture matching ignores changing Locals values, increments the
  existing counter, refreshes the latest complete error text and uses an
  in-memory index rather than scanning the entire SavedVariables database.
- Duplicate matching compares the complete captured error/stack text across
  all chunks while excluding the changing Locals section, so repeated errors
  with different variable values can share a counter.
- Remote BugSack whisper packages receive structural and size validation.
- BugGrabber recognizes BugSack through X-BugGrabber-Display metadata.
- The LibStub TOC path uses the actual filename capitalization.

FILTER ADDON MISTAKES
---------------------
When enabled, BugGrabber does not register for the two protected-action
notifications. These notifications are generated when an addon attempts an
action blocked or forbidden by the game's protected-interface system. This
setting does not repair the addon or prevent it from attempting the action.
Previously captured event records are not deleted. Ordinary Lua runtime
errors continue to be captured.

COMPATIBILITY AND TESTING
-------------------------
This fork targets the 3.3.5a client and retains the archive's original
embedded libraries. All Lua files passed a static loadfile syntax check using Lua 5.3. The
source uses syntax compatible with the older WoW 3.3.5a Lua environment. TOC/XML file references, case-sensitive paths, archive CRCs and the
release directory layout were checked. This is not a substitute for running
the addon in the actual WoW 3.3.5a client: the UI and game-API behavior still
requires in-game testing.

LICENSE AND PROVENANCE
---------------------
The original GPL v2-or-later notices and upstream license files are retained.
Original author attribution and upstream changelogs are preserved. This fork
adds maintenance and features without claiming authorship of the original code.


Release layout note: this document is stored inside the BugSack addon directory; the ZIP root contains only the !BugGrabber and BugSack addon folders.
