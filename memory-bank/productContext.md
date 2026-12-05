# Product Context

## Why
Ottoman texts are inaccessible to most Turkish speakers. Existing dictionaries are either copyrighted (TDK, Kubbealtı), online-only, or aimed at scholars. Lügat is free, offline and usable by people who do not know the script or the scholarly transcription conventions.

## How it should work
- The user types whatever they have: Arabic script copied from a text, a Latin word as they would spell it today (`kitap`, `lazım`), or just consonants (`klm`).
- Inflected input works: `kalemlerimizden`, `kitabı`, `Kalem'den`, `cezb ediyor`, `kalem idi` all reach their root.
- Results must be written like the input (user decision 2026-12-05): `klm` lists kalem, kelâm, kilim, kelim, but not kelime, kalemi or aklâm (no extra letters before, after, or consonants between). Results are ranked by how closely their spelling matches the input.
- Results show the word exactly as the source wrote it (`kitâb`, `hakk`), with Turkish meanings only.
- Typing a conjunction attached to a word (`kalemki`) still finds the word (`kalem`). The `ki` conjunction entry is shown only when the user actually typed it.

## UX non-negotiables
- Works in airplane mode.
- No hallucinated entries. A wrong entry is a critical defect.
- Attribution lives on the license screen (CC BY-SA data, OFL fonts), not on each result (user decision 2026-12-05). It is reached from the ⓘ button in the app bar.
- Leaving with the back button does not close the app; reopening resumes where the user was.
