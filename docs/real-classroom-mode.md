# Real classroom mode: agreements, the disruption that comes back, and the silent class

A separate piece of about four minutes. Before the bell the player picks two of three class
agreements and does each by hand. Then Deshawn (준서) starts talking during a fractions lesson. Stopping it is
easy. Whether it comes back soon and loud, or later and quieter, depends on whether the player's
response touched the reason. At the end of the lesson the teacher asks a question and nobody answers.
The rewind is not built.

| Part | File |
|---|---|
| Rules: causes, returns, repeats, talk-back | `scripts/realclass/ReturnModel.gd` |
| Rules for the silent class: hands, freezing, who is heard | `scripts/realclass/SilentModel.gd` |
| The silent class by hand, and its two bars | `scenes/realclass/Question.gd`, `QuestionBoard.gd` |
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

## The question nobody answers

"Which is bigger, one eighth or one fourth?" comes after the last picture. Tapping a student calls on
them. Four things lie on the ledge:

| On the ledge | What happens |
|---|---|
| Wait | One or two students raise a hand. After too long, the hands come down. Doing nothing counts as waiting |
| Partner talk | Walk round and overhear three pairs. What you heard becomes cards; you choose whose idea goes first |
| Tell ahead | Drag the note to a student. They write, hold up a page, and can answer when called |
| Who knows? | Only Talia raises a hand. The lesson moves on at once and no other idea is heard |

Someone called on with no warning freezes. The teacher promises to come back, and after a while they can
answer. Three slips on the wall fill with the names of students who have been heard. Shading one part of
each bar ends the question; after 120 seconds only the bars are left. The summary has a second page for it.

Decided while building, because the design leaves it open:

- The question follows the two-minute lesson. Deshawn is quiet from then on, whatever happened before.
- Any student can be told ahead or called on, not only Priya. The five others got one line each.
- After partner talk nobody freezes. Pairs you did not get to raise a hand themselves.
- Talia is always ready: calling on her first ends the question the same way "Who knows?" does.
- Three students heard also ends the question. The number is not shown as a goal or a result.
- The hand signal brings the class back from partner talk a little sooner; the talking piece shortens the
  time a student needs after being told ahead.
- The order of the cards changes nothing later. Wrong ideas are not marked; the two bars show the answer.

`?dev_screen=realclass&dev_question=door,signal` (debug web builds only) starts at the question.
`REAL_PART` runs one part of the test scene, so the parts can run side by side.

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
