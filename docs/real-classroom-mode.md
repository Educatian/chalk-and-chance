# Real classroom mode: agreements before the bell, and the disruption that comes back

A separate piece of about two and a half minutes. Before the bell the player picks two of three class
agreements and does each by hand. Then Deshawn (준서) starts talking during a fractions lesson. Stopping it is
easy. Whether it comes back soon and loud, or later and quieter, depends on whether the player's
response touched the reason. The silent class and the rewind are not built.

| Part | File |
|---|---|
| Rules: causes, returns, repeats, talk-back | `scripts/realclass/ReturnModel.gd` |
| Every timing and strength | `data/real_class/tuning.json` |
| Every line, English and Korean, and where it came from | `data/real_class/lines.json` |
| The mode's own diary | `scripts/realclass/RealClassLog.gd` |
| Choosing and practising the agreements | `scenes/realclass/Opening.gd` |
| Room, board, page, ending | `scenes/realclass/` |
| Tests | `scenes/dev/RealClassTest.tscn` |

The numbers in `tuning.json` are design guesses. They are not research findings, and nobody has
measured them. Change them after teachers have tried the piece.

## Agreements before the bell

| Agreement | By hand | Later in the lesson |
|---|---|---|
| Something to start on | Hand each student a card at the door | The first disruption comes later |
| Attention signal | Raise a hand; the class joins in, twice | A button that gathers the whole class. It works for less time, and fewer join in, when it is used often. It recovers with rest and never touches the cause |
| Turns to talk | Pass the talking piece to two students | Less talking back, and neighbours join in later |

A later part can read which two were chosen from `ReturnModel.agreed`.

## What the player can see

| Cause | Before the first noise | What fits |
|---|---|---|
| The work is too hard | An empty page, an eraser going back and forth, crumbs | First step together |
| Wants to be with Jordan | Turns to Jordan again and again while drawing | A quiet move to another spot |
| Wants attention | Taps the desk while the teacher faces the class; works when the teacher turns to the board | A job, then naming how it went |

The game never names the cause, or a better choice, before the ending. No choice costs anything.

## What it leaves alone

- The diary is `user://real_class.json` on the player's device. The game save is not written.
- The main game's recorder notes every key, click and half-minute. While this mode is open it is
  paused with the recorder's own switches, and switched back on the way out. Its buttons are not logged.
  The click that opens the mode is still recorded as a raw click, like any click on those pages.
  The next half-minute pulse after leaving counts the time spent here as time in the game.
- Events already waiting from the main game can still go out in the usual way if the page loses focus.
  Nothing from this mode is among them.

## Wording

`lines.json` marks each line `design` (from the owner's design) or `added`. All Korean lines are
drafts until a practising teacher has checked them. Everything is scripted; no AI is called.
