NOTEFY 1.0.0 — Portfolio feature update

Copy the lib folder and pubspec.yaml into the existing project root.
Keep existing Android configuration, icons and pubspec.lock. Run flutter pub get
(or let GitHub Actions do this) to update the dependency lock file. No local APK build required.

New features: pin, sort, previews, list/grid, long-press multi-select,
Recently Deleted (30 days, cleanup when notes are loaded), JSON backup/merge restore,
share text and export TXT using Android's system save dialog.
Backup includes active notes, nonexpired trash, favorite/pin flags and dark/view preferences.
Restore merges notes, skips matching entries and imports preferences. It is not an atomic transaction.
JSON backups are plain text; keep them private. Existing TXT notes and favorites.cfg remain compatible.

Manual Android test checklist:
1. Open existing notes; create and edit a note. Confirm theme and New Note label.
2. Pin a note, switch sorts, confirm pinned notes stay first. Switch list/grid, restart.
3. Long press, select multiple, favorite/pin/delete. Cancel a delete and confirm nothing changes.
4. Restore a deleted note; permanently delete another; check favorites and pins after restore.
5. Save JSON backup to Downloads. Restore it and check duplicates and preferences.
6. Share a note and export TXT; verify contents and cancel handling.
7. Switch pages/tabs while a snackbar is showing; check dark mode and FAB positioning.
8. Test narrow screen and larger text size. Back up existing notes before installing.

Build status: source patch only. Flutter/Dart SDK and Android device unavailable in this environment.
