# Dialogue comparison ledger

The [master plan](../MASTER_PLAN.md) requires verbatim dialogue for each verified PC release and locale. These counts come from the prototype [English](../game/content/dialogue_en.json) and [French](../game/content/dialogue_fr.json) catalogs. All entries await retail comparison. The total number of original lines is unknown.

| Visit | Sequence | English cues | French cues | Retail matches confirmed |
| --- | --- | ---: | ---: | ---: |
| `PrivetDr` | `privet_dr` | 4 | 4 | 0 |
| `FlyingFordCutScene` | `flying_ford` | 3 | 3 | 0 |
| `Adv1Willow` | `willow_arrival` | 4 | 4 | 0 |
| `GreatHall_G` | `ending` | 4 | 4 | 0 |

## Optional local playback

The private library contains 2,399 English, 2,386 French and 2,359 Spanish
voice clips. The main dialogue table matched 1,928 clip IDs per language.
Clip counts do not measure dialogue occurrences. Additional tables, emotes
and alternate takes require separate review.

With a complete local pack the prototype plays 22 cues in `PrivetDr`,
11 in `FlyingFordCutScene` and four in `Adv1Willow`. Each cue uses its own
recording length with a provisional 150 ms gap. The timing and linear order
are prototype choices. The existing dioramas lack the full staging for those
lines. Silent captions for nonverbal cues stay hidden. The ending still
uses the bundled fallback. No reference playthrough has established parity.

## Per-visit review

- [ ] Inventory the supplied edition’s localized text and voice resources. Record text and audio languages independently. Keep source text, recordings and captures private.
- [ ] For each [visit](map_ledger.md), log occurrences by story state, branch, trigger, source ID and occurrence number. Include repeated lines, optional conversations, hints, ambient remarks, failures and alternate endings. Require evidence for silent visits.
- [ ] Compare the displayed speaker, wording, punctuation, capitalization and substitutions against the original subtitle. Check the spoken line against its own source. Preserve intentional differences, including speech without subtitles. Test variable values such as the ending score.
- [ ] Check sequence order, start and end events, overlaps, interruptions and control handoff on normal playback, skip, retry and reload. Verify that skipped cues do not leak into the next visit.
- [ ] Record missing, extra, changed, duplicated and misplaced occurrences separately by locale. Require independent review and zero unresolved differences. Keep only nonprivate IDs, counts and review outcomes in this ledger.

Readability and language fallback tests cover the interface. If a verified cue exceeds a reading-speed target, flag it for layout or optional accessibility review. Preserve the default words and timing.
