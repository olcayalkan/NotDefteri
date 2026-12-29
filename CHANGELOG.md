# Changelog

All notable changes to NotDefteri will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.2.0] - 2026-12-29

### Fixed

- Linux: text typed while a large file loads after "Continue Without Saving" is no longer lost; the question closes at once instead of staying on screen and taking the keys until loading ends.
- Linux: returning to the formatted view of a large Markdown file no longer creates a fold arrow for every heading in the file, only for those on screen; after an edit, the window freeze on a 786 KB file with 7,000 headings drops from about 14 to 8 seconds.
- Linux: opening and resizing a large note no longer scans the whole text several times for tables; the first display of a 786 KB note drops from about 21 to 2 seconds in a debug build, and typing in it no longer triggers the same scan.
- Linux: typing above a heading no longer rebuilds every row of the contents panel; only changed headings are redrawn.
- Linux: parsing a note no longer leaks memory for every formatted piece of text, so memory stays flat when switching between views or searching in large notes.
- Linux: the heading fold toggle is now a small borderless arrow in the left margin, centered on the heading, and no longer covers the heading text; clicking it folds and unfolds reliably, also in narrow windows.
- Linux: the code block copy button sits inside the box in the top-right corner as an icon, and shows a check mark after copying.
- Code blocks and callouts share one box rule (macOS and Linux): blank lines in the middle stay in the box, the third Enter on the last line leaves it and drops the trailing blank lines; Ctrl+Enter leaves from anywhere.
- macOS: a code block or callout at the very top of a page no longer has its top border cut off.
- macOS: after scrolling with the wheel, the block drag handle follows the block under the pointer instead of staying on the previous one.
- macOS: the first web table pasted after launch no longer falls back to plain text on a slow machine; the paste time limit applies only when remote images or styles must be downloaded.
- macOS: text typed on the empty line below a box at the end of the page no longer joins the code block, and a page ending in a code fence keeps the text after it out of the code when reopened.
- macOS: deleting across a box border no longer merges the outside line into the box; an empty line next to the box is removed, otherwise the cursor moves to the box edge.
- macOS: a part copied from inside a code block or callout pastes as plain text instead of a new shaded box; copied whole lines go to a new line. Pasting such a part is faster.
- macOS: dragging an image edge stretches the image in that direction again; hold ⌥ Option to crop from that side.
- macOS: typing `-` and pressing Tab at the start of a line starts a bullet (•), like `- `.
- Linux: pasting HTML with a bullet followed by a lone combining mark no longer crashes the app, and bold, italic, links and lists stay on the right text when extra spaces are cleaned up.
- Linux: applying an inline format (such as font size) to a selection no longer loses the selection.
- Linux: tables now wrap to the window width instead of overflowing; when the window narrows, cells wrap onto multiple visual lines (saved Markdown is unchanged), and a table that cannot fit even at the minimum column width keeps horizontal scrolling.
- Pages with very long names (242 bytes or more) can be moved to the trash again, and restoring one whose original place is taken shortens the name to fit the file name limit instead of failing.
- Linux: text with a Unicode line separator (U+0085, U+2028, U+2029), or a `|` followed by a combining mark, pasted into a table cell is no longer silently lost; separators are saved as `<br>`.
- Linux: applying a web address to a page link now replaces it cleanly, even when only part of the link was selected, and one undo brings it back.
- Linux: moving a page in the sidebar now shows a "Sıralanamadı" warning if its order can't be saved.
- Linux: adding a web address with Ctrl+K right before or after a table no longer prevents the note from being saved or loses the address.
- Linux: deleting any part of a `<br>` in a table cell now removes the whole line break.
- Linux: continuing to type in a table cell after the cell editor opens now keeps the cursor at the insertion point, including with emoji and combining characters.
- Linux: pasting an image no longer crashes or lands in the wrong place when the text changes while the clipboard is being read.
- Linux: clipboard and dropped file lists no longer leak their list nodes.
- Linux: the table dialog now shows which field is not a whole number instead of silently doing nothing.
- Linux: typing in a long code block or callout no longer re-tags the whole block on every key press; box edges also stay correct when a block is split or its last line is deleted.
- Linux: pasting large HTML or Markdown no longer freezes the window during conversion; the paste is dropped with a bell if the note, selection or text changes meanwhile.
- Linux: selecting a large version in page history no longer freezes the window; the preview loads in the background.
- macOS and Linux: a note changed by another program while it is open is no longer overwritten silently. Without unsaved edits the note reloads from disk; with unsaved edits the outside version is first stored in the page history, then your version is saved and a notice is shown. If the outside version cannot be read or stored, nothing is overwritten and a save error is shown.
- Pages added, deleted or renamed by another program now appear in the sidebar without restarting: on Linux while the window stays focused (folder watching, plus a check when the window regains focus), and on macOS when the window comes to the front. The selection, open branches, search text and scroll position are kept.

### Added

