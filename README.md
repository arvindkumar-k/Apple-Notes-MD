# NoteMark

Markdown for Apple Notes on the Mac. NoteMark is a small menu bar app: you type Markdown in Notes, and it turns it into real Notes formatting by pressing Notes' own Format menu items. Because the result is ordinary Notes formatting, it syncs through iCloud and looks right on iPhone and iPad.

Free, no account, no analytics. Your notes are never copied or sent anywhere.

## Install

1. Open `NoteMark-<version>.dmg` and drag **NoteMark** to **Applications**.
2. Open NoteMark from Applications. A `#` icon appears in the menu bar.
3. Give NoteMark access to Notes:
   - **macOS 26 and earlier:** turn on NoteMark under **System Settings › Privacy & Security › Accessibility**.
   - **macOS 27 and later:** open **System Settings › Privacy & Security › System & App Protection Override**, add NoteMark, click **Choose Apps**, add **Notes** only and set it to **Always**. Don't choose "Override System Protections"; NoteMark only needs Notes.
   Then quit NoteMark from its menu bar icon and open it again.
4. Open Notes and start typing.

If macOS says the app can't be opened because it's from an unidentified developer, right-click NoteMark in Applications and choose **Open** once (this only happens with builds that aren't notarized).

## What you can type

| Type | You get |
| --- | --- |
| `#` Space | Title |
| `##` Space | Heading |
| `###` Space | Subheading |
| `[]` Space | Checklist |
| `[x]` Space | Checked item |
| ```` ``` ```` Space | Monostyled code block. Return on an empty line leaves it |
| `>` Space | Block quote |
| `---` Space | Divider |
| `**bold**` | **bold** |
| `*italic*` | *italic* |
| `~~strike~~` | ~~strikethrough~~ |
| `==highlight==` | highlight |
| `[name](url)` | link |

With the Korean input source, `₩₩₩` works like ```` ``` ````.

## Shortcuts and tools

- **⌘S** in Notes: search every note. Only notes containing every word you type are shown, with each match in context. `#tag` finds notes with that Notes tag (needs Full Disk Access, because Notes keeps tags in its database). The last row, **Create note “…”**, makes a new note titled with what you typed.
- **⌥⌘M** anywhere: the same search over whatever app you're in. Return opens the note in Notes.
- **⌘R** in Notes: backlinks, the notes that link to the one you're reading (links made with `>>` and pasted note links).
- **Esc** closes any of these panels and puts the caret back in your note.
- **Hold ⌘** in Notes for about a second: the cheat sheet appears over Notes until you let go.
- **Priority**: **⌃⌘1** marks the line ‼️ (high), **⌃⌘2** ❗️ (medium), **⌃⌘3** ⬇️ (low); the same keys again remove it, **⌃⌘0** clears. Also `/high`, `/medium`, `/low` in the slash menu, and ⌘J › “‼️ High priority items” lists every note with that marker.
- **Linking notes**: type `>>` (Notes' own note-link picker) or choose **Link to Note** in the `/` menu. ⌘R then lists every note linking back.
- **/** in a note: slash commands (Title, Heading, Checklist, Code Block, Quote, Divider, Table, date, time…) and your templates. Every note in a Notes folder called **Templates** becomes a template; `{{date}}` and `{{time}}` are filled in when you insert it.
- **Emoji**: type `:` and at least two letters (`:fire`) for suggestions, or a full code like `:tada:`.
- **Callouts and toggles**: `/callout` (💡, ⚠️, ℹ️, ✅ quote boxes); `/toggle` makes a collapsible section heading, and `/collapse` or `/expand` folds every section.
- **Paste a URL** on its own and it becomes a link titled with the page's name (NoteMark fetches only that page).
- **Reminders**: end a line with a date, like `[] Call bank @tomorrow 3pm`, and press Return. NoteMark adds an Apple Reminder and marks the line with ⏰.
- **⌘J** in Notes: jump palette for recent notes, any note, folders, `#tags` and NoteMark commands.
- **Select text**: a format bar appears with bold, italic, underline, strikethrough, link, and highlight in five colors (purple, pink, orange, mint, blue).

The menu bar icon has an **Enabled** switch to pause NoteMark, a cheat sheet, settings, **Contact Developer…** (emails support@notemark.shop), and **Check for Updates…**. If something stops working (for example after a macOS update changes Notes), the icon turns into a warning triangle and the menu says what's wrong.

## Permissions

| Permission | Why |
| --- | --- |
| Accessibility (required; on macOS 27 it is "System & App Protection Override › Choose Apps › Notes") | Read the marker you just typed and press Notes' Format menu items. NoteMark never monitors your keyboard; ⌥⌘M, ⌘S and ⌘R are ordinary shortcuts. Input Monitoring is not needed. |
| Automation › Notes | Asked the first time you search or use a template, to list notes and open the one you pick. |
| Reminders | Asked the first time a line ends in `@date`. |
| Full Disk Access (optional) | Only for backlinks and #tag search: NoteMark opens Notes' database read-only. Everything else works without it. |

Update checks are off until you allow them; NoteMark asks once on first launch.

## Requirements

macOS 14 Sonoma or later and the built-in Notes app. Highlighting needs macOS 15 Sequoia or later, because that's when Notes added highlights.

## Build from source

You need Xcode (or the Xcode Command Line Tools).

```sh
./scripts/build-dmg.sh          # builds build/NoteMark.app and build/NoteMark-<version>.dmg
swift test                      # runs the unit tests for the Markdown rules and search
```

The script signs ad-hoc by default. To ship a build other people can open without warnings, set `CODESIGN_IDENTITY="Developer ID Application: …"` and `NOTARY_PROFILE=<notarytool profile>`.

Ad-hoc signed builds get a new signature every time you rebuild, so macOS forgets the Accessibility permission. After installing a rebuilt copy, remove NoteMark from the Accessibility list and add it again.

### Releasing updates

Check for Updates reads the GitHub "latest release" API of the public, binaries-only repo [arvindkumar-k/NoteMark-releases](https://github.com/arvindkumar-k/NoteMark-releases) (set `UPDATE_FEED_URL` to change it). This source repo is private, so publish releases there, not here: tag the version (for example `v0.2.0`) and attach the DMG. Copies older than 0.1.3 still read this repo's feed and stop seeing updates once it is private.

## How it works

- `Sources/NoteMarkCore` holds the pure logic: which markers and inline patterns are recognised, slash command filtering, search matching and template expansion. It has unit tests.
- `Sources/NoteMark` is the app. It never reads the keyboard: it subscribes to Notes' Accessibility notifications (text and selection changes), so it only needs permission to control Notes. When a trigger character appears before the caret, NoteMark reads the current paragraph through the Accessibility API, removes the Markdown characters, and presses the matching Notes menu item. Menu items are found by their keyboard shortcut, so it works with any system language and keyboard layout, with English titles as a fallback.
- Search uses Notes' AppleScript dictionary. Backlinks scan Notes' SQLite database (read-only) for `applenotes:note/<id>` links.
