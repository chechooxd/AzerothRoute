# Guide texts in Russian and Korean

Objective: every guide text one language has, the others have too. Branch: `master` (local commits, push only when asked).
Runner: `luajit Tests/guide_texts_check.lua` (counts what each language still shows in English).

## Specs

- S1: "Traduce también los otros idiomas": interface, settings and tooltips in every client language.
- S2: "Sigue con las guías": translate the guide texts still in English (Traditional Chinese, Russian, Korean).

## Tasks

- [x] T1 (S1) interface, settings, tooltips — inline — `69686e1`
- [x] T2 (S2) the 86 texts missing in six packs — inline — `165d6d7`
- [x] T3 (S2) Traditional Chinese — inline — `7e65b06`
- [x] T4 (S2) Russian, 3767 texts in 10 batches — delegated, parallel units with one output file each — `4f1deac`
- [x] T5 (S2) Korean, 4810 texts in 11 batches, and official names in place of the English ones left — delegated, then inline — the commit that closes this file

## Log

- L1: user, verbatim: "Traduce también los otros idiomas", then "Sigue con las guías".
- Translations go to `addon/AzerothRoute_<locale>/TextsExtra.lua` (`any`: read by every guide of the pack, after its own texts).
- Closed at 0 texts in English in the nine languages; full suite green. Not seen in the client, no native review.
- Left as is: about 60 Russian texts with an undeclined name after a preposition; new names with no official translation.