- Linux: `.md` and `.txt` files can be opened with Not Defteri ("Open With", or `not dosya.md`) and edited in place without copying them into the notes folder. Markdown files have a formatted and a raw view (Ctrl+Shift+M). Saving changes only the edited bytes: the encoding (UTF-8 with or without BOM, UTF-16 with BOM), line endings (LF, CRLF, CR, mixed) and front matter are kept, and an unchanged file is never rewritten. A file changed or deleted by another program is not overwritten without asking; binary files and unknown encodings are refused without touching the file. Symbolic links, permissions and owner are kept. Page history, sub-pages and image insertion are off for these files.
- Image cropping: dragging an image edge crops that side (left edge crops the left, top edge crops the top); dragging back restores the cropped part. Corners still resize proportionally. The crop is saved in Markdown as `{WxH kirp=x,y,w,h}` and shown on macOS, Linux and in HTML export.
- macOS window placement: double-click the title bar to fill the screen and again to restore the previous size and position; drag a window to a screen edge or corner to snap it to a half or quarter.
- Home page: live clock under the date, larger and clearer page cards, centered "Home" title in the sidebar and animated card layout when the window is resized.
- macOS: Notion-style block moving. Each paragraph is a block; code blocks, callouts and tables stay whole, and list items move with their sub-items. ⌘⇧↑/↓ moves the blocks of the cursor or selection one block up/down; when the pointer is over a paragraph, the ⋮⋮ handle on the left can be dragged to drop the block anywhere (clicking it selects the block). A move is undone in one step and numbered lists are renumbered.
- macOS: centering also works in callout, list and quote lines (`> [!💡 mavi] <center>…</center>`); a code block is centered as a whole and `{center}` is written on its opening fence (the language tag is kept). Right-clicking selected text shows "Center" and "Align Left" with icons; right-click inside a callout keeps the selection.
- macOS: ⌘O (Format > Center) centers the selected lines like Word and pressing it again aligns them left. The line is saved as `<center>…</center>` (Obsidian and GitHub center it too) and is centered in HTML export. Code, callout, list and table lines are not centered.
- macOS: `/red` opens a red and `/info` a green callout (applied on space, like `/uyari`).
- macOS: theme selection directly under View in the note, home page and sidebar context menus.
- Table insertion with `/table` and `/tablo`, with cell editing that keeps the source Markdown layout.
- Terminal theme, one-time migration of the saved theme choice and theme refresh on macOS and Linux.
- General syntax highlighting for code blocks without or with an unknown language tag.
- macOS code blocks: auto-closing `(`, `[`, `{`, `"`, `'`; keyword + Tab inserts language-specific try/catch, if, for, while, switch, function and class snippets.
- CodeQL code scanning for Swift and GitHub Actions, a security policy (`SECURITY.md`), a code of conduct, `CODEOWNERS` and `.editorconfig`.

### Changed

- Home page: recently opened page cards are smaller and at most 6 are shown; on wide windows more columns appear instead of larger cards.
- macOS image resize handles are easier to grab: clear corner and edge handles, direction cursors on every macOS version, and a wider grab area than the visible handle.
- macOS editor gives more room to text: the widest line grew from 760 to 960 pt, the side margin dropped from 48 to 40 pt, the text's top/bottom inset from 12 to 4 pt, the page options area from 36 to 28 pt and the footer bar from 26 to 22 pt (`kEnGenisMetin`, `kEditorYanPayi`, `kEditorDikeyBoslugu`, `kAltBilgiYuksekligi`).
- macOS: the space below colored callouts and code blocks is now 2 pt; there is no extra top space when a blank line or another box is above, and a single blank line between two boxes is 6 pt high.
- macOS: the space below code blocks and callouts was halved; the following text sits closer to the box.
- Callouts are typed like code blocks: Enter on a blank line stays in the box, Ctrl+Enter leaves it (moving to the blank line below if there is one); Backspace on an empty first line does not break the box.
- macOS interface matches the intro: page links show with a 📄 emoji, blue and underlined without brackets (`[[ ]]` appears while the cursor is in the link), completed tasks get a green tick, images are rounded cards with a shadow, the sidebar has a "Pages" title and pages with sub-pages get a folder icon.
- macOS sidebar: triple-clicking a page opens it alone in a separate window; double-clicking renames it. This window is the same editor as the main one (typing, formatting, tables, images, undo, page options, autosave). When the same page is open in two windows and one saves, the other reloads from disk and saves do not overwrite each other; a page moved in the main window is tracked, and a deleted page is not recreated.
- Inserting a callout or code block adds a blank line below it; callout colors and borders are darker.
- Numbered lists right-align their numbers; numbers 10 and above do not shift the text.
- The "Full width" page option was removed (the `genislik: tam` line in older pages is kept and has no effect). The "•••" page options area is only as wide as its button.
- The Cream theme was removed; a saved Cream choice falls back to Sepia. Theme backgrounds were darkened by the same amount to be easier on the eyes; on paper themes the title bar and sidebar were darkened further to stand apart from the editor, and secondary text was darkened to keep contrast.
- CI, issue and pull request templates are in English.

