# Sheafs

Native EPUB reader for iPhone, iPad and the foldable iPhone Duo, iOS 27.0 and later. SwiftUI + TextKit + Foundation (plus
Metal for the page flip, LinkPresentation for the share sheet's header, PencilKit for markup, WatchConnectivity for the
Apple Watch remote, AVFoundation, Vision and PhotosUI for Find My Page, Speech and CoreMotion for hands-free) only; no web views, no third-party packages. Open source (MIT), so **no personal names, emails,
hostnames or secrets anywhere in the tree** — `scripts/check` greps for them and fails.

## Commands

```bash
scripts/bootstrap                 # Config/Signing.xcconfig (git-ignored) + `xcodegen generate`
scripts/check                     # THE gate: hygiene grep, the site (check-site), Python reference freshness,
                                  #   swift test, simulator build, simulator unit tests (SKIP_SIM_TESTS=1 skips the last)
                                  #   NO_APP=1 stops before the app build; DESTINATION overrides its destination
scripts/swift-parse               # swiftc -parse of every Swift file (no SDK); part of scripts/check step 3
                                  # CI: .github/workflows/check.yml runs scripts/check on PRs and main pushes
                                  #   (macOS runner, newest Xcode; app build only if it has the 27.1 SDK)
scripts/site-shots [name]...      # docs/assets/shots/*.png: the RAW screenshots in the App Store tiles' device
                                  #   frames (book, pair, tabletop, phone, iPad), transparent, no copy; needs Chrome
scripts/check-site [--render]     # the marketing site in docs/ (GitHub Pages, served from main at
                                  #   https://kad-air.github.io/sheafs/): links and assets resolve, meta/OG tags,
                                  #   the page's counts ("twelve typefaces", "five highlight colors") against the
                                  #   enums in the code, asset weight; --render screenshots it with headless Chrome
scripts/check-auto-theme          # end to end on a simulator (SIM="iPhone Duo"): theme Automatic follows
                                  #   live Light/Dark flips, incl. the user's own Light/Dark picks (Sepia /
                                  #   pure Black) (reads the page colour off screenshots)
scripts/check-image-viewer        # end to end on a simulator (SIM="iPhone Duo"): a single tap on Alice's
                                  #   cover picture is a plain centre tap, a double tap opens it full screen
                                  #   at the JPEG's own pixels: the whole width on the cover display, only
                                  #   the tapped page's half in book pose (right page and left page), and it
                                  #   closes; folding shut closes it too (reads the picture's extent off
                                  #   screenshots, OUT=/tmp/sheafs-image-viewer)
scripts/check-tabletop            # end to end on a simulator (SIM="iPhone Duo", tabletop): Pride halfway,
                                  #   lying and with a forward turn frozen at 0.1; the row where the page
                                  #   meets the block must read the same in both, with the edge line; that
                                  #   line is the pixel row of the MIDDLE of the system's fold and the folio's
                                  #   ink is in the fold's upper half (read off the screenshot); and
                                  #   the folios either side of the turn (`[flip] turn … folio X → Y`) must
                                  #   be Pride's PRINT pages (its NCX, read by Python) and never count
                                  #   back (Y = X or X + 1); NO_BUILD=1
scripts/check-page-numbers        # end to end on a simulator (SIM="iPhone Duo"): Pride (print page list) and
                                  #   Alice (none: synthetic) opened halfway on the cover display, unfolded,
                                  #   then at 27 pt on the spread, folded: the page holding the position must
                                  #   start at the `[goto]` offset and show ONE folio and "N of M" in all four
                                  #   (`[folio]` lines + screenshots, OUT=/tmp/sheafs-page-numbers); Pride's
                                  #   folio a print page and M its last, from the NCX by Python; NO_BUILD=1
scripts/check-watch-remote        # end to end on a simulator (SIM="iPhone Duo"), no watch needed: Pride
                                  #   halfway, `-SheafsWatchCommands status,next,next,previous,status` on
                                  #   the cover display and a spread; each turn must be the page FLIP, start
                                  #   from the page the watch was told and tell it the folio the leaf landed
                                  #   on (next may keep the folio, never go back); previous comes back to the
                                  #   page before; NO_BUILD=1
scripts/check-screen-awake        # end to end on a simulator (SIM="iPhone Duo"): the screen is held on while
                                  #   pages turn and let go 6 s (`-SheafsAwakeSeconds 6`) after the last one,
                                  #   held again on the next turn, never with the setting Off; read off
                                  #   SpringBoard's log (the value it received + its idle-timer decision),
                                  #   turns via `-SheafsWatchCommands` (OUT=/tmp/sheafs-screen-awake); NO_BUILD=1
scripts/check-folio-foot          # end to end on a simulator (SIM="iPhone Duo"): Pride halfway at 19 pt, read
                                  #   off the screenshots: in book pose each page's folio ink ends 10…24 pt
                                  #   above the bottom edge (it was 43), centred off the home indicator, the
                                  #   text below 605 pt and ≥ 19 lines a page (it was 18); on the cover display
                                  #   the folio stays above the 34 pt safe area (OUT=/tmp/sheafs-folio-foot); NO_BUILD=1
scripts/check-find-page           # end to end on a simulator (SIM="iPhone Duo"; needs Chrome): Find My Page reads
                                  #   "photos" of Pride's print pages (scripts/find-page-photos: slanted, a sliver of
                                  #   the facing page, an open book, turned a quarter) and must land on the print
                                  #   page the book's page list names (OUT=/tmp/sheafs-find-page); NO_BUILD=1
scripts/check-margins             # end to end on a simulator (SIM="iPhone Duo", open spread): Pride halfway,
                                  #   read off the screenshots: settings with the ONE old margin (24) migrate
                                  #   to the old build's exact page (`[folio]` pages and 405×597 text, ink
                                  #   columns 24…429 / 522…927 pt); Side margins 44 moves only the outer ink
                                  #   edges (20 pt), Gutter 12 only the inner ones (12 pt each); Top and
                                  #   bottom 60 moves the text in 24 pt, never the running heads' or folios'
                                  #   ink (OUT=/tmp/sheafs-margins); NO_BUILD=1
scripts/check-cover-chrome        # end to end on a simulator (SIM="iPhone Duo"): a centre tap brings the
                                  #   bars up and they STAY up 2.5 s later on the cover display (portrait) and
                                  #   the inner display (flat, book pose): `[chrome]` lines + the screenshots'
                                  #   progress-strip band (OUT=/tmp/sheafs-cover-chrome); NO_BUILD=1
scripts/check-ask-duo             # end to end on a simulator (SIM="iPhone Duo"; Apple Intelligence on this
                                  #   Mac): Ask BESIDE the book on the inner display (`[ask] presentation`,
                                  #   the page = the spread's right page, the right page's pixels unchanged,
                                  #   the left page gone), pages turning one at a time with it up, the
                                  #   selection menu's Ask landing beside, two turns in the pane in the saved
                                  #   history's order (the JSON on disk), fold shut → floating / open →
                                  #   beside with the same position and turns, a centre tap: bars beside,
                                  #   closes Ask on the cover (OUT=/tmp/sheafs-ask-duo); NO_BUILD=1
scripts/check-ask-keyboard        # end to end on a simulator (SIM="iPhone Duo"; Apple Intelligence on this
                                  #   Mac): Ask's KEYBOARD never moves the book. The keyboard up (UIKit's
                                  #   frame) through book pose → flat, on the cover, and unfolding; Ask
                                  #   closed with it up: every `[layout]` line keeps the no-Ask reference's
                                  #   page heights, the spread/cover page is the reference's pixels, text
                                  #   below the keyboard's old top after folding and unfolding
                                  #   (OUT=/tmp/sheafs-ask-keyboard); NO_BUILD=1
scripts/check-ask-motion          # end to end on a simulator (SIM="iPhone Duo"; needs ffmpeg, not Apple
                                  #   Intelligence): RECORDS the inner display while Ask opens and closes
                                  #   beside the book and checks every frame against the spread before it:
                                  #   from the toolbar the right page never changes and the pane sweeps in
                                  #   and out from the left edge over a left page still in view; for a
                                  #   passage on the left page that page slides right as one piece (right
                                  #   page pushed off ahead of it, no overshoot) and back on closing; the
                                  #   window ends as the spread (OUT=/tmp/sheafs-ask-motion); NO_BUILD=1
scripts/check-orientation         # end to end, the Duo simulator THEN an iPhone one (SIM_PHONE="iPhone 17"),
                                  #   one booted at a time (the Duo goes down before the iPhone boots; turns
                                  #   wait for their console line, re-sent if lost under load): the Orientation
                                  #   setting (Follow Device + tap-to-rotate 90° CW through 0°/90°/180°/270°).
                                  #   Duo: Follow Device turns (control); Upright held sideways both ways = the
                                  #   upright spread turned (same pages, `[folio]`, the system's own spread fold),
                                  #   90° CW held upright = the tall page turned, the cover stays anchored and
                                  #   turns the reader 90° CW (with Quick Appearance open), and `-SheafsRotate 4`
                                  #   steps live 0° → 90° → 180° → 270° → 0° (verified by head/folio inversion
                                  #   and 180° pixel-flip overlap). iPhone: Upright held stays portrait, live
                                  #   `-SheafsRotate 4` steps 0° → 90° → 180° → 270° → 0° with ZERO UIKit scene
                                  #   spins, and 180° stays flipped sideways. Text across vs down is read off ink
                                  #   row/column bands (OUT=/tmp/sheafs-orientation); NO_BUILD=1
scripts/check-volume-device       # on the PHONE (unlocked; DEVICE=<udid>, BOOK=<title>, APP=<built .app> or
                                  #   ASC_KEY_* to build): probes the volume one step at a time like presses
                                  #   and asserts each read, turned the right way (landed location) and was
                                  #   put back (the system reported the reference again); the simulator can't
scripts/screenshots [duo|iphone|ipad]  # App Store screenshots: every Duo pose on "iPhone Duo" (Sheafs is
                                  #   reinstalled there), portrait on "Sheafs Shots iPhone"/"iPad" (made if missing) → OUT=/tmp/sheafs-
                                  #   screenshots/{duo-inner,duo-cover,iphone,ipad}/; fresh install, Standard
                                  #   Ebooks books (CC0, cached); fails unless each shot is App Store Connect's
                                  #   size for its display, the hinge reads back, the `[layout]` line shows the
                                  #   pose and the frame has ink. Ask shots (Jane Eyre) need Apple Intelligence
                                  #   on this Mac and fail unless the model answered with passages (answer kept
                                  #   as <shot>.ask.txt); markup/highlights/catalog shots use the DEBUG hooks
                                  #   below. NO_BUILD=1 reuses the last build. iPhone/iPad
                                  #   need `scripts/screenshots prepare` (the iOS 27.0 runtime, 8 GB on the SSD,
                                  #   refused under 12 GB free) and an app whose minimum is 27.0;
                                  #   `scripts/screenshots teardown` deletes those simulators and that runtime
scripts/marketing                 # App Store marketing tiles from those shots: marketing/tiles.json (copy
                                  #   voices, tiles per device) × marketing/styles/*.css, rendered by headless
                                  #   Chrome at the exact App Store sizes → OUT=/tmp/sheafs-marketing (index.html,
                                  #   sheet-<device>.png). Fails on a wrong size, an alpha channel, copy that
                                  #   overflows or is covered, or a screenshot that fails to load (cyan frame:
                                  #   RAW/OUT are made absolute, a relative file:// URL once left every device
                                  #   an empty frame and passed; --selftest proves it fails); missing shots use
                                  #   a STANDIN- tile; --final refuses them. A tile's "width" shrinks its device.
                                  #   --export DIR (one --style, one --voice) writes tiles.json's `sets` in upload
                                  #   order as DIR/<ASC display type>/NN-<tile>.png; the committed upload set
                                  #   is marketing/screenshots/ (final/, raw/, README.md says how to remake it).
                                  #   The watch tile (layout "watch", 2nd on iPhone and Duo) lays the COMMITTED
                                  #   watch screen raw/watch/watch-remote-pride.png ("136 of 705"; nothing shoots
                                  #   it) in front of the phone; the `-watch` phone shots fail unless the reader
                                  #   is on that page. The Apple Watch sets are `plain:` entries, copied as is
scripts/check-store-screenshots   # final/ against App Store Connect, READ-ONLY (asc + ffmpeg): each set's
                                  #   count and order, each screenshot the same file (upload MD5), the same
                                  #   pixels (Apple's full-size copy, decoded) or DIFFERS with the box; non-zero
                                  #   exit on any difference. App Store review also needs a WATCH_SERIES_3
                                  #   (312×390) set since the watch app ships; `asc validate` doesn't say so
cd Packages/SheafsKit && swift test            # the core package, on the Mac, ~1 s
xcodebuild -project Sheafs.xcodeproj -scheme Sheafs -destination 'platform=iOS Simulator,name=iPhone Duo' build
scripts/release                   # fallback only (Xcode Cloud ships, below): archive + upload with an API key
                                  #   (ASC_KEY_PATH/ASC_KEY_ID/ASC_ISSUER_ID; build = commit count,
                                  #   refuses a dirty tree; --no-upload archives and checks only)
scripts/hinge/hinge 110           # fold the booted Duo simulator (0 closed … 180 flat); `get` reads it
                                  #   back from CoreMotion (private CMAngleManager; Xcode 27.2 dropped
                                  #   `devicectl device motion hinge-angle`)
scripts/gen-symbol [preview.svg]  # redraws the control's icon (SheafsWidget/…/sheafs.symbolset/sheafs.svg);
                                  #   a uv script (shapely); commit the SVG, the build validates it
scripts/gen-icon [--preview DIR]  # redraws the APP icon (AppIcon.appiconset: light, dark, tinted 1024s) and
                                  #   the site's icons (docs/assets: 256, 180, 64) from the SAME drawing
                                  #   (scripts/sheafs_mark.py) as SVG rendered by headless Chrome; commit the PNGs
scripts/check-icon [--selftest]   # reads those PNGs back against the drawing (part of scripts/check step 2)
scripts/hinge/hinge orient ll     # turn it: portrait | landscape-left (ll) | landscape-right (lr) | faceup…
                                  #   device landscape = inner display portrait; + a part fold = tabletop
xcrun simctl io <udid> screenshot --display=primary-1 out.png   # inner display (`primary` = cover)
```
`Sheafs.xcodeproj` and `Sheafs/Generated/Info.plist` are generated from `project.yml`; never edit
them, re-run `xcodegen generate` after adding files. Screenshots cannot be written to the external
volume by `simctl` (permission error) — write them under `/tmp` or the scratchpad.

