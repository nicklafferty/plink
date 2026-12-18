# Changelog

## v1.0.7 - 2026-12-18

- Finder now sends a whole selection to Plink in one launch. Plink converts two photos at a time and releases image memory after each conversion.
- Drop more photos into the menu bar app while it works. Plink queues them and reports the combined results.
- Plink checks the actual image format and rejects images over 64 megapixels before decoding.
- Concurrent conversions now save complete JPGs under unique names without replacing existing files.

## v1.0.6 - 2026-11-17

- Finder Quick Actions and the Finder service now convert files without opening the Plink popover or taking focus.
- Automatically repair the reopen command in Quick Actions installed by older versions when Plink launches.

## v1.0.5 - 2026-09-01

- Changed the default destination so converted JPGs are saved beside their original HEIC or HEIF files.
- Applied the same source-folder behavior to menu bar drops, Finder Quick Actions, file opening, and command-line conversions.
- Kept explicitly selected custom destination folders unchanged.
- Added a Desktop fallback for temporary, hidden, and unwritable source folders.
- Added regression coverage for destination selection, custom folders, fallback behavior, and filename collisions.

## v1.0.4 - 2026-07-02

- Added quiet update checking against the latest GitHub release.
- Added an update badge on the menu bar droplet when a newer version is available.
- Added manual update checks from the popover and status item right-click menu.

## v1.0.3 - 2026-07-02

- Added drag-over activation for the menu bar droplet: dragging supported HEIC/HEIF files over the icon opens the popover in drop-ready mode.
- Added direct drop-to-menu-bar conversion for HEIC/HEIF files.
- Removed the first-launch auto-popover so Plink opens only on click, supported file drag-over, file-open handoff, or explicit reopen.
- Made app icon generation non-blocking during local builds so packaging warnings do not block development builds.

## v1.0.2 - 2026-06-23

- Added custom destination folder support.
- Fixed invisible header buttons.

## v1.0.1 - 2026-06-23

- Surfaced the popover on app launch/reopen.
- Added the droplet mark to the in-app header.

## v1.0.0 - 2026-06-23

- Added Developer ID signing and notarization support.
- Added the initial native macOS HEIC/HEIF to JPG menu bar app.