### Removed

- Leftover Claudesidian template files that were not part of the app: `install.sh`, `package.json` and its npm tooling, `.scripts/`, `CLAUDE-BOOTSTRAP.md`, vault-only agent skills and hooks, and sample notes and templates.
- "Pending to-dos" section on the home page.

### Fixed

- A box at the end of the document no longer has about 27 pt of empty space under its text, and empty lines inside a code block keep their full height (macOS).
- Callout colors come from one table: every color has a `/` shortcut (`/gri`, `/mavi`, `/sari`, `/kirmizi`, `/yesil` or `/info`, English names too) and the same menu, drawing and HTML export path; previously only red and info had shortcuts.
- Callouts: a single `/` is plain text so paths like `/opt/x` no longer open the command menu; use `//command` for block commands inside a callout (macOS).
- Callouts of every color now match code blocks: the Copy strip appears on hover, an added image goes below the box instead of splitting it, and the right-click menu keeps cut, copy and paste next to **Renk** (macOS).
- Code blocks: right-click **Dil** changes the language, and so the syntax colors, after the block is created (macOS).
- Faster copy and paste on macOS: copying a large selection no longer builds Markdown up front, pasting a large block no longer computes its appearance repeatedly, the first paste from a browser no longer waits for the HTML importer to load, and an unreachable remote image blocks a paste for 1.5 seconds instead of 3 (past that limit the paste falls back to plain text).
- Code blocks: an image added inside a block goes below it instead of splitting it, so the saved Markdown stays valid and the Copy strip keeps working (macOS).
- Boxes stacked directly on top of each other no longer leave a gap between their frames, and a callout typed with its Markdown shortcut gets an empty line below it (macOS).
- Code blocks: pressing Enter three times on the last line no longer jumps out of the block to the content below; Enter always stays in the code, and **Ctrl+Enter** leaves it (macOS and Linux).
- macOS: the block handle (⋮⋮) fell inside code blocks and callouts; it now sits left of the frame, aligned with the first line. While dragging, the moved block is outlined in blue, a translucent copy follows the pointer, and the drop position is shown as a thick line with a ring at its start, midway between the visible edges of two blocks (with a background-colored halo so it does not blend into box borders).
- macOS: the space around boxes updates immediately when a neighboring line changes; the spacing seen while editing does not change after reopening the app. A blank line saved between an adjacent quote and callout is drawn at almost zero height on open (it used to appear as a full line first).
- macOS: a single-line fragment copied from a code block, callout, quote, list item, heading or table cell no longer splits the target line into a new block; it is pasted inline (a fragment from code becomes inline code, inline formatting is kept). Multi-line selections still move blocks. No blank line is left below a code block pasted at the end of a line.
- macOS: the box-drawn table was removed; tables appear as a native `NSTextTable` grid. In the box table, selected or pasted content could not be deleted and editing outside cells was blocked; now cells are selected, deleted, copied and edited like other text, the table fits the window width and header and alternate rows are shaded. Web tables and tab-separated plain text paste as tables. Tables are saved as Markdown tables.
- macOS: callouts broke on copy and paste: the title of a box pasted mid-line mixed into the text, lines taken from the middle of a box turned into plain quotes, pasting into a box created a ghost box with an empty title, and cutting a whole box left an empty box behind.
- macOS: cells of tables copied from web pages or documents turned into stacked lines instead of side-by-side cells; the table now pastes and saves as a Markdown table (with a blank line before and after; `|` in cells is escaped).
- macOS sidebar: renaming on double-click was delayed by the double-click interval; text typed meanwhile went to the editor, and a tree refresh in between erased the typed name. Editing now opens immediately, and a third click in the name field cancels editing and opens the content window.
- macOS: the row and column fields of the `/table` dialog could not be typed into.
- macOS: table row backgrounds and the selection highlight overflowed the table frame.
- macOS: selecting and deleting text in a callout or code box also deleted the box; a held Backspace stops at the emptied box.
- macOS: the checkbox of an empty task opened with Enter overlapped the line above.
- macOS: to-do boxes (☐/☑) were drawn at different sizes and lines with empty boxes were taller.
- Nested lists indented with a tab (Obsidian) or three spaces showed as raw text.
- macOS: the page name/path in the title bar was not centered in the window.
- macOS: the table of contents closed on focus loss and while taking a screenshot.
- Code blocks keep blank lines entered with Enter, and Ctrl+Enter leaves them explicitly.
- Headless Linux tests share the GTK initialization result to avoid creating a wrong window.
- Text and code colors update when the theme changes; cache test expectations follow Turkish search normalization.

### Security

- Dependabot alerts resolved; the npm toolchain that caused them was removed.
- CodeQL fails the check on medium or higher security findings and on error-level results; low-severity and quality findings are still listed. The CodeQL workflow pins its actions to commit SHAs and its checkout no longer leaves the token in the workspace.