**Shipping:** Xcode Cloud archives every merge to `main` and hands it to TestFlight.
`ci_scripts/ci_post_clone.sh` runs XcodeGen in the cloud (the project is git-ignored) and writes
`Config/Signing.xcconfig` from `CI_TEAM_ID`; the Sheafs target's `scheme:` in `project.yml` exists
so the scheme is SHARED, which Xcode Cloud needs (don't remove it). Xcode Cloud numbers the builds
itself, so don't also upload with `scripts/release` for the same version: the numbers collide.

Launch arguments: `-SheafsOpen <title fragment>` opens the first matching library book at launch;
`-SheafsCatalogURL <url> [-SheafsCatalogName <name>]` adds an OPDS catalog once (keeps keys out of
typed text and transcripts: build the URL in a shell variable);
`-SheafsGoTo <contents title | 0…1>` (with `-SheafsOpen`) moves to a contents entry (exact title, else
the first containing it) or to the paragraph at that fraction of the book that follows another paragraph
(a full spread, no orphaned heading), without a "Back to page N" trail;
`-SheafsAppearance quick|full` (with `-SheafsOpen`) opens the quick appearance panel or the detailed
sheet once the book is ready; `margins` opens the panel on its margins page, `full-margins` the sheet
scrolled to its Margins section.
`-SheafsThemeSwitch paper|sepia|night|system` (with `-SheafsOpen`) switches the theme 5 s after the
book is ready, as tapping its swatch would; `-SheafsOrientationSwitch device|portrait|landscape|landscapeRight|portraitUpsideDown|landscapeLeft`
the same for the Orientation setting, and `-SheafsRotate <n> [-SheafsRotateGap <s>]` taps Rotate 90°
Clockwise `n` times starting 6 s after open (`[orientation]` lines on stdout and in the unified log,
category `orientation`: the scene's moves, the mask UIKit was given, and `reader laid out as X turned N°`).
`-SheafsSearch <text> [-SheafsSearchPick <n> [-SheafsSearchBack YES]]` (with `-SheafsOpen`) opens the
search sheet with `text` searched; with a pick it then takes the n-th result (1-based) as a tap would:
the jump and the painted hits, no taps needed (`[search] …` lines on stdout); with Back it then taps
"Back to page N" 3 s later, which must clear the hits.
`-SheafsFindPage <image file>|camera` (with `-SheafsOpen`) opens Find My Page and reads that photo, as
choosing it would (`[find-page] …` lines); `camera` only opens it (a simulator has no camera).
`-SheafsBookmark toggle|jump` (with `-SheafsOpen`, once the page is laid out) toggles the bookmark on
the page at the position, or `jump(to:)`s to the book's first bookmark (leaving a "Back to page N"
trail); `-SheafsContents contents|bookmarks|notes` opens the contents sheet on that segment.
`-SheafsOpenImage <n>` (with `-SheafsOpen`) moves to the book's nth picture (1-based, reading order)
and, once its page is up, single-taps its middle (`PagerController.tap(at:)`, the single-tap
recognizer's action) and then double-taps it (`doubleTap(at:)`, the double-tap recognizer's action,
behind the same `acceptsDoubleTap` its `shouldReceive` uses; not the recognizers' timing);
`-SheafsOpenImageSide left` puts the picture's page on the left of a spread; `-SheafsCloseImageAfter
<s>` closes the viewer that long after, as ✕ does. The app prints `[tap] at … → center`,
`[image] double tap at …`, `[image] viewer shown … pixels=WxH … viewport=…` and `[image] viewer closed`.
`-SheafsFlipAuto forward|back
-SheafsFlipFreeze <0…1> [-SheafsFlipGrab <0…1 down the page>]` starts one page flip on its own
once the book is up and holds it at that amount, so `simctl io … screenshot` can catch the leaf
mid-air (the next tap lands it).
`-SheafsAwakeSeconds <n>` replaces the "Keep screen awake" window (minutes) with n seconds while a
book is open, so the screen's release shows in seconds; the reader prints `[awake]` lines (also in the
unified log, category `awake`): each activity, and each hold/release with UIKit's flag read back.
`-SheafsTapCenter <s>` (with `-SheafsOpen`) taps the middle of the window that long after the page is
up, through `PagerController.tap(at:)` (the single-tap recognizer's action), and prints `[chrome] 2.5 s
after the centre tap the bars are UP|DOWN`. Whatever shows or hides the bars on its own account (the
centre tap, a page move, a new window with the bars up) prints a `[chrome]` line (also in the unified
log, category `reader`): on the phone, that says what hid them.
`-SheafsSelect <0…1>` (with `-SheafsOpen`) selects the sentence at that fraction of the reading
position's page (`-SheafsSelectPage left`: a spread's left page) 1 s (`-SheafsSelectAfter <s>`) after
the book is up and opens the selection menu, as a long press would (simctl
cannot long-press); `-SheafsSelectThen share` then taps Share, so the share sheet can be screenshotted,
and `-SheafsSelectThen ask` taps Ask (if the menu offers it; `[select] menu: …` lists the items), which
prints `[ask] subject … attached=… text="…"`; `-SheafsAskSubjectSend YES` then sends the default
question and prints the answer as `[ask]` lines.
`-SheafsInputDebug` (alone or with any value but NO/0/false; read from the arguments, since a bare flag
has no value in the defaults) opens the Input Debug screen at launch (`[input] …` lines on stdout). On a
phone it is HIDDEN: Settings → About, tap the Version row 5 times and an "Input Debug" row appears
under Volume Button Log, for good (`UserDefaults` `SheafsInputDebugRevealed`).
DEBUG builds only, for the App Store shots (`Reader/ScreenshotDemo.swift`): `-SheafsHighlightDemo
"<phrase>|<phrase>…"` (with `-SheafsOpen`) highlights the first place in the book each phrase occurs,
through the highlight colours, via the menu's own `add` (`-SheafsHighlightNote <text>` notes the first);
`-SheafsMarkupDemo "page=<phrase>|underline=<phrase>|circle=<phrase>|bracket=<phrase>|note=yes!"` puts
the first phrase at the top of the (right-hand) page, starts markup, draws hand-like strokes made from
the text's geometry onto the REAL canvases and ends markup like Done, so `MarkupSession.commit` anchors
and saves them as any drawing (`-SheafsMarkupStay YES` leaves markup up; `[demo] …` lines; the hand
only writes y, e, s, !); `-SheafsBrowse <catalog name>` opens the Catalogs tab on that catalog.
`xcrun simctl openurl <udid> "sheafs://open?book=<uuid>"` is the widget's tap (the simulator asks
"Open in Sheafs?" first; a real widget tap doesn't). `simctl get_app_container <udid>
io.sheafs.reader group.io.sheafs.reader` is the folder the widget reads.
Dropping `.epub` files into the app's Documents folder (`xcrun simctl get_app_container <udid>
io.sheafs.reader data`/Documents) imports them on the next launch or foreground.

Running on a real Duo, headless: the same `xcodebuild` with `-destination 'platform=iOS,id=<udid>'`,
`-allowProvisioningUpdates -allowProvisioningDeviceRegistration` and an App Store Connect API key
(`-authenticationKeyPath/-authenticationKeyID/-authenticationKeyIssuerID`), then `xcrun devicectl
device install app --device <udid> <Build/Products/Debug-iphoneos/Sheafs.app>`. `xcrun devicectl
device process launch --console --device <udid> io.sheafs.reader` streams the app's `print` output:
the reader logs a `[layout] …` line (size, safe area, regions, page frames) on every geometry change,
a `[folio] shown|landed pages=[spine:first=folio …] strip="…" text=WxH font=N` line for every spread
it shows (`PagerController.logFolios`) and `[pages] pageList|synthetic: …` once per book opened,
and `GeometryProbe` logs the raw reserved regions. The simulator is not the device for reserved
regions (see Duo behaviour below), so check layout changes on the phone.

## Architecture

- `Packages/SheafsKit` (Foundation + Compression + CryptoKit; builds on macOS so tests are fast):
  - `Zip/ZipArchive` — read-only ZIP (ZIP64, data descriptors, CRC-verified raw DEFLATE via Compression).
  - `EPUB/EPUBBook` — container.xml → OPF (metadata incl. calibre/EPUB3 series, manifest, full spine,
    cover) → TOC (EPUB3 nav first, NCX fallback) and PAGE LIST (`EPUB/PageList`: the nav's
    `epub:type="page-list"`, else the NCX's `<pageList>`, unresolved `PageListEntry`s, the print
    edition's page markers). `EPUBPath.resolve/split` for hrefs. Lenient XML retry through an
    entity sanitizer.
  - `Text/ReferencePages` — the BOOK's page numbers, for the folio and "N of M" (Duo section
    below): the page list resolved to (spine, UTF-16 offset) through `Chapter.anchorOffsets`
    (every element id, the offsets contract), labels as given minus ONE enclosing pair of
    brackets (Gutenberg writes "{475}"); else SYNTHETIC, a page per 1,024 units of each chapter's
    converted text, every spine item a new page (at least one), numbered 1… (Adobe RMSDK /
    Readium's convention, on our text, so no typesetting). 🔴 A page list is used only if ≥ 90 %
    of its labelled entries (and ≥ 2) resolve and no resolved entry lies before the previous one
    (equal is fine: a blank page); otherwise synthetic, with `rejection` saying why (logged as
    `[pages] …` on open). `page(spineIndex:offset:)` = the last page starting at or before it,
    nil before the first marker. `total` (M) = the highest whole-number label (roman front
    matter doesn't count), else the entry count; synthetic: the page count.
    `ReferencePagesTests`: `epub-reference.json` (`scripts/gen_epub_reference.py`) records each
    fixture's page list and the first words of body text after each target, and all 453 of
    Pride's print pages must resolve to exactly that text.
  - `Text/XHTMLConverter` → `Chapter` of `Block`s (`Block.swift` is the contract). Tolerant hand-rolled
    tokenizer, NOT XMLParser. Every block records a CREngine `elementPath` (`/body/section[1]/p[3]`,
    1-based among same-tag siblings, void elements don't count) — the exact algorithm validated
    against real KOReader/CrossPoint device pointers; `scripts/gen_chapter_reference.py` is the
    Python twin. 🔴 Offsets contract: block text + "\n" per block, UTF-16 units, images and rules are
    exactly one U+FFFC; the app's `Typesetter` must (and does) produce an attributed string of the
    same length so a `textOffset` is an `NSAttributedString` index. `SheafsTests` pins it.
    The publisher's CSS (`Text/Stylesheet`): the head's `<link rel="stylesheet">`s (through a
    `StylesheetLibrary`, which reads and parses each zip path ONCE per book, single-flight under a
    per-file lock even while `BookSession` converts chapters in parallel, and follows `@import`)
    and `<style>` blocks (`<![CDATA[`/`<!--` wrappers stripped), in document order; a `media`
    attribute must be absent, `all` or `screen`. Selectors are tag/`.class`/`#id`/`*` compounds
    with descendant and child chains; a selector with anything else (pseudo-classes and -elements,
    attribute selectors, `+`/`~`) is dropped WHOLE, so `p::first-letter` never styles the paragraph.
    🔴 Rules inside `@supports` ALWAYS apply and inside `@media` when the query is absent, `all` or
    `screen` (not `print`, not feature queries): Standard Ebooks' core.css hides the title page's
    h1/p and the imprint/colophon h2 with `display:none` for ADE and shows them again inside
    `@supports(font-size: 0)`; honouring only the hide lost every SE title page. Other at-rule
    blocks (`@font-face`, `@page`) are skipped. Cascade: the tag's own style (`em` italic, `b`/`dt`
    bold: the user-agent sheet) first, then specificity and source order, then the `style`
    attribute, then `!important` (also `! important`); declarations on `html` reach `body`. Applied
    where the frame is built (`ChapterBuilder.cssProperties`), semantics only:
    italic/bold/small caps/underline/strike, ON and OFF (`font-style: normal` un-italicises an
    `<em>`); `vertical-align: super`/`sub` add raising, and `baseline` NEVER takes a `sup`/`sub`
    tag's away (normalize.css sets it on every `sup` and raises with `position`); center/right
    alignment; `display: none`, which skips the content like `hidden` while the element and its
    children still take their path steps (CREngine counts them) and their ids still record anchors
    at the offset where they stand (a note in a hidden `aside` doesn't fall back to offset 0).
    Small caps that replace the markup's bold (SE's `b, strong { font-variant: small-caps;
    font-weight: normal }`) carry `InlineStyle.boldAsSmallCaps`: `Typesetter.hasSmallCaps` reads
    the face's features, and Georgia, Palatino, Charter and Athelas have none, so there the
    run is drawn BOLD instead of vanishing into plain roman (`FontTests` records each family). 🔴
    `text-align: justify`/`left` (and `align="justify"`) read as `.natural`: justification is the
    reader's setting, and `Typesetter` justifies a `.justified` block whatever it says. Not read:
    colours, fonts, sizes, margins, text-indent, `text-transform` (it would change the text
    length); not supported: `text-decoration` propagation (a descendant's `none` does remove an
    ancestor's underline here, unlike a browser) and `@import` inside a `<style>` block.
    Hidden content shifts offsets, so positions and highlights saved before stylesheets were
    honoured are RE-ANCHORED on open (`Text/ChapterPositions`): the reading position follows
    `book.xpointer` when it names a block of the same chapter at another offset, and a highlight
    whose offsets no longer hold its quoted `text` moves to where its start/end pointers say, if
    the text is there (`BookSession.reanchor`, logged; else left alone); bookmarks follow their
    `xpointer` like the position. `StylesheetTests`,
    `ChapterPositionsTests`; `ChapterReferenceTests` runs every fixture chapter with and without
    its stylesheets against the Python reference.
    A `<table>` is ONE `.table(TableContent)` block: rows (each with its `tr`'s CREngine path) of
    cells (own runs, `th`/`thead` header flag, colspan, cell alignment), plus the caption. 🔴 Its
    text is one U+FFFC PER ROW plus one for the caption, joined by U+2028 (`objectText`; row k at
    offset 2k), NOT one U+FFFC for the whole table: each row is then its own line, so pagination
    breaks between rows and a 100-row list of illustrations is not cut at one page. The cell text is
    NOT in the plain text. Find-in-book searches it anyway: `FoldedText` folds each row's text
    (and the caption's) onto that row's ONE object character, so a hit in a table is that
    character, several hits in a row are several hits on it, and the snippet is the row's text.
    A selection or highlight there covers whole rows, and is QUOTED as the rows' text: `Chapter.displayText(in:)` / `TableContent.plainText`,
    used by the selection's text, Copy, Look Up, quote sharing, the highlight's `text`, the
    export, footnotes, bookmark labels and `PageView.accessibilityLabel`). Positions resolve to rows: `Chapter.pointer(at:)` gives a row's
    `tr` path with no `text()` offset, `Chapter.offset(of:exact:near:)` maps a pointer into a row or
    cell back onto its row, exactly (`near` picks the part of a row an image split;
    `BookSession.location(for:near:)`); re-anchoring compares a highlight's quote with
    `displayText` too, so highlights over rows re-anchor like any other. 🔴 Not every `<table>` is a table:
    `TableShape` (the converter holds a table's tokens back until its end tag, decides, replays)
    FLATTENS it into ordinary blocks, the old behaviour (a row of plain cells = one paragraph,
    cells joined by an em space; headings/paragraphs in cells = their own blocks), when a cell
    holds a heading, list, blockquote or `pre`, two or more paragraphs (`p`, or `div` with text;
    ONE `<p>` per cell is what calibre writes and stays a table), more than 600 non-space
    characters, or when the table has a single column. That is what LAYOUT tables need: as one
    row they'd be cut at the page and every anchor in them would resolve to the row. Blocks in a
    cell become U+2028 lines, a nested table flattens into its cell, cells outside any `tr` make
    one row, an image in a cell splits the table around it (both parts keep the table path; rows
    left with only empty cells are dropped and the rest of the split row carries on in its column,
    `Row.firstColumn`). The Python twin records tables too (`tables` per document, plus the loose
    `Fixtures/table-chapter.xhtml` and `table-shapes.xhtml`), makes the same flatten decision
    (`TableDecider`, two passes) and counts a `<p>` as a paragraph only outside kept tables;
    `TableTests` compares them with whitespace runs normalised, nothing looser.
  - `Text/XPointer` — `/body/DocFragment[N]/body/…/p[K]/text()[k].off` parse/serialize (N 1-based
    over the FULL spine). We always serialize with indices (CrossPoint style); parsing tolerates
    missing `[1]`.
  - `Companion/` — the reading companion's lookup (Ask, below), no model in it: `ReadSoFar` is 🔴 the
    spoiler wall: the text before a `ReadingLimit` cut into `Passage`s (paragraphs gathered to ~700
    UTF-16 units, headings start one, long paragraphs split at sentences, a block over the limit cut
    to the last whole word before it); `PassageIndex` (BM25 over folded words, plus proper names
    found mid-sentence, one- and two-word; `presentTerms` keeps only search words the read text has;
    first/last mentions); `AskContextBuilder` fills a character budget (a fifth for the passages just
    before the limit, then each term's first and last mention and the best matches, then chapter
    summaries latest first, then more matches) and ignores summaries at or past the limit's chapter;
    `RecapPlan` cuts a chapter into parts for summarising and keys a summary to the chapter's text.
    `AskSubject` is a passage the reader picked (the selection menu's Ask): 🔴 `text(in:limit:)` is
    the spoiler wall for it, its display text up to the limit only (cut back to a whole word, nil
    if it starts at or past it), cleaned like a passage, at most 1200 units.
    `CompanionTests`. `AnswerMarkdown` parses an ANSWER's markdown (models write it; the hub's too)
    into blocks of styled runs for the pane (`AskAnswerText`): paragraphs (a single line break stays
    a break), "-"/"*"/"+"/"•" bullets and "1."/"1)" items nested by indent, "#" headings, "> "
    quotes, rules dropped; `**bold**`, `*italic*`, `_x_` (not inside a word), `***both***`,
    `` `code` ``, escapes; a mark with no partner stays as typed. 🔴 `streaming:` the end of an
    answer still arriving never shows a mark raw that later turns into style: an opened emphasis
    styles what has come, a mark at the very end and a last line that is only a marker ("1.",
    "-", "##") wait for the next characters. `AnswerMarkdownTests` replays two real on-device
    answers one character at a time and requires every prefix to show the start of the final
    answer, character, style and block.
  - `Text/BookSearch` — find-in-book. `BookSearchIndex(chapters:)` folds each chapter's text ONCE
    (case, diacritics, width, NFKC, curly → straight quotes, whitespace runs → one space, soft
    hyphens and other default-ignorables dropped; one character at a time, the query the same way)
    into UTF-16 units mapped back to the original character's range, then every search is a scan.
    A `SearchHit` is `spineIndex` + a UTF-16 `range` in the chapter plain text (the position and
    highlight contract), always whole grapheme clusters; matches never cross blocks; `snippet(for:)`
    gives whole words either side. `BookSearchTests` pins hits against per-chapter counts Python
    made from the raw XHTML and against non-BMP/combining/ß cases.
  - `Text/PageFinder` + `Text/PageColumns` — Find My Page: where the text recognised in a photo of a
    PRINTED page is in the book. `PageColumns` levels the slanted lines and cuts them at the gutter (a
    place across that hardly a line crosses). `PageFinder` cuts book and photo into folded words
    (`PageWords`: letters and digits, no apostrophes, a CJK character a word), joins line-end hyphens
    when the book has the whole word, looks up every run of THREE words, takes the page-long stretch
    holding the most (a run weighs 1 / how often the book has it), and there the longest chain going
    forward in both at one pace: its start is the page's start, its length the evidence. `.found` needs
    8 runs and twice any other place, else `.unsure` lists places. Both pages of an open book → the
    LEFT one; a sliver (under a third of the evidence) doesn't count. `PageFinderTests` finds Pride's
    print pages, by its page list, with up to 15 % of the words misread, and none of them in Alice.
  - `OPDS/` — Atom OPDS 1.2 parser (+ OpenSearch), `OPDSClient` (pre-emptive Basic auth, streaming
    download), `CatalogCopy` (what the library keeps of a downloaded entry: its Atom id, link and
    `updated`; `OPDSEntry.matches` finds the book by id, else link, else a `urn:uuid:` that is a whole
    segment of both paths, so a file the server renamed is still the same book; `isNewer(than:)` is
    the entry's `updated` past the copy's, or past `addedAt` for books from before; `CatalogShelf`
    indexes the library for a feed page; `CatalogCopyTests`). `KOSync/` — the vanilla KOReader sync protocol; `PartialMD5` is the document key
    (offsets 0, 1 KiB, 4 KiB … 1 GiB; 🔴 the i = −1 read is at offset 0, not 256, matching KOReader's
    32-bit shift — pinned against an independent Python digest, `2d54ce2c…` for hub-fixture.epub).
- `docs/` — the marketing site, plain HTML + one stylesheet, no JavaScript, no build step. GitHub
  Pages serves it from `main` (`/docs`), so a merge publishes it. Paths are RELATIVE (the site lives
  under `/sheafs/`), `.nojekyll` keeps Jekyll off it, and `assets/shots/*.png` are the raw
  screenshots in device frames, made by `scripts/site-shots` (which imports `scripts/marketing` for
  the frames and `marketing/base.css` for the layouts; never edit the PNGs by hand, re-run it). The
  headlines are HTML, in the App Store listing's casual voice; `scripts/check-site` holds its counts
  to the code and the shots to the script's list.
- `Sheafs/` (app, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, Swift 6 strict):
  - `App/` — `SheafsApp` (SwiftData container, environment objects, open-in, Documents import),
    `RootView` (tabs Library / Catalogs / Settings; the reader is a `fullScreenCover`).
  - `Library/` — `Models` (SwiftData `Book`: position = `spineIndex` + `textOffset` + `xpointer` +
    `progress`; `Catalog`), `Annotations` (SwiftData `Annotation`: a highlight = `bookID` +
    `spineIndex` + `startOffset`/`endOffset` in the SAME UTF-16 chapter offsets as the position,
    plus the CREngine pointers of both ends, the quoted `text`, a `note`, a `HighlightColor` and
    `isUnderline`; keyed by book id, not a relationship, so `LibraryStore.delete(book)` deletes them
    by hand; `AnnotationExport.markdown` for sharing a book's notes, `AnnotationExport.quote` for one
    selection: the text, a newline, `— Author, Title, Chapter`; both credit the book through
    `AnnotationExport.Credit`, so they can't drift; only the quote's attribution drops a chapter
    named like the book, the Markdown still heads it: a collection named after a later story;
    the Markdown ends with a "## Bookmarks" list), `Bookmarks` (SwiftData `Bookmark`: `bookID` + `spineIndex` + `textOffset` of the FIRST
    character of the page holding the position (the right page of a spread) + its `xpointer` + a
    `label` (the page's first words, `Bookmark.label`) + `createdAt`; keyed by book id like
    `Annotation`, deleted by hand with the book; the anchor is an offset, NEVER a page number:
    `PaginatedChapter.bookmarks(_:onPage:)` puts one on whichever page's range holds it, so it
    survives text-size changes, `BookmarkTests`), `LibraryStore` (files in Application
    Support/Books/<uuid>.epub, covers in Covers/<uuid>.jpg, import = copy + parse + partial MD5 +
    thumbnail, dedupe by partial MD5; `replaceFile(of:with:)` swaps a book's file IN PLACE (same
    id, so position, highlights and bookmarks stay; title, author, cover and partial MD5 become the
    new file's; refuses another book's bytes; `CatalogUpdateTests` with `alice-epub3-edited.epub`, a
    new cover and title made by a server-side editor, chapters byte-identical); `remember(_:link:…)`
    ties a book to its catalog entry; `annotations(for:)`/`bookmarks(for:)`/`add`/`delete`), `LibraryView` (cover grid;
    even column count when a fold is present, per the Duo HIG).
  - `Reader/` — `BookSession` (loads the EPUB and converts every chapter in a detached task; caches
    typeset+paginated chapters per style/page size; position ↔ progress ↔ xpointer ↔ TOC/href),
    `Typesetter` (Block → NSAttributedString with the user's fonts; a table block becomes one
    `TableRowAttachment` per row/caption, laid out by `TableLayout`: columns sized to content
    within the page width, too-wide tables scaled down and RE-MEASURED at each scale until they
    fit (type doesn't narrow in proportion; the search re-measures only each column's widest cells,
    then the whole table once); below 0.6 the WIDEST columns are cut to one level (`levelled`), so
    short words never break, cells in the reader's font at
    90 %, header bold, light rules, caption beneath; a row never exceeds the page minus the
    spacing around the table: a taller one is set smaller (to half size), only then cut. CoreText
    measuring, each distinct cell string once per scale (`TableLayout.Measurer`), run attributes
    and fonts made once per style and size (`CellStyler`); rows render lazily in `image(forBounds:…)` at the drawing context's scale,
    so nothing is cached and a style change re-typesets them with the rest; a 1 pt filler font and
    zero line spacing make the rows abut; links in cells are hit-tested through
    `PageView.tableLink` → `PaginatedChapter.attachmentFrame`; `TableLayoutTests`), `Paginator` (`PaginatedChapter`:
    one TextKit 1 `NSLayoutManager`, one `NSTextContainer` per page, drawn by `PageView`),
    `ReaderPager` (`UIPageViewController` .scroll whose units are spreads of 1–2 pages;
    tap zones turn pages, centre tap toggles chrome, link and highlight hit-testing; DOUBLE-TAP a
    picture to open it (Kindle's convention; a single tap on a picture does what it does anywhere):
    `PaginatedChapter.images(onPage:)` gives each attachment's character, `src` and drawn rect (its
    cell on the baseline; a missing picture's placeholder is not tagged, so it is plain text). 🔴 The
    double-tap recognizer's `shouldReceive` takes only touches ON a picture of the spread on screen
    (no selection, no turn in flight) and the single tap `require(toFail:)`s it, so the 0.3 s wait
    for a second tap happens only when the first lands on a picture; never let it take other touches.
    A double tap becomes `ReaderTap.image` with the page's window frame, and `ReaderView` overlays `ImageViewer`
    (`ImageViewer.swift`: the picture at its own resolution from `BookSession.fullImage`, not the
    page's downsampled attachment, in a zooming `UIScrollView` 1–4×, double-tap zoom, swipe down or ✕,
    the alt text as caption, Share; the page colour behind it, so the forced scheme holds). 🔴 Over a
    VERTICAL fold (flat or book pose, like the spread) the viewer keeps to the HALF of the window on
    the tapped page's side (`ImageViewerLayout.viewport`), never across the hinge; over an active
    horizontal fold (tabletop) the upper half; else the whole window. A display change that moves
    that viewport (fold, unfold, rotation, tabletop; not book pose ↔ flat) closes the viewer, since
    the tapped page's side is stale. Its buttons and caption keep clear of `CoverCamera` like the
    running head; `ImageViewerTests`, `scripts/check-image-viewer`; text
    SELECTION: a long press selects the word under the finger and grows by words while it moves,
    two `SelectionHandleView`s then adjust it by characters, the system magnifier over the line being
    selected while the finger is down in either (`SelectionLoupe`, a `UITextLoupeSession`: UIKit shows
    one by itself only in its own text views), a `UIEditMenuInteraction` offers
    Highlight / Note / Ask (Ask About the Book on and available, `Reader/Ask/` below) / Color /
    Copy / Share / Look Up; the selection lives in `PagerController`, the
    spread only provides geometry and the `PageView`s draw it; a tap, a page turn or a layout
    change clears it. 🔴 iOS 27 adds its OWN Ask Siri item to the menu (UIKit puts it into every
    edit menu, whatever the delegate returns; the simulator has no Siri and never shows it), and
    it reads the selected text from the window's FIRST RESPONDER, and only from a `UITextInput`
    (`selectedTextRange` → `text(in:)`, UIKit 27.1's `_intelligentAssistantTextSelectionContext`).
    With the pager itself first responder Siri opened with an empty prompt, so while the menu is up
    `SelectionTextInput` is: a read-only `UITextInput` view over the selection whose whole text is
    the selected text as Copy quotes it, empty `inputView` (no keyboard), not editable, no touches;
    clearing the selection hands first responder back to the pager. `SelectionTextInputTests` asks
    UIKit's own lookup on a real pager in a window, and fails if UIKit drops that method. That
    alone was still reported to give Siri nothing on a phone, so the pager's view also takes Apple's
    documented route: `appEntityUIElementProvider` answers with the selection as a `PassageEntity`
    (selected, `Transferable` as plain text; `OfferedPassages` keeps the last 8 so Siri can resolve
    one after the selection clears). Category `siri` in the unified log says which of view, query
    and export the system called; only a device can show it),
    `AnnotationViews` (`AnnotationEditorView`: colour, underline, note, show in
    book, delete; `NotesListView`: the Notes segment of the contents sheet, share as Markdown),
    `BookSearchView` (`BookSearchModel`, owned by `ReaderView` for the reader's life: builds the
    index detached on first open, searches debounced 250 ms off the main actor, each cancelling the
    last, lists the first 500 hits grouped by chapter with counts; reached from the toolbar's
    More menu, the contents sheet and the tabletop deck. A result jumps through `jump(to:)`
    (so it leaves a "Back to page N" stop) to `BookSession.pageStart(showing:inSpine:)`: the page
    holding the hit, a chapter not laid out yet being laid out anchored at the hit's PARAGRAPH,
    not the hit, so the page isn't cut mid-line; the query's hits in that chapter become
    `HighlightMark`s with `isFound` (orange band under the glyphs, not tappable) until the next
    page turn, tap, jump or back (`show()` never reports a location change, so `jump(to:)` and
    `goBack()` clear them by hand); `FindInBookTests`),
    `QuoteShare` (Share in the menu: `UIActivityViewController` with its popover source at the selection (on
    the Duo, iOS 27 shows a centred card on both displays anyway); items are the quote text and a `QuoteCard` image, 1080 pt at scale 1 in the
    palette's page colour and the reader's font, as tall as the text up to 9:16 where TextKit ends
    the text with an ellipsis, on the card only (TextKit draws one only when the last kept line runs
    on in its paragraph; a cut at a paragraph's end gets "…" appended by hand); text-first targets
    (Messages, Mail, Notes, Reminders, Copy) get the text alone; the item sources are
    `nonisolated` (UIKit may ask for items off the main thread); the sheet's header is `LPLinkMetadata` (the card as icon, the book as
    title; without it a blank placeholder); Save Image needs `NSPhotoLibraryAddUsageDescription`
    in `project.yml` or the system leaves it out; Share clears the selection like Copy; the share
    sheet and Look Up (`LookUpController`, which reports its dismissal) are UIKit sheets SwiftUI
    can't see, so the pager reports them (`onSystemSheet`) and `volumeButtonsArmed` disarms the
    volume buttons while one is up;
    `QuoteShareTests`), MARKUP (`Markup.swift`, `SketchLayout.swift`, `Library/Sketches.swift`): the
    toolbar's More → Markup hides the bars and `PagerController.beginMarkup()` puts a `PKCanvasView`
    over each page of the spread with the system `PKToolPicker` (drawing policy `.default`, so the
    system's "only Apple Pencil draws" setting holds); taps, selection, the flip pan and scrolling
    are OFF until Done; `MarkupBar` (over the right page's running head; the tool picker takes the
    bottom) turns pages (`markupTurn`: save, turn without animation, put the canvases up again) and
    ends it; volume buttons and `show()` (a fold, rotation or style change) save first. A marking is
    a SwiftData `Sketch` (`bookID`, chapter, the range of text it is on or beside with both
    pointers and the quoted `text`, the strokes as `PKDrawing` data, `SketchAnchors`, a JPEG
    thumbnail of the marking over its text cut from the page; keyed by book id, deleted with the
    book). 🔴 Strokes are anchored to TEXT, never to the page: EVERY control point stores an anchor
    character, an offset (x from that glyph or from the column edge, y from its baseline) and the
    start of its line when drawn (`SketchLayout.capture`), and `SketchLayout.place` puts each point
    back from where that character's glyph is NOW (`PaginatedChapter.glyphPlace`), on whichever
    page holds it: a stroke over the text (≥ half its points over glyphs, inside the column: circle,
    underline, strike-through) keeps each point to the character under it in EMS, so it stretches
    with its words (🔴 a point over a gap, or over a word at either end holding under a tenth of
    the stroke's points on that line, keeps to the nearest letter of a word the stroke IS over:
    a circle's clearance grazes the words beside it, and anchoring there tore the circle apart
    when they wrapped away), and two points that shared a line and no longer do are not joined
    (an underline is cut where its words now wrap); a stroke the size of a passage (2+ lines tall
    and thin, or across half the column or more: a bracket, a circle around a paragraph, a
    scribble through it) is a `.block`: 🔴 it holds the passage as a whole (first character of its
    first line in `characters`, last of its last in `lineStarts`) and each point's place down the
    run of lines (0…1 by lines, ems beyond either end) and across the column (0…1, points out in
    the margin), and is stretched over wherever that run is now, cut at a page break (anchoring
    each point to its line's first character scattered brackets and paragraph circles: after a
    reflow those characters are mid-line; old `.span` brackets still place that way); anything else (margin
    notes, arrows, 4+ small strokes = handwriting anywhere) is rigid, all of a marking's from one
    reference character (the first one its text strokes hold, else the nearest) and the column edge
    on its side, moved as one to stay on the page. At the layout it was drawn in a marking comes back
    to within float precision. Pages draw the placed strokes OVER the glyphs (`PageView.drawSketches`,
    `PKDrawing.image` under the page's light/dark trait so PencilKit adapts dark inks like its
    canvas; also on the flip's leaves) and hide them while their canvas is up. `MarkupSession.commit`
    tells strokes apart by `randomSeed` (pieces of one stroke placed apart get derived seeds): a
    marking with a stroke erased, moved, recoloured or with new strokes drawn against it is
    captured again from the canvases, its points on no canvas kept as they were; other new strokes
    form new markings, one per cluster (bounds within 0.8 em); the session's `sketches` are updated
    at once and `ReaderView` writes the edits (`LibraryStore.apply(_:for:)`). Markings re-anchor
    on open like highlights (`BookSession.reanchor(_ sketches:)` shifts every anchor). The notes
    list shows them with the highlights in reading order (`NotesListView.entries`): thumbnail +
    text, tap to go there, swipe to delete; the Markdown export quotes their text. Not synced.
    `SketchTests`. `BookmarkViews` (`BookmarksListView`: the Bookmarks segment, between Contents and Notes; label,
    chapter, date; tap = `jump(to:)`, swipe to delete; the segment is kept between openings),
    `ReaderLayout`
    (`PageLayout.compute`: safe areas + reserved regions → page frames; see Duo below),
    `ReaderView` (chrome: system toolbar (🔴 only Contents, Ask when on, Appearance and the bookmark are
    on the bar; Search, Find My Page, Markup, Hands-Free, Sync and Mark as Finished are in its More menu
    (`ToolbarOverflowMenu`), where a new feature goes too, in its group) + glass progress strip,
    contents/appearance/footnote sheets,
    sync pull on open / debounced push; `@Query` of the book's annotations → `HighlightMark`s →
    `BookSession.marks`, which every spread reads as it appears; the same for bookmarks →
    `BookmarkMark`s → `BookSession.bookmarks`, drawn by `PageView` as a ribbon hanging from the top
    edge over the text's right edge (left of the cover camera's hole; the running head narrows to
    clear it), never added to the text; the toolbar's (and `ReaderDeck`'s) bookmark toggle reflects
    the page holding the position (from `laidOutChapter`, never laying one out) and adds a bookmark
    at that page's first character or removes every bookmark on it; every `jump(to:)` — link, contents, note,
    slider, accepted sync — pushes the place it left onto a `ReturnTrail`, shown as a glass "Back to
    page N" capsule over the folio of the page holding the position (in the progress strip while
    the bars are up); ✕ forgets the trail, paging back onto a stop drops it; `ReturnTrailTests`), `ReaderSettings` (incl. the
    last-used highlight colour; the shared slider ranges/grids and `step(_:by:grid:in:)`), `Theme`,
    `AppearanceView` (the detailed sheet, also embedded in Settings), `QuickAppearanceView`.
    Appearance is two-level: the toolbar's (and the tabletop deck's) Appearance button hides the bars
    and floats `QuickAppearanceView` over the bottom of the page (themes, size, font, spacing,
    margins, justify/hyphenate/indent), so the text being adjusted stays visible; a centre tap or ✕
    closes it, edge taps still turn pages, and its sliders button steps through to the detailed sheet.
    Over a vertical fold (spread, book pose) the panel keeps to the LEFT page: off the fold, and the
    right page, which holds the reading position, stays in view. Its −/+ buttons move along the
    detailed sliders' grids (`QuickAppearanceTests`). MARGINS are three sliders, `MarginSliders`, the
    same view in the panel (its Margins pill swaps the panel's rows for a margins page, back with ‹,
    so the panel stays as low over the page) and in the sheet's Margins section: Side margins
    (`sideMargin`, 8…56, default 24), Top and bottom margins (`verticalMargin`, 36…84, default 36)
    and Gutter (`gutter`, 8…56 a page, default 24), all on a 2 pt grid, each labelled with its size
    in points; the pages re-lay as a slider moves. 🔴 Gutter shows ONLY while a spread is on screen:
    the reader passes its layout's `foldGap` down as the `spreadFoldGap` environment value (nil on
    one page), and Settings (no reader up) works out whether the reader WOULD lay out a spread in
    its window (`PageLayout.foldGap(window:)`); its label is the whole space between the columns
    (the fold gap + both gutters, 93 pt on the Duo by default), the setting each page's half.
    Each margin moves only its own edges (`PageMargins`, below; `MarginTests`). The ONE margin they
    replaced (`margin`, both the side margin and each page's half of the gutter; top and bottom
    fixed) migrates at load, once: side = gutter = it, top and bottom 36, saved at once
    (`[margins] migrated …`), so a page looks exactly as it did; `margin` is still written (as the
    side margin) because older builds decode it non-optionally. The check scripts seed the old
    one-margin JSON, so every end-to-end check runs the migration. Fonts are picked from `FontList` (each name in
    its own face; a popover from the panel, a pushed page from the sheet), not a `Menu`/menu
    `Picker`: system menus draw every item in the system font. `FontTests` checks every family is
    really installed (a missing one falls back to the system font without a word) and records
    which have small caps. Literata, EB Garamond and Atkinson Hyperlegible Next are BUNDLED
    (`ReaderFont.bundled`: static faces in `Resources/Fonts`, listed under `UIAppFonts` in
    `project.yml`, each with its OFL text, shown in About → Font Licenses). `font(size:)` scales EB
    Garamond up (`sizeScale`), so never feed a `pointSize` back into it;
    `scripts/tighten-fonts` cut Literata's and EB Garamond's built-in line height (the spacing setting
    multiplies it, so they read far looser than the rest). 🔴 `Stored.font` holds only
    names builds up to 0.3 know (`legacyFont`), the real choice is `typeface`: an unknown name in
    `font` makes such a build reset every setting. Blockquotes are NOT italicised by the typesetter (letters and epigraphs
    are blockquotes; the book's markup and stylesheet say what in them is italic).
  - `Reader/OrientationLock.swift` — the reader's ORIENTATION (`ReaderSettings.orientation`: Follow
    Device (default; settings from before have no key and get it, `"landscape"` migrates to
    `landscapeRight`, unknown values follow the device), or any of the four exact clockwise quarter
    turns: `portrait` (0°), `landscapeRight` (90° CW), `portraitUpsideDown` (180°), `landscapeLeft`
    (270° CW); the quick panel's own bottom orientation row — `Auto-Rotate` chip + `Rotate` button
    with angle badge, so neither button nor `Hyphenate` ever truncates on the 382 pt Duo cover
    display and neither moves across taps, with stray panel taps absorbed behind the buttons — and
    the detailed sheet's Orientation section: Follow Device toggle + Rotate 90° Clockwise button,
    also in Settings). Only while a book is open (`HeldOrientationView` wraps the reader's
    full-screen cover in `RootView`): the library, catalogs and Settings are lists that suit any
    orientation. Each fixed choice names the orientation on the HARDWARE: on the Duo's inner display
    0° is the spread (interface landscape-left), 90° CW is one tall page (interface portrait), 180°
    is the upside-down spread (interface landscape-right) and 270° CW is the upside-down tall page
    (interface portrait-upside-down), so one choice keeps the text facing the same way through a
    fold. Two layers: (1) the SCENE: `SceneDelegate` (given to SwiftUI's scene by `AppDelegate`,
    `@UIApplicationDelegateAdaptor`) answers `.all` while following the device, and while held
    anchors the scene to whichever orientation it ALREADY stood in (`sceneAnchor`, re-anchored when
    folding/unfolding onto the other display) so UIKit never spins the scene while tapping Rotate or
    tilting the phone. 🔴 Asking UIKit to rotate the scene across all four orientations caused
    double-spins and counter-clockwise reversals on Face ID iPhones and the Duo's cover display
    because iOS refuses `.portraitUpsideDown`. iPadOS 27 full screen and the Duo's INNER display
    ignore the mask anyway, and layer 2 compensates seamlessly whenever the scene rotates underneath.
    (2) the READER: whenever the scene stands outside the chosen orientation, `HeldOrientation.resolve`
    lays the reader out for that exact interface orientation at the window's size with its sides
    swapped by odd turns, and `HeldOrientationView` rotates it smoothly clockwise in one turn
    (`visualDegrees` increments monotonically `+90°` via `HeldOrientation.rotationDelta`, animated
    with `.snappy(duration: 0.28)` on user taps and snapped without double-animation when the scene
    rotates underneath), with the page background behind it and the fold turned into its coordinates
    (`rect(fromWindow:)`: exactly where the system reports it in that orientation) through the
    `heldOrientation` environment value, which `ReaderView` prefers to its own
    `WindowRegions`/`InterfaceOrientationReader` (also the image viewer's page frame, which the
    pager reports in the window). 🔴 Its safe area on Duo displays is the window's BOTTOM inset only
    (the home indicator), on the edge it lands on and at the reader's own bottom (inside the turned
    frame UIKit sums the window's insets unturned, and turning all of them brought in the system's
    82/84 pt bar strip); on non-Duo displays (e.g. a Face ID iPhone turned 180°) the window's TOP
    inset (Dynamic Island / notch) turns with it so the upside-down bottom clears it. The status bar,
    sheets, menus and keyboard stay the system's and follow the scene; Ask's keyboard over a turned
    reader is not handled. An iPad window that doesn't fill the screen follows the device. 🔴 The
    SAME views whether turned or not (only modifier values change), or turning would reset the reader.
    `OrientationTests` (all four clockwise steps, legacy migration, scene anchor masks, monotonic
    `rotationDelta`, turned fold, pages, Dynamic Island clearance and all four cover camera
    orientations), `scripts/check-orientation`.
  - `Reader/Ask/` — Ask About the Book (setting `askEnabled`, off by default; Settings → Ask About
    the Book): questions on plot and characters answered by Apple's on-device model (Foundation
    Models, Apple Intelligence devices only; `AskEngine.availability`) from the text up to the END
    OF THE PAGE holding the position (`ReaderView.readingLimit`), never further. The context is
    4096 tokens for prompt and answer together (`SystemLanguageModel.contextSize`, TN3193), so
    `AskModel` asks the model for search words (names, the other names the same people go by,
    picked from the read text's names; cut to `presentTerms`), builds the context with
    `AskContextBuilder` (budget at 3 characters a token; a context-too-long error retries at 3/5),
    and streams the answer; the model is never told the title or author and is told to use only
    the excerpts. `RecapBuilder` summarises FINISHED chapters (wholly before the reader's) in the
    background while the reader is up and Ask is on, latest first, chunk-and-carry (each part
    rewrites the running summary), pausing while a question is answered; stored per book as JSON
    in Application Support/Recaps (`RecapStore`, deleted with the book). Guardrails are
    `.permissiveContentTransformations` (book text is violent). WHERE THE PANEL GOES
    (`AskPresentation`, in `ReaderLayout.swift`): over a VERTICAL fold laid out as a spread (the
    Duo's inner display, flat or book pose) Ask is BESIDE the book: `AskPanel` runs the left page's
    side full height (`fillsHeight`; the overlay's width = the left page frame's right edge) and the
    pager is framed to the right page's side alone (`bookFrame`), laid out as ONE page: 🔴 the
    spread's right page, same frame in the window, same size (`AskPresentation.pages`), so opening,
    closing or unfolding with Ask up moves no text and reuses the spread's pagination (the right page
    holds the position; that's also why Ask is on the LEFT). Pages then turn one at a time, tap
    zones are the book side's, a centre tap toggles the bars (the progress strip keeps to the book
    side) instead of closing Ask, Search leaves it up (the result lands on the book side), and the
    selection menu's Ask lands there too. HOW IT COMES AND GOES beside the book: the
    pane slides in from the LEFT edge (`.offset` transition, `besideMotion` = `.smooth`: paper doesn't
    bounce, `.snappy` overshot by 2 pt) over the left page, which stays a spread's page until covered
    (`askHoldsBook` turns true only when the animation is `.removed`); a passage on the LEFT page
    (`SelectionAction.ask(onLeftPage:)`, where the selection starts) instead PUSHES that page right
    with the pane, the right page sliding off ahead of it, and the book side then shows the page
    BEFORE the position's (`askShowsPageBefore`, `PagerController.showsPageBefore`: it keeps its
    left-page head and mirrored margins, `isPushedLeftPage`); the position and the reading limit
    stay the right page's, and any turn or jump drops it. Closing does a bit of math
    (`shownPageLandsLeft`): if the page on screen will be the RIGHT page of the spread built for the
    position it stays put and the pane uncovers the left page (the spread is back under it at once);
    if it will be the LEFT page (pushed, no turn since) it slides back with the pane. So opening and
    closing can differ. 🔴 The pager's frame and offset animate ONLY in a transaction marked
    `bookSlides`: every Ask `withAnimation` used to animate its frame while the pager laid out its new
    pages at once, so closing slid the whole spread 498 pt into place, the right page leaving and
    returning to where it started (and a `nil` animation nearer the pager than that rule also stops
    the slide: a UIKit view's position takes the transaction at the leaf). Quick Appearance, the image
    viewer and Markup close Ask the same way (`dismissAsk`). `[ask] opening beside: cover|push`,
    `[ask] closing beside: uncover|pull`, `[ask] the book slides to x=…`; `AskBesideTests`,
    `scripts/check-ask-motion`. Everywhere else
    (cover display, inner portrait, tabletop, iPhone, iPad's fold-less spread) it floats over the
    bottom of the page like the quick appearance panel (a centre tap or ✕ closes it). Folding or
    unfolding with it up moves between the two, the same panel in the same overlay slot: the
    conversation (in `AskModel`) and the position stay. In both, edge taps and the volume buttons
    still turn pages, and turning on moves the limit on, never back: `AskModel.extendLimit`.
    `[ask] presentation beside|floating … pages=… location=… turns=…` is printed whenever it opens
    or moves, `[ask] closed` when it closes; `AskPresentationTests`, `scripts/check-ask-duo`.
    THE KEYBOARD goes away with the panel staying up: dragging the conversation (interactive, it
    follows the finger as in Messages; while the field has focus the conversation always drags,
    however short), a tap on it (an answer's text too: the pane's simultaneous tap fires over the
    text view), or sending (the button, Return or a suggestion: the answer then has the pane).
    `[ask] keyboard dismissed`. As the keyboard comes up the newest turn stays in view (scrolled to
    when the conversation SHRINKS while it isn't being touched, `onScrollPhaseChange`): 🔴 scrolling
    it on every height change scrolled it during the drag that takes the keyboard down (the pane
    grows with it), and the keyboard stopped halfway. 🔴 The keyboard never moves the BOOK: the pages' geometry reader
    ignores the keyboard's safe area (`.ignoresSafeArea(.keyboard)` in `ReaderView.pages`), only
    the panel (an overlay) avoids it. It used to be a reading inset: a fold, unfold or book pose ↔
    flat while it was up let `SteadyPageGeometry` learn and LOCK its 264 pt, so closing Ask left
    the spread cut off where the keyboard's top had been (folios mid-screen) until the next fold.
    `[keyboard] will change to <frame>` lines; `scripts/check-ask-keyboard`.
    THE CONVERSATION: the panel shows the RUNNING thread for the book (`AskThread`), oldest first,
    scrolled to the newest (and kept there while an answer streams): each turn's quoted passage and
    question as a bubble, then its answer, its markdown DRAWN (`AskAnswerText`: a read-only
    `UITextView` over `AnswerMarkdown`, body style at the reader's text size, items in a hanging
    indent, a break inside a block a U+2028 line separator so the spacing stays between blocks;
    real text selection across the answer, Copy gives the text as read, no asterisks;
    `AskAnswerTextTests`), and the passages it came from (`AskContext.citations`: the context's
    excerpts, recent ones included, scored by the answer's words they share);
    tapping one jumps there with the panel up, and the panel carries "Back to page N" (it can
    cover the folio's). 🔴 The thread is drawn from `AskTurn`s only, the ONE turn type
    (`AskProvider.swift`: question, passage (`subject`), answer, status, when, how far read,
    sources; `AskThread.swift` derives the caption, only for a turn from an earlier opening, and
    the cited passages, only once it is done), provider-neutral: `AskModel.turns` IS the
    conversation, filled by whichever provider answers, so a plugin's own thread draws the same
    (`AskThreadTests`).
    `[ask] thread: N turns, oldest first: …` on every change. Finished answers and their passages are saved per book as JSON in
    Application Support/Ask (`AskHistoryStore`, newest 200, newest last, deleted with the book; the
    panel's trash button and Settings delete them too) and come back as the thread's earlier turns,
    each captioned with its chapter and when. A follow-up
    question carries the previous answer only from this opening and within the current limit.
    ASK ABOUT A PASSAGE: the selection menu's Ask (third, after Highlight and Note; only while
    `askEnabled` and `AskEngine.availability` is available, asked each time the menu is built;
    the toolbar button needs only the setting, the panel explains an unavailable model) opens the
    panel with the selection attached (`AskModel.attach`: `AskSubject.text` at the current
    limit, so the model never gets text past the reader's page even from a selection), quoted over
    the input (✕ removes it) with the draft "What does this mean?". The next question takes it
    (`answerPrompt` quotes it in a `"""` block before the question, the search-word step sees it,
    the budget makes room for it); the exchange and the saved history keep it (`subject`, optional
    in the JSON, so older files load) and show it over the question. A follow-up names the passage
    the last question was about. `AskSelectionTests`.
    WHO ANSWERS is an `AskProvider` (`AskProvider.swift`), the seam a plugin uses (`Plugins/` below):
    `OnDeviceAskProvider` is everything above that touches the model (search words, context,
    stream, retry, citations; the `RecapBuilder`, which it pauses while answering; the per-book
    `AskHistoryStore`, mapped onto `AskTurn`s), and `AskModel` is the panel's side: the
    conversation as `turns` (oldest first), the attached passage, the limit, follow-ups, Stop. A
    new question is a turn `.waiting(note: AskModel.lookingUp)` until the provider writes. The provider reports
    `AskUpdate`s (`answering` with the passages found, `text` = the whole answer so far, `done`,
    `failed`) and loads and keeps the conversation as the same `AskTurn`s the pane draws (how far
    read: a `ReadingLimit` and/or words). `AskModel.init` takes `Plugins.current`'s provider for
    the book, else the on-device one (whose saved turns load synchronously, once, as before; any
    other provider's load asynchronously when the model is made AND each time the panel opens
    (`refreshAvailability`), since such a conversation may be shared and move on elsewhere; the
    reload keeps this opening's unfinished questions after the provider's turns), and hands every
    finished conversation to `keep`. The pane draws the provider's turns like any other; a turn with
    no chapter but a word count is captioned "6,206 words in · yesterday". A provider's `about` replaces the panel intro's on-device
    sentence and its `notice` shows over the question field; both nil for the on-device provider, so the panel reads as it
    always did. `recaps` stays on `AskModel` (the on-device provider's) for the panel's summary
    line. The selection menu still offers Ask only while the ON-DEVICE model is available
    (`PagerController.askAvailable`). `PluginTests` (a scripted provider, and the on-device one
    against `AskHistoryStore`).
    `-SheafsAsk <question>` (with `-SheafsOpen`) asks once and prints `[ask]` lines;
    `-SheafsAskOpen 1` opens the panel and prints the saved questions; `-SheafsAskSource <n>`
    then opens the answer's nth passage; `-SheafsAskFocus <s>` focuses the question field that long
    after the panel appears (the keyboard up, as a tap would) and `-SheafsAskCloseAfter <s>` closes
    the panel that long after it first opens (the toolbar's way or the selection menu's), as ✕ does;
    `-SheafsAskOpenAfter <s>` opens it that long after the book is ready (2 s). Not on the tabletop deck.
  - `Plugins/SheafsPlugin.swift` — the seam for a build that adds features of its own (Sheafs has
    none: `Plugins.current` is nil and nothing below shows). Such a build compiles its sources into
    the Sheafs target and sets the compile condition `SHEAFS_PLUGIN`; `SheafsApp.init` then calls
    the `makeSheafsPlugin(PluginHost)` those sources define (the host is the app's own
    `LibraryStore` and `SyncService`). The protocol's requirements all default to nothing:
    `askProvider(for:)` (Ask, above), `settingsScreens` (a Settings section after Ask, rows push
    the screen), `libraryScreens` (the library toolbar's leading buttons, each a sheet:
    `PluginSheet` gives it a navigation stack and a close button) and `bookActions(for:)` (items
    in a book's library menu before Delete: run a closure or open a screen as that sheet). Keep it
    small and generic: no feature of any particular build belongs in this tree. A build under its
    own bundle ids also names its app group and link scheme in BOTH bundles' Info.plists
    (`SheafsAppGroup`, `SheafsURLScheme`; `RecentBookShelf.appGroup`, `SheafsLink.scheme` fall
    back to Sheafs' own), so its widget reads its own app and its links open it.
  - `Reader/FindPage/` — Find My Page (the toolbar's overflow menu): a sheet with the camera, or a photo
    from the picker. `FindPageModel` (kept for the reader's life with its `PageFinder`) reads frames as
    fast as Vision returns them (`PhotoText`, on the device) and settles when TWO running agree (the
    first may show only the foot of the page), then the sheet closes and `jump(to:)` leaves a "Back to
    page N" stop with the printed page's first words painted like a search hit. A photo is tried in all
    four orientations; frames turn when hardly a word is read. The preview shows the WHOLE frame
    (`.resizeAspect`): text off its edges would be found without being seen. Nothing is stored. The
    simulator has no camera: that path can only be checked on a device. The sheet is presented BY the
    model (`.sheet(item: $shownFindPage)`): with a Bool and `if let findPage` in the closure it opened
    blank, the closure keeping the nil of before. `FindPageTests`,
    `scripts/check-find-page`.
  - `Reader/ScreenAwake` — "Keep screen awake" (`ReaderSettings.screenAwake`: Off, 2, 5 (default),
    10, 30 minutes). `ScreenAwake` sets `isIdleTimerDisabled` while the reader is in use and gives it
    back once that many minutes pass with no page turn (`onLocationChange`: taps, swipes, volume
    buttons, the watch, jumps), no touch (`TouchActivityReader`: a gesture recognizer on the WINDOW
    that fails at its first touch, so sheets and panels count and no gesture waits for it) and no
    return to the app; then the system's Auto-Lock dims and locks as usual (window + Auto-Lock after
    the last turn). It used to hold the flag for as long as a book was open, so a book left open on
    the table stayed lit. Activities only stamp a time; one pending check reschedules itself.
    Off never touches the flag (unless something hands-free is on, below); closing the reader gives it back. `ScreenAwakeTests`,
    `scripts/check-screen-awake`. The old switch (`keepScreenAwake`) is still written (false for Off)
    for older builds, and read when `screenAwakeMinutes` is missing (on → 5 minutes).
  - `Reader/VolumeButtons` — `VolumeButtonPager` (setting `volumeButtonsTurn`, off by default):
    up = next page, down = previous (`Press.turnsForward`, the owner's choice). iOS has no public
    volume-button event outside a camera session (`AVCaptureEventInteraction` reaches only apps
    actively using the camera), so this is the trick Readest uses too: an active `.playback` +
    `.mixWithOthers` session makes `outputVolume` observable; `PressReader` reads a press as a step
    from the PREVIOUS reading, and after EVERY press the hidden `MPVolumeView`'s slider (searched
    for in its subtree each time, else the one it had when made; on the simulator it swaps the
    slider for a label once in a window) puts the volume back to a reference, so the level is
    back within milliseconds (a blip, if music is playing). The first reading within 1 s of a
    put-back that lands nearer the reference is that landing, not a press, 🔴 and the landing
    BECOMES the reference: the device moves in its own steps (Duo, iOS 27.1: 0.0, 0.05, 0.15,
    0.2, 0.25, 0.3), a put-back to a value off that grid lands beside it (0.125 → 0.15) and one to
    a value the device reported lands exactly (0.25 → 0.25), and build 7, which kept aiming at
    0.125, read every landing as a press and turned pages at random. The reference starts as the
    user's volume kept within 0.1…0.9 (at 0 a down press changes nothing and goes unseen; inside
    that range the level is not moved at all). The volume view sits ON screen (origin, 1 pt,
    alpha 0.01): off-screen it no longer hid the system volume HUD on iOS 27; on screen it does
    (confirmed on the Duo, keep it there). `ReaderView.volumeButtonsArmed` runs it only while the
    scene is active, the book is ready, the regions are known and no sheet is up (SwiftUI sheets, and the pager's UIKit share sheet and Look Up), and arming
    RETRIES until the pager is in a window (it appears after the regions; arming once gave up
    silently). For 1 s after arming (`PressReader.settle`) a reading that isn't a put-back's landing
    re-reads the user's volume instead of being a press (back from another app the first
    `outputVolume` can be the old level; reading the new one as a press snapped it back). Stop
    restores the user's volume only when the app moved it (the end clamp), and its deferred session
    deactivation is skipped if the buttons were re-armed meanwhile. `VolumeButtonTests` replays the
    device's log. The
    simulator can't press the buttons (and setting the hidden slider there changes nothing: no
    volume route), so `scripts/check-volume-device` runs on the phone. Every step (arming
    decisions with each condition, session state, the volume view's subview tree, each reading
    with the reference, each turn with the location before it and where it landed) goes through
    `VolumeLog.note`: a public `Logger` notice (category `volume`), stdout (for `devicectl
    … launch --console`) AND an in-memory buffer shown and copied in Settings → About → Volume
    Button Log, so a TestFlight run can be read without a Mac.
    `-SheafsVolumeProbe up,down,…` (arms the buttons whatever the setting says) moves the volume
    one step through the slider per entry, `-SheafsVolumeProbeGap` s apart, from 1.5 s after arming.
  - `Reader/HandsFree/` — page turns with no hands: voice, a raised chin with AirPods in, a page timer. `HandsFree`
    owns the three; `ReaderView.handsFreeWanted` says which run now (the switches AND `bookIsInFront`,
    never with Ask or markup up), `HandsFreeReader` is the one modifier that hangs it on the reader,
    and every turn is `PagerProxy.turn`. One entry, Hands-Free, in the overflow menu (a sheet,
    `HandsFreeView`) and in Settings. The DECISIONS are in SheafsKit (`HandsFree/`, `HandsFreeRulesTests`):
    - `SpokenPageTurns`: an utterance must be nothing but commands ("the next day" is talk), a tentative
      transcription counts after 0.65 s unchanged (0.35 turned on "next Tuesday"), and each command is given once however often it is
      reported. `VoicePageTurner` feeds it from `SpeechAnalyzer` + `DictationTranscriber` (on the
      device only; it takes `contextualStrings`, `SpeechTranscriber` doesn't), closes an utterance after
      1 s of quiet (`finalize(through:)`), and starts over after an interruption or a route change.
      Words that aren't commands are never logged (DEBUG prints them). English only.
    - `ChinRaiseDetector`: the chin a little up (10°) and straight back is the next page. No head movement
      goes back (the owner's call), and a sideways tilt, the first version, hurt a reader's neck. It sums the
      AirPods' rotation RATE with a slow leak, not the attitude (lying in bed the attitude's angles flip
      about); a swing (`HeadSwing`) counts when it comes back within 1.3 s. A nod starts downwards and
      doesn't count. That x is ear to ear with chin up positive is from Core Motion's convention, not
      measured. The switch is still stored as `tiltTurns`.
    - `PagePace`: a page's time is its words at the reader's words a minute. `AutoPageTurner` keeps the
      FRACTION still to read while paused. The timer's switch is never saved, a centre tap (the bars)
      pauses it, and it stops at the last page or after 30 minutes with no touch, word or raised chin.
    🔴 `ReaderAudioSession` owns the audio session for the voice AND the volume buttons: neither sets
    the category or deactivates it alone, and a category change makes the buttons re-read the volume.
    With anything hands-free on, the screen stays on at least 10 minutes after a turn, whatever "Keep
    screen awake" says. `-SheafsVoiceFile <audio file>` is heard in place of the microphone (switch
    Voice on first), `-SheafsHandsFree timer|open` starts the timer or opens the sheet; `[voice]`,
    `[chin]`, `[auto-turn]` lines. The simulator has no dictation model (`[voice] broke off: … model not
    installed`): `VoicePageTurner.swift` and `SpokenPageTurns.swift` compiled into a small macOS
    program, without the `AVAudioSession` parts, hear the file there.
  - `Reader/PageFlip/` — the default page turn (`ReaderSettings.pageTurn`, `.flip` or `.slide`): a
    leaf of paper hinged at the spine that bends and falls over. `PageFlipPhysics` is the model
    (`PageCurl`: the sheet lies flat to `flat`, wraps a cylinder of `radius`, the rest lies turned
    over on top; the sheet's length is always the page width, the free edge goes where the finger
    is, the bend travels to the spine and then shrinks as the leaf falls; `tilt` lets the held
    corner lead; `FlipSpring` is the critically damped release). `PageFlipShader` is the Metal
    fragment shader (inverse mapping per pixel: turned-over part, back and front of the bend,
    flat part, else the page beneath; lighting, a cast shadow beyond the leaf's silhouette, a
    mirrored show-through "ghost" for the back of a single page). `PageFlipView` (MTKView, opaque,
    covers the pager while a turn is in flight) renders pages to textures through
    `PageView.render(in:)`. `PageFlipDriver` builds the scene for a turn (a spread turns like a
    book: the leaf's back is the page that lands face up on the other side; a single display is a
    pad printed on one side), follows the pan or runs the spring on a CADisplayLink, and calls
    `PagerController.install(spread:…)` under the opaque leaf as the turn starts and `announce(location:)` a frame after it lands (the save and the prefetch never share the landing frame). `SheafsTests`
    pins the physics against numerical integration, and `PageFlipShadowTests` renders the real
    shader offscreen (leaf red, page beneath blue, so blue reads the shade) and pins the shadow.
  - `Catalog/` — OPDS browser (catalog list, add/edit, feed browser with pagination/search,
    entry detail + download → `LibraryStore.importBook`). When the entry's `updated` is newer than
    the book's `sourceUpdated` the grid badge reads Update and the entry offers Update →
    `LibraryStore.replaceFile`. 🔴 The partial MD5 changes with the file, so the kosync key does: a
    server that keeps the old key as an alias of the new returns the same position under either;
    any other starts the new key empty and gets the next saved position. `Book.sourceEntryID` /
    `sourceUpdated` are optional (a lightweight SwiftData migration); books from before have neither
    and are matched by link or UUID, measured from `addedAt`.
    `BuiltInCatalog` (Standard Ebooks, Project Gutenberg): `seed(into:)` at launch adds each one
    ONCE, keyed by id in `UserDefaults` (`SheafsSeededCatalogs`), after the user's own and never
    beside a feed they already have (`isSameFeed`: host case and trailing slash ignored); a deleted
    one stays deleted and comes back only from Add Catalog's Free Catalogs section. Once added it is
    an ordinary `Catalog`. Standard Ebooks' OPDS feed is for Patrons Circle members (Basic auth,
    their email as the username, password unchecked): on a 401 the browser shows `signInNote`.
    Gutenberg's documented OPDS start is `search.opds/` (its XML OPDS is due to be replaced by
    OPDS 2 JSON in 2027). `BuiltInCatalogTests`.
  - `Settings/` — `SettingsView` is a short grouped list (Reading → `AppearanceView(embedded: true)`,
  whose Margins section offers Gutter where this window would show a spread,
    Library → storage stats, Sync & Accounts → the kosync account, About), each row pushing its
    own screen (`LibrarySettingsView`, `SyncSettingsView`, `AboutSettingsView`). `Sync/SyncService` — kosync
    settings (password in the keychain) + `pull`/`push`.
  - `Debug/` — Input Debug (hidden, see the launch arguments): logs EVERYTHING an input device sends,
    to see what a Bluetooth page-turner remote's buttons do before mapping any. Presented full screen
    (no edge-swipe back or swipe-down a remote's synthesized swipes could trigger); changes nothing in
    the reader. `InputDebugLog` (in memory, last 2,000 rows, each `HH:mm:ss.SSS +Nms [tag] source
    message`, also `[input]` on stdout and the unified log, category `input`; the "Now pressing"
    picker tags the rows that follow; Pause drops rows and makes the list scrollable; Copy All puts
    a header + every row on the pasteboard). `InputCaptureController` is the whole screen BEHIND the
    controls (the log lets touches through unless paused): first responder (it takes it back if it
    loses it), every press logged, and `UIKeyCommand`s for arrows/space/return/escape… with
    `wantsPriorityOverSystemBehavior` (the "Priority keys" toggle). 🔴 A key command fires only for
    a press the press handlers pass on to `super` (simulator: swallowing every press meant no key
    command ever fired), so with the toggle on exactly those keys (no modifiers) are passed on and
    this controller's own commands take them; everything else is swallowed (Escape could otherwise
    reach SwiftUI's Done). Raw touches (begin + one coalesced end row) and tap/double tap/long
    press/swipes/pan (scroll types all)/hover, none cancelling touches. On the simulator, HID keys
    posted inside it (`IOHIDEventCreateKeyboardEvent` through `IOHIDEventSystemClientDispatchEvent`,
    the way `scripts/hinge/hinge_helper.c` posts its events, run with `simctl spawn`) reach the app;
    the Xcode device-interaction tool's typing does not (it connects a "Generic Keyboard" whose keys
    never arrive). Volume keys do nothing there (no volume route). `InputDebugSession`: GameController (connects with vendor and category,
    `GCKeyboard.coalesced` keys, mouse moves/scrolls summed every 0.25 s, controller elements),
    `outputVolume` (old → new, read by the reader's `PressReader` and put back like
    `VolumeButtonPager`, with its on-screen 1 pt `MPVolumeView`), and every `MPRemoteCommandCenter`
    command. Media commands only reach the Now Playing app, so with "Now Playing" on the session is
    NON-mixable and a silent buffer loops (other apps' audio pauses while the screen is up); off,
    a mixable session watches the volume only. Leaving restores the volume, removes every command
    target (and each command's enabled state), clears the Now Playing info and deactivates the
    session. Handlers from GameController and MediaPlayer are `@Sendable` and hop to the main actor
    with plain values (like `WatchLink`). The app has no `UIApplicationSupportsIndirectInputEvents`,
    so a pointer's click arrives as a direct touch; don't add the key for this screen, it changes
    pointer input app-wide. `InputDebugTests` (formatting, the tag, the cap, key names against
    `UIKeyboardHIDUsage` and `GCKeyCode`).
- `SheafsWidget/` (app extension, `SWIFT_DEFAULT_ACTOR_ISOLATION = nonisolated`: WidgetKit's
  providers are nonisolated) — "Continue Reading", `systemSmall` only: the most recently read book's
  cover (blurred cover behind it), a progress bar, tap → `sheafs://open?book=<uuid>`. `Shared/`
  (`RecentBook.swift`) is compiled into BOTH targets: `RecentBookShelf` is the app group
  `group.io.sheafs.reader` (`recent-book.json` + a 480 px `recent-cover.jpg`), `SheafsLink` the URL.
  The widget cannot see SwiftData or Application Support, so the app pushes a snapshot:
  `LibraryStore.publishRecentBook()` (most recent = `lastOpenedAt ?? addedAt`, like the library grid)
  runs at launch, on import/delete, on reader open and on every saved position; it writes and
  reloads the timeline only when the snapshot changed (progress rounded to whole percents). The
  timeline policy is `.never`. `SheafsApp.onOpenURL` sends `sheafs://` to
  `AppNavigation.open(bookWithID:in:)` and everything else to import. `WidgetTests` pins the URL
  type, the embedded extension and the app group entitlement (fails without it).
  `ContinueReadingControl` (same extension) is the Lock Screen corner / Control Center / Action
  button CONTROL: a `ControlWidgetButton` running `ContinueReadingIntent` (`Shared/`, compiled into
  BOTH targets, also a Shortcuts action). 🔴 The intent is FOREGROUND mode: the system brings the
  app up and runs it in the APP process, where `ContinueReading.handler` (set in `SheafsApp.init`)
  opens `library.mostRecentBook()`. A background intent in the extension returning `OpenURLIntent`
  ran but opened nothing from Control Center (`openAppWhenRun: NO`, the link was dropped). Its icon
  is the custom symbol `sheafs` (SheafsWidget/Assets.xcassets/sheafs.symbolset, an SF Symbols v3
  template with Regular-S/M/L drawn by `scripts/gen-symbol`): controls take only symbol images
  (tinted and scaled by the system), a bitmap draws nothing. The symbol and the APP ICON are one
  drawing, `scripts/sheafs_mark.py` (three tilted sheets, text lines, drop cap; plain Python):
  `scripts/gen-icon` renders it in colour for `AppIcon.appiconset` (light opaque, dark opaque,
  tinted = greys on a transparent ground, the three `Contents.json` appearances) and for the
  site's icons, with headless Chrome at each exact size, and `scripts/check-icon` reads the
  committed PNGs back against the drawing (ink at each line's centre, the accent at the drop
  cap, a strip of each back sheet, the stack centred), so the icon can't be hand-edited or go
  stale, and its `--selftest` proves a flat or shifted icon fails. Never edit the PNGs by hand. Its label is the book's title, so
  `publishRecentBook()` also calls `ControlCenter.reloadControls`. `WidgetTests` checks the intent
  is in BOTH bundles' `Metadata.appintents` and the icon loads as a symbol (`isSymbolImage`).
- `SheafsWatch/` (single-target watchOS app, `io.sheafs.reader.watchkitapp`, watchOS 11+, embedded
  in the app's `Watch/` folder by the Sheafs target's dependency; no extension, no entitlements) —
  the Apple Watch page-turn REMOTE: one big Next Page button marked
  `.handGestureShortcut(.primaryAction)`, so the watch's double tap presses it, a small Previous
  Page button, the book's title and "136 of 594" (`WatchStatus.pageLabel`: the folio, a LABEL
  string ("xiv" too), of the reference pages' M; a percentage before a page list's first marker),
  a click/failure haptic on each reply. `Shared/WatchMessages.swift` (app +
  watch, NOT the widget) is the WatchConnectivity contract: `WatchCommand` (next/previous/status),
  `WatchStatus` (reading / noBook / inBackground + title, page, total, progress) and `WatchReply`
  (turned + the status after it), all property-list dictionaries. The phone's end
  is `Sheafs/Watch/WatchLink.swift`: `WatchLink.shared` is the app's one `WCSession` delegate,
  activated in `SheafsApp.init` (a watch message can launch the app in the background, and only an
  activated session gets it); `ReaderView`'s ONE hook, `.watchRemote(session:proxy:title:)`,
  attaches a `WatchReaderHandle` on every change of location / readiness / scene phase and
  detaches it on disappear. A next/previous turns through `PagerProxy.turn(forward:)` →
  `PagerController.turnPage`, the turn a tap on the page's edge makes (the flip, or the slide),
  and 🔴 only while a book is open AND the scene is active (`WatchLink.answer`): never behind
  another app or a locked phone, and 🔴 never for a command sent more than 5 s ago
  (`WatchCommand.staleAfter`, commands carry `sentAt`): WatchConnectivity delivers a message the
  watch gave up on when it next launches the phone app (seen on the simulators), and that page
  would turn by itself. A turn's reply WAITS for the landing (the next `attach`, or
  `landingTimeout`, 1.5 s) so it carries the new page; the push (`sendMessage` while the watch
  app is reachable, plus `updateApplicationContext` for its next launch, only when changed) is for
  moves made on the phone. Don't gate the live push on `isWatchAppInstalled`: the simulator
  reports it false at times while the watch app is up and reachable. The page number is
  the folio of the page holding the position (`BookSession.folio(showing:)`, never lays one out). The
  watch asks for `.status` whenever it comes on screen. Concurrency: WatchConnectivity calls
  delegates and handlers on its own queue and its headers carry no Sendable annotations, so every
  handler is `nonisolated` or an explicit `@Sendable` closure that decodes to Sendable values
  before hopping to the main actor (a closure inferred `@MainActor` there would trap at run time).
  🔴 Double tap works only while the watch's screen is awake (raised wrist; not dimmed Always On),
  and none of the `WKExtendedRuntimeSession` types (self care, mindfulness, physical therapy, smart
  alarm) fits reading, so there is no session keeping it up; the user's own Settings → General →
  Return to Clock → Sheafs → After 1 hour keeps the remote frontmost between wrist raises. The
  watch icon is the app icon: `AppIcon.appiconset` carries a watchOS entry naming the light
  `icon-1024.png` and the watch target compiles the app's catalog (`scripts/check-icon` checks the
  entry and that the stack fits watchOS's circular mask). `WatchTests` (the messages are property
  lists and round-trip, command → turn, no turn without a reader, in the background or when stale,
  a turn's reply carries the landed page, a real session's first page is 1, the app embeds the
  watch app with matching versions and an icon);
  `scripts/check-watch-remote` end to end; `scripts/release` checks the archived watch app's id,
  companion, versions and icon. `-SheafsWatchCommands next,…` (app, with `-SheafsOpen`) sends
  commands through `WatchLink.receive` (`[watch] …` lines); `-SheafsWatchSend next,…` (watch app)
  sends them over WatchConnectivity once the phone is reachable (`[watch-app] …` lines), for a
  paired pair of simulators (`xcrun simctl pair <watch> <phone>`; install `SheafsWatch.app` from
  `Debug-watchsimulator` on the watch yourself).

## iPhone Duo behaviour (the point of the app)

Guidance followed: Apple's HIG "Designing for iPhone Duo" (size classes, don't move continuous
reading content for the fold, vertical bars are the system's job, keep controls consistent across
poses, even grid columns over the fold, reserved regions for custom layout, hinge angle only for
effects). APIs used: `GeometryProxy.reservedRegions(kind: .division, options:
[.includeInactive])`, standard `.toolbar` (the system puts items in the vertical bar on the cover
display and inner-landscape), `toolbarVisibility(_:for: .statusBar)`, `ToolbarOverflowMenu`,
`visibilityPriority`.

`PageLayout.compute` (tested in `SheafsTests`), with the reader's `PageMargins` (side, gutter, vertical):
- 🔴 On a spread the side margin is the two OUTER edges and the gutter the two INNER ones, at the fold;
  `textInsets` are the RIGHT page's (gutter on its left), the left page mirrors them
  (`textInsets(ofPage:)`, what `SpreadViewController` gives each `PageView`), so both pages keep one
  text width and one pagination, and Ask beside the book keeps the right page's insets. A spread's page
  frames never depend on the margins. Top and bottom past the least (`headerHeight`, 36) are
  `bandGap`: the text moves in by it at both ends, the running head and folio stay at the page's
  edges (`PageView.headFrame`/`folioFrame` take the gap), so a spread's folio stays at its foot;
  the cover camera's band gets the same addition. One page: the side margin both sides, no gutter;
- cover display / inner portrait flat → one page (measure capped at ~38 em on wide screens);
- inner landscape, flat (INACTIVE vertical division) or book pose (ACTIVE) → a two-page spread
  whose gutter is the division frame + 2 pt each side, at least `minimumFoldGutter` (44 pt), centred
  on the fold. 🔴 The SAME in both poses: the simulator reports the hinge as one 40 pt region
  (455.5, 0, 40 × 669) flat and folded, only `isActive` changes, and a pose-dependent pad (14 vs
  2 pt) made the pages 441 vs 453 pt wide, so every line re-broke on unfolding;
- tabletop/laptop (active horizontal division) → the page on the upper half, `ReaderDeck` (progress,
  prev/next, contents, text size, appearance) on the lower half, starting below the fold. 🔴 The page
  runs down to the MIDDLE of the fold, not its top (the owner's call): its bottom edge, the line under
  the folio, is on the crease's centreline (475.5 pt on the Duo simulator, whose hinge is (0, 455.5,
  669 × 40)), the folio sits in the crease's upper half (caught a little in its curve, which is
  fine) and the text is 20 pt taller (409.5 pt against 389.5); the block of pages still to read
  hangs wholly below the centreline. The page STANDS on a surface
  (`Reader/TabletopBase.swift`): `TabletopBaseView` (in `PagerController`, above the pages, below the
  flip view) runs from the page's bottom edge (🔴 rounded down to a whole pixel,
  `TabletopBaseView.top(pageBottom:scale:)`: the page ends on a half pixel, 475.5 pt (it was the fold's
  top, 455.5 pt, when this bit), and
  the view begun there drew a dark row along its top on the live page only, so a line under the
  page vanished at every turn and came back when it landed) to the bottom of the window in `ReaderPalette.surface`
  (a shade under the paper; the deck has NO background of its own, it sits on this view), with the
  BOOK STILL TO READ under the page: a block of sheet edges, 1.25 pt each, `maxSheets` (48, 60 pt,
  a paperback's proportions) at the start thinning with progress to `minSheets` (3) near the end
  (`TabletopBaseView.sheets(progress:)`), running on into the deck's empty top, and a contact
  shadow. A sheet draws by its place from the top (tone, hairline weight from `grain`), so the
  next page's block is this one less a sheet at the bottom or the same. The page's edge is a crisp
  line along the view's top row (`edgeLine`), drawn there so the live view and the leaf (which
  carries that row) show the same line. Only the page on the upper
  half shows, so there is no read pile: the leaf turns over the page's left edge, off screen. The
  page's last 22 pt shade a little as if curving over the fold (`PageView.curvesOverFold`). A turn
  draws the surface as textures 4 and 5: the block the leaf's page lies on, and the block it leaves
  (`PageFlipDriver.baseTexture(like:sheets:in:)`, from each page's progress); 🔴 the shader shows
  the first under the part of the leaf still lying flat and the second past the axis, so the block
  changes WITH the turn, and the top sheet's edge is the leaf's own (`FlipUniforms.edge`, the leaf
  reaches that far below its page and samples texture 4 there), carried off the block when a bend
  lifts it above the surface, so the line under the new page is the next sheet, there all along
  (before, the line appeared from nowhere as the leaf lifted). The leaf's page stops at the page's
  edge (`PageFlipDriver.leafHeight`) and its shadow spills onto the surface, fading with the
  distance from the edge (`TabletopEdgeTests`; `TEST_RUNNER_SHEAFS_TABLETOP_RENDERS=1` writes renders
  of it to the simulator's tmp/sheafs-tabletop; `scripts/check-tabletop` end to end);
- the cover display's camera hole (`CoverCamera`, a known spot, not read from the system) pushes the
  text below it (or the folio band up, if the interface turns it to the bottom);
- Ask up over a spread on a fold → Ask on the left page's side, the book the right page alone, in
  place (`AskPresentation`, Ask in Architecture above).
Both pages of a spread share one text size, so one pagination serves both. The reading position is
the first character of the RIGHT-hand page of a spread (the left page shows what came just before,
or is blank at the very start). Pagination is ANCHORED: the first layout of a chapter after a
size/style change forces a page break at the position (`PaginatedChapter(anchor:)`, two TextKit
parts: each part is ONE tall container cut into pages at line-fragment boundaries; the part before
the anchor is cut BACKWARD from it so its short page lands at the chapter start, not right before
the position), so the line that was at the top of the cover page is the first line of the right
page after unfolding, and vice versa. Margins like Books: running head at the top (book title on a
left page, chapter title on a right or single page), the folio centred at the bottom, and the
chrome strip says "136 of 594 · 18 pages left in chapter" (`BookSession.progressLabel`).
🔴 The folio and "N of M" are REFERENCE pages (`ReferencePages` in SheafsKit), never counts of
screen pages: a screen page shows the reference page its FIRST character falls in
(`BookSession.folio(of:page:)`; each page of a spread its own; none before a page list's first
marker), the strip, the watch and "Back to page N" the folio of the page holding the position
(`folio(showing:)`). So a position shows the same number folded, unfolded, in tabletop and at any
font, and it is known (with the total) from the moment the chapters are converted. Consecutive
screen pages can share a folio or skip one (a screen page holds more or less than a print page
or 1,024 characters). "N pages left in chapter" stays in SCREEN pages, exact from the laid-out
chapter. While scrubbing, the strip shows the reference page the slider would land on. Nothing
stores a page number: positions, highlights, bookmarks, kosync and the widget are offsets,
pointers and progress; the trail keeps its label in memory only.
🔴 Geometry comes from a GeometryReader that does NOT ignore the safe area (inside one that does,
`proxy.safeAreaInsets` is all zeros and the pages ran under the vertical bar): the layout works in
window coordinates (`proxy.size` + insets, regions shifted by the insets) and the pager is a full-
window view offset back by the insets. The system keeps an 84 pt trailing inset for the vertical
bar even with the status bar hidden. Both displays read FULL BLEED under that strip and the bars
overlay the page on tap (`fullBleed`); the only thing avoided is the cover display's camera hole.
🔴 The fold comes from a SEPARATE full-window reader (`WindowRegions`, a background `GeometryReader`
with `ignoresSafeArea`, stored in `@State`): the DEVICE reports only the regions that intersect the
reader's frame; the SIMULATOR reports every region regardless.
🔴 The cover camera is HARD-CODED (`CoverCamera`), not read from `.occlusion` reserved regions: the
system also reports the status-bar cluster and Live Activities as occlusions, on both displays,
coming and going while reading, and the API cannot tell them from hardware; avoiding them moved
the text around (Live Activities pushed the inner spread down). The hole is a 37 pt square
29⅓ pt (88 px) in from the top and right edges in portrait, i.e. window (399.67, 29.33, 37 × 37) on
the 466 × 678 pt cover window, as the device reported it; it turns with the window scene's
interface orientation (`InterfaceOrientationReader`): hinge down (the hinge is the cover's right edge
in portrait; interface `.landscapeRight`) puts it at the TOP LEFT, hinge up at the bottom right, where
it widens the folio band instead. The simulator does not rotate the cover display's UI with the device (it
does turn it into an app's mask: Orientation Landscape, `scripts/check-orientation`), so landscape
can only be checked on the phone (`[layout] … camera=… orientation=…`); a window of that size without a fold is the
cover display. The text starts 2 pt below the hole (Books runs right up to it), and the running head
(`PageView.headFrame`) narrows symmetrically to stay clear of it. Don't bring occlusions back.
🔴 With the microphone on, iOS grows the hole into a black pill (portrait: (399⅔, 25⅔, 37 × 62⅓), off
a phone's screenshot) that covered the end of the first line, so while Voice is switched ON
(`voiceTurns`, not while it is listening: that stops for every sheet) the text keeps clear of
`CoverCamera.listening` instead. Landscape is a guess with room both ways until somebody sees it.
Folio band 30 pt. On a SINGLE page
the folio is centred ~50 pt above the display's bottom edge, like Books: the page frame stops at the
bottom safe area, since the home indicator is right under the folio. 🔴 A SPREAD's pages run down to
`PageLayout.spreadFootInset` (6 pt) above the window's bottom edge, not the safe area: the indicator
is centred on the display, in the gutter (on the Duo, on the fold), under neither folio. They used to
stop at the Duo's 34 pt safe area with the band on top, the folio's ink 43 pt above the edge over a
band of empty page; now it ends ~15 pt above it, as far as the running head's ink begins below the
top, and the text is 28 pt taller (Pride at 19 pt: 19 lines a page, not 18). So the bottom inset no
longer changes a spread's pages (book pose 34 pt, flat 20 pt: the same 663 pt). The "Back to page N"
capsule keeps out of the bottom 14 pt (`min(…, window − 31)`), rising a little over a spread's
folio. `scripts/check-folio-foot` reads both off the pixels. Page breaks are judged by a line's GLYPH bottom (`Paginator`), not its fragment
rect, which carries the trailing line/paragraph spacing: otherwise the last line that fits is dropped.
🔴 Nothing but the display itself moves the text (`SteadyPageGeometry`, `SteadyPageGeometryTests`).
The bars change the safe areas, so they are learned per display state (window size + fold
position/activity + camera) during the first 1.5 s, then LOCKED: later changes on the same display
are ignored, and the bars overlay the page. It cannot tell a reading inset from anything else the
safe area carries in that window, so nothing else may reach it: the KEYBOARD is ignored at the
pages' reader (Ask above; it was learned and locked when a fold came while it was up). A fold, unfold, rotation or book pose is a new display
state and is followed at once; a size change while the bars are up hides them first.
🔴 The window size is the reader's proxy size PLUS its insets, SNAPPED to whole pixels
(`PageLayout.windowSize`), and only a change of a point or more is a new window with the bars up
(`SteadyPageGeometry.windowChanged`). Summed raw, the bars' insets (thirds of a point) can come out an
ulp off (24 + 104⅔ + 549⅓ = 677.9999999999999) and every comparison downstream is exact, so the
bars' own arrival read as a new display and hid them again at once. That is the likely cause of
"a tap on the cover display brings up nothing" (phone only, build 0.3 (42/43); the simulator's sums
come out exact, so it never reproduced there): not confirmed on the phone yet, where `[chrome]` and
`[layout] … (unsnapped …)` lines would show it. `scripts/check-cover-chrome`.

## Landmines
- 🔴 The app runs on iOS 27.0, but the Duo's APIs (`reservedRegions`, `ReservedRegion`) are 27.1, the
  Duo's own release: iPhones and iPads go from 27.0 to 27.2, so a 27.1 minimum would install on the Duo
  only. Read the fold and the camera through `GeometryProxy.divisions()` / `occlusions()`
  (`Support/ReservedRegions.swift`, empty before 27.1), never `reservedRegions` directly; building at the
  27.0 target makes the compiler refuse an unguarded call. `Packages/SheafsKit` declares 27.0 too.
- Themes: Paper, Sepia, Night, Black (pure #000 for OLED) and Automatic, which stands for the user's
  `ReaderSettings.lightTheme` / `darkTheme` (Paper / Night by default; pickers in `AppearanceView`).
  Resolve with `settings.palette(system:)` from the DEVICE scheme, never the reader's forced one:
  Automatic with Night for Light mode forces `.dark`, and resolving from that jumped to the Dark pick.
- The reader ALWAYS forces a colour scheme (`ReaderPalette.colorScheme`, the resolved palette's
  `isDark`), so the bars match the page even when Automatic's Light pick is dark. Two traps: `preferredColorScheme(nil)` does not undo
  an earlier forced scheme on the presentation (Night → Automatic stayed dark in Light mode), and the
  environment's `colorScheme` is the forced one, so reading the device's scheme from it latched the
  first value. The device's scheme comes from the window scene's traits (`SystemColorSchemeReader`),
  which no override touches. `scripts/check-auto-theme` pins both (`-SheafsThemeSwitch`). Seeding the
  settings there: once the app has saved, its container plist outranks `simctl spawn defaults write`,
  so the script removes the container's key first.
- The pager's `UIScrollView` has `contentInsetAdjustmentBehavior = .never` (set on every layout pass,
  the scroll view is created lazily): the page frames already include the safe areas. The same pass
  makes its pan `require(toFail:)` the selection handles' pans, so dragging a handle never swipes
  the page; the long press disables scrolling while the finger is down.
- 🔴 Links are stored under `.sheafsLink`, never `NSAttributedString.Key.link`: TextKit draws a
  `.link` run system blue and underlined whatever its foreground colour says. Links within the book
  (index entries, glossary terms; note markers are superscripts) draw in the text colour, like the
  publisher's stylesheet almost always asks; only `Typesetter.isExternal` links get `palette.link`.
  `LinkStyleTests` renders pages and counts blue pixels.
- 🔴 Links are stored under `.sheafsLink`, never `NSAttributedString.Key.link`: TextKit draws a
  `.link` run system blue and underlined whatever its foreground colour says (it hid the theme's
  link colour, and made an edition's index links look like web links). Every link draws in
  `palette.link` with a dotted underline, none under a superscript note marker.
  `LinkStyleTests` renders pages and counts the pixels.
- Highlights are painted by `PageView` UNDER the glyphs (`PaginatedChapter.rects(for:page:)` =
  TextKit enclosing rects shifted by the page top) and the selection over them; nothing is added to
  the attributed string, so the offsets contract and the pagination cache are untouched. Highlights
  are not synced: the vanilla kosync protocol carries only the position.
- `ReaderSettings.Stored` must keep NEW keys optional (`highlightColor: HighlightColor?`): a
  non-optional key missing from the saved JSON fails the whole decode and silently resets every
  setting. The same goes the other way: keep WRITING a key an older build decodes non-optionally
  (`margin`, `keepScreenAwake`), or a downgrade resets everything.
- SpringBoard applies an app's `isIdleTimerDisabled = true` lazily (its coordinator logs `requested idle
  timer behavior disabled? YES` only when it next re-evaluates; often not at all on the simulator) but
  logs EVERY value it receives, as FrontBoard's `[(FBSceneManager):sceneID:io.sheafs.reader-default]
  Client settings updated with diff … idleTimerDisabled = YES|NO`, and re-evaluates at once on NO.
  `scripts/check-screen-awake` reads the diffs, not the YES decision. The simulator never auto-locks,
  so the screen actually going dark can only be seen on the phone.
- The same layout pass turns the scroll view's scrolling OFF while pages flip (the flip's own pan
  takes the swipe; it yields to the selection long press and the handles) and back on for slide.
- The flip shader is a Swift string compiled on the device (`PageFlipShader.source`,
  `device.makeLibrary(source:)`), not a `.metal` file: the Metal toolchain is an optional Xcode
  component that is not installed here, and `scripts/check` must build on any Mac. Keep it so.
  `FlipUniforms` (Swift) and `FlipUniforms` (shader) are plain floats in the same order; the view
  asserts the float count. If the flip view cannot be made (no Metal, shader error) or Reduce Motion
  is on, pages slide.
- 🔴 The flip's cast shadow comes from the leaf's silhouette in EACH ROW: the crest of the bend if
  the sheet reaches it there, else the free edge still rising, deepening and widening with that
  point's height. Gating it on the crest alone made it fill in row by row while a corner led (the
  axis tilts), a hard-edged block sweeping up the page on a slow drag, and left a lifted edge short
  of the crest with no shadow. `PageFlipShadowTests` fails on that (steps along the edge and
  between frames of a slow drag, shade beside a lifted edge).
- 🔴 A page texture is the page's bounds stretched onto the whole rounded pixel grid
  (`PageFlipView.texture(for:scale:device:)`), not drawn at the display scale: in tabletop the page
  ends on a half pixel (the fold's middle, 475.5 pt = 1426.5 px; then the fold's top, 455.5 pt =
  1366.5 px), and the half-painted last row (alpha 0.5, premultiplied)
  drew a grey line across the display during every turn. `PageFlipEdgeTests`.
- Page textures are cached per `PageSlot` and dropped on layout/palette/style changes; anything
  else that changes what a page draws (highlights, bookmark ribbons, selection) must call
  `PageFlipDriver.invalidateTextures()` or the leaf shows stale content.
- Never call `BookSession.paginatedChapter` for a chapter other than the one on screen from view
  code (body, labels): it lays the chapter out UNANCHORED and caches it, so returning there shows
  pages cut differently from the ones you left (and mutating observed state mid-draw bounced the
  bars off). Use `laidOutChapter` (cache only); the back button stores its page number when leaving.
- Pagination runs on the main actor, synchronously, on demand (neighbours prefetched). A single
  huge spine item (whole-book-in-one-file EPUBs) will hitch on open; move it off-main if it bites.
- The closed iPhone Duo is asymmetrical: the hinge runs down the LEFT edge of the cover display
  (cover facing you) with square corners; only the right edge is rounded. The `duo-cover` frame in
  `scripts/marketing`/`marketing/base.css` (`.hinge-left`) draws it so for both the App Store tiles
  and the site's shots; `scripts/site-shots --selftest` fails if it goes round again.
- `hub-fixture.epub`'s manifest lists an NCX that isn't in the archive — `toc` is empty, no error.
- Simulator input: the iOS Simulator MCP's taps and rotation reach the inner display (coordinates in
  the lit screen's points); `-SheafsOpen` / launch args reach reader states and `scripts/hinge/hinge`
  sets poses. `xcrun simctl launch --console-pty <udid> io.sheafs.reader …` captures `print` output.
  Xcode's device-interaction tool (`DeviceInteraction*`) sees and touches only the COVER display (its
  inner-display captures come back black at 678×466): tap and scroll folded (hinge 0), then unfold
  and screenshot with `simctl io`; the scene keeps its state (a sheet's scroll, a pushed screen).
- Swift Testing: `#expect(width == 951 - 40)` with a `CGFloat` on the left FAILS on equal values
  (the macro types the literal arithmetic alone, as `Int`; the same for `Double` vs `CGFloat`).
  Give the right side a type (`CGFloat(951 - 40)`, `Double(PageLayout.headerHeight)`).
- 🔴 Rotating the Duo simulator: `xcrun devicectl device orientation set` prints success and changes
  NOTHING (Safari on the cover stays portrait), and Xcode 27 has no Simulator.app. On an iPHONE
  simulator it is the other way round: `devicectl … orientation set --device <udid> ll` turns it and
  `hinge orient` does nothing (locationd never logs it). On the Duo, `hinge
  orient` works: it posts Device Hub's `orientation-picker-control` HID event (next to the hinge
  slider's), which the simulator's `locationd` turns into the device pose SpringBoard rotates by
  (`log show … 'process == "locationd"'` says "Orientation set to: …"). Test rotation with an app
  that rotates: Settings and the home screen stay portrait on the cover display. `simctl io …
  screenshot` comes out in the interface orientation, at App Store Connect's sizes as is. The
  system's own `tabletopPose` stays "Ambiguous" (it wants gravity input we cannot send), but the
  reserved regions do report the active horizontal fold, which is all `PageLayout` reads.
- 🔴 Page numbers once counted SCREEN pages, estimated by text length for chapters not laid out
  yet; the estimate moved with every chapter laid out (a forward turn from 531 landed on 518,
  `scripts/check-tabletop` saw 482 → 472), and every fold or font change renumbered the book. They
  are now reference pages, a function of the offset alone (`ReferencePages`). Don't bring back a
  number derived from `PaginatedChapter` page indices or `pageCount` outside "pages left in
  chapter". `PageNumberingTests` lays a position out anchored at five displays/fonts and requires
  one folio, Pride's print page as Python reads it; a turn can now keep its folio, so the e2e
  scripts require "never counts back", not "+1".
- kosync `progress` strings from other devices are treated as opaque for comparison
  (`book.lastSyncedPointer`) and only *resolved* via `XPointer`; never rewrite them.
