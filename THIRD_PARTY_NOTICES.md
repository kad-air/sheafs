# Third-party notices

## scripts/hinge

`scripts/hinge/hinge` and `scripts/hinge/hinge_helper.c` are adapted from the `hinge` skill in
[iPhone Duo by Examples](https://github.com/artemnovichkov/iPhone-Duo-by-Examples), MIT License,
Copyright (c) 2026 Artem Novichkov. They drive the fold angle of the iPhone Duo simulator for
testing and use a private, undocumented protocol (verified with Xcode 27.1 / iOS 27.1).

## Test fixtures

`Packages/SheafsKit/Tests/SheafsKitTests/Fixtures/alice-epub3.epub` and `pride-epub2.epub` are
Project Gutenberg editions (#11 and #1342) of public-domain works, included unmodified as parser
fixtures under the Project Gutenberg License that each file carries. `alice-epub3-edited.epub` is
`alice-epub3.epub` with only its title and cover image changed (the cover is the one from
`pride-epub2.epub`), the chapters and the license they carry untouched, as a catalog server's
editor would change a file. `hub-fixture.epub` is a
synthetic book with placeholder text; `opds-feed.xml` is a snapshot of a self-hosted catalog feed.

## Fonts

The app bundles these reading fonts, as Google Fonts builds them (static instances), each under the
SIL Open Font License 1.1. Literata and EB Garamond are modified: `scripts/tighten-fonts` sets their line
metrics (ascent, descent); glyphs and widths are untouched. The license texts are in `Sheafs/Resources/Fonts/` and in the app under
Settings → About → Font Licenses.

- Literata, Copyright 2017 The Literata Project Authors (https://github.com/googlefonts/literata)
- EB Garamond, Copyright 2017 The EB Garamond Project Authors (https://github.com/octaviopardo/EBGaramond12)
- Atkinson Hyperlegible Next, Copyright 2020-2024 The Atkinson Hyperlegible Next Project Authors
  (https://github.com/googlefonts/atkinson-hyperlegible-next)
