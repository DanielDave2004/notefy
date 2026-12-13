NOTEFY — ADVANCED FEATURES UPDATE (1.0.0)

Extract into the project root. Replace the included lib files and pubspec.yaml.
The application ID, Android build files, icons and existing TXT notes are not changed.
This patch is based on the previously supplied Portfolio Features, File Picker API,
List View/About, Capitalization and Selection Icon Size updates.
Dependencies: file_picker 13.6.1, share_plus 13.3.0, cryptography ^2.9.0, pdf ^3.11.0.
Run dart format lib, commit, pull --rebase, push, and run GitHub Actions.

MANUAL TESTS (not executed in the source preparation environment)
1. Type a note, close the app without deliberately discarding, reopen New Note.
   Also recover an existing note's unfinished edit. Save and discard should clear drafts.
2. Delete one or several notes; tap Undo before the page-specific snackbar disappears.
   Verify Recently Deleted and restore behavior after navigating away.
3. Archive a note from its menu. Verify it disappears from Notes and Favorites;
   open Archived Notes in the drawer or Settings and unarchive it.
4. Enable System Theme in Settings. Change the phone theme, then switch manually.
5. Search titles and descriptions in both layouts. List view stays title/date only.
6. Select text and apply bold, italic, underline, heading and bullet list formatting.
   Tap Preview and save. Formatting uses a small markup subset, not a WYSIWYG editor.
7. Lock a disposable note with a strong password. Verify the title and content are
   hidden, incorrect passwords fail, correct passwords reveal a temporary read-only
   view, and remove-lock restores the normal editor. Verify backup contains ciphertext.
   Do not use this unaudited demo for sensitive information. Prior plaintext backups,
   exports, storage remnants and device/keyboard logs are not protected by locking.
   Locking clears drafts; forgotten passwords cannot be recovered.
8. Confirm Created and Modified dates in detail view. Legacy creation time is inferred
   from the filename where possible; otherwise uses modification date.
9. Duplicate a note; check the separate (Copy) note and independent edits.
10. Import a UTF-8 TXT file (up to 2 MiB); first line is title, remaining lines body.
11. Export a short and a multi-page PDF; verify formatting and actual file saving.
    Standard PDF fonts may not display all Unicode characters or emoji.
12. Test existing backup/restore, favorite/pin, selection, list/card preferences,
    Recently Deleted expiration, original colors, app icons and navigation.

Limitations: Draft recovery is best effort and requires writes to complete. Drafts
are device-local and not included in backups. Locked notes are encrypted with
AES-GCM and password-derived keys, but the feature is not independently audited.
No Flutter SDK or Android device was available for compilation or runtime testing.
