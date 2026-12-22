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
- [x] T4 (S2) Russian, 3767 texts in 10 batches — delegated, parallel units with one output file each — next commit after `7e65b06`
- [ ] T5 (S2) Korean, 4810 texts in 11 batches — delegated, parallel units with one output file each

## Log

- L1: user, verbatim: "Traduce también los otros idiomas", then "Sigue con las guías".
- Translations go to `addon/AzerothRoute_<locale>/TextsExtra.lua` (`any`: read by every guide of the pack, after its own texts).
