# Product Context

## Why
Ottoman texts are inaccessible to most Turkish speakers. Existing dictionaries are either copyrighted (TDK, Kubbealtı), online-only, or aimed at scholars. Lügat is free, offline and usable by people who do not know the script or the scholarly transcription conventions.

## How it should work
- The user types whatever they have: Arabic script copied from a text, a Latin word as they would spell it today (`kitap`, `lazım`), or just consonants (`klm`).
- Inflected input works: `kalemlerimizden`, `kitabı`, `Kalem'den`, `cezb ediyor`, `kalem idi` all reach their root.
- Many results are expected. `klm` should list kalem, kelâm, kilim, kelime and other matches, ranked by how closely their spelling matches the input.
- Results show the word exactly as the source wrote it (`kitâb`, `hakk`), with Turkish meanings only.
- Typing a conjunction attached to a word (`kalemki`) still finds the word (`kalem`). The `ki` conjunction entry is shown only when the user actually typed it.

## UX non-negotiables
- Works in airplane mode.
- No hallucinated entries. A wrong entry is a critical defect.
- Every result carries attribution; there is a license/attribution screen (CC BY-SA data).
