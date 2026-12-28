# Real classroom mode: agreements, the disruption that comes back, the silent class, and work time

A separate piece of about four minutes. Before the bell the player picks two of three class
agreements and does each by hand. Then one of the eight pupils starts talking during a fractions lesson. Stopping it is
easy. Whether it comes back soon and loud, or later and quieter, depends on whether the player's
response touched the reason. At the end of the lesson the teacher asks a question and nobody answers.
The rewind is not built.

The start card also offers a second lesson, "Walk the room": four minutes of desk work in which several
pupils need the teacher at once. See "The class that never stops" below.

| Part | File |
|---|---|
| Who talks, why, and who gives which idea, drawn per play | `scripts/realclass/Casting.gd` |
| Rules: causes, returns, repeats, talk-back | `scripts/realclass/ReturnModel.gd` |
| Rules for the silent class: hands, freezing, who is heard | `scripts/realclass/SilentModel.gd` |
| The silent class by hand, and its two bars | `scenes/realclass/Question.gd`, `QuestionBoard.gd` |
| Rules for work time: who needs help, how long they wait | `scripts/realclass/WorkModel.gd` |
| What can be the matter with a pupil's page, and who does which bit | `scripts/realclass/PageModel.gd` |
| The page under your hand | `scenes/realclass/PageSheet.gd` |
| Work time: walking, the view, edge marks | `scenes/realclass/WorkTime.gd`, `WorkRoom.gd` |
| Every timing and strength | `data/real_class/tuning.json` |
| Every line, English and Korean, and where it came from | `data/real_class/lines.json` |
| The mode's own diary | `scripts/realclass/RealClassLog.gd` |
| Choosing and practising the agreements | `scenes/realclass/Opening.gd` |
| Room, board, page, ending | `scenes/realclass/` |
| Tests | `scenes/dev/RealClassTest.tscn` |

The numbers in `tuning.json` are design guesses. They are not research findings, and nobody has
measured them. Change them after teachers have tried the piece.

## Who does what is drawn, not fixed

A pupil who always disrupts teaches the player to expect it from that pupil. So the roles change from
play to play, and nothing on screen says who has which one before the player can notice it.

| Role | How it is drawn |
|---|---|
| Who talks | From a shuffled list of all eight. Everyone comes up before anyone repeats, and never twice running |
| Why they talk | From its own draw, without looking at the pupil; never the same reason twice running |
| Who alone raises a hand at "Who knows?" | From its own shuffled list of eight. One time in eight it is the pupil who talked |
| Who raises a hand after waiting | Shuffled each play |
| Who has which idea, right or wrong | Shuffled each play; every pair a player can overhear differs |

- The draw is a pure function of a seed and a play number. The seed is made once per device and kept in the
  diary with the number of plays. A turn is used when class starts, so leaving early does not bring the same pupil back.
- `?class_seed=12` in the address sets the seed and starts at play 0, also in release builds. Use it when every
  player in a trial should meet the same order.
- The rules (`ReturnModel`) are never told which pupil it is. Strength, timing and talking back come from the
  reason and from what the player did. A test plays the same choices for all 24 pupil and reason pairs.
- Nobody gives a clue in the first six seconds of class.
- Pupils come in at the door in a shuffled order, and the camera and hints treat all eight alike.
- The things on the tray are for the pupil the player tapped or stands beside. With nobody chosen, the game asks
  who it is for. Reminding someone who is working gets "I'm working on it."

Left fixed, on purpose:

- Seats and desk partners. Each pupil has one partner, so everyone is a partner equally often, and a changed
  seating plan would give the talker away.
- Being called on with no warning makes anyone freeze, except the one pupil who is ready. That is the lesson.
- How many right and wrong ideas there are. The question needs both.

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
| Give a heads-up | Drag the note to a student. They write, hold up a page, and can answer when called |
| Who knows? | One pupil raises a hand. The lesson moves on at once and no other idea is heard |

Someone called on with no warning freezes. The teacher promises to come back, and after a while they can
answer. Three slips on the wall fill with the names of students who have been heard. Shading one part of
each bar ends the question; after 120 seconds only the bars are left. The summary has a second page for it.

Decided while building, because the design leaves it open:

- The question follows the two-minute lesson. The talker is quiet from then on, whatever happened before.
- Any student can be told ahead or called on.
- After partner talk nobody freezes. Pairs you did not get to raise a hand themselves.
- One pupil per play is ready from the start: calling on them first ends the question the same way "Who knows?" does.
- Three students heard also ends the question. The number is not shown as a goal or a result.
- The hand signal brings the class back from partner talk a little sooner; the talking piece shortens the
  time a student needs after a heads-up.
- The order of the cards changes nothing later. Wrong ideas are not marked; the two bars show the answer.

`?dev_screen=realclass&dev_question=door,signal` (debug web builds only) starts at the question.
`&dev_who=priya_quiet`, `&dev_case=friend`, `&dev_seed=12` and `&dev_play=3` choose the roles there.
`REAL_PART` runs one part of the test scene, so the parts can run side by side. The scene starts itself again with
a fixed 1/60 s per frame, so a busy computer cannot make it fail.

## What the player can see

| Cause | Before the first noise | What fits |
|---|---|---|
| The work is too hard | An empty page, an eraser going back and forth, crumbs | Start one together |
| Would rather be with the friend at the next desk | Leans over to one classmate, a note goes across, the classmate reads it, looks back and laughs; neither ever looks at the teacher | Moving either desk |
| Wants attention | Keeps checking whether the teacher is looking, taps, holds up a drawing of the teacher, then goes back to pretending to work; stops when the teacher turns to the board or stands close | A job, then naming how it went |

The game never names the cause, or a better choice, before the ending. No choice costs anything.

## The class that never stops

The teacher walks freely (arrow keys, WASD, or tapping the floor or a desk) and the view follows. While one
pupil is being helped the lesson clock and everyone else keep going.

- All seven pupils besides the talker get stuck, taking turns, fourteen times in all, at drawn moments. At most three things are open at
  once, the disruption included. Most raise a hand at once; about one in three goes quiet, only stops writing, and raises a hand
  after 15 seconds. A hand left up for 30 seconds comes down with the head on the desk, and goes up again later.
- One pupil also has the same reason to disrupt as in the board lesson, with the same rules and strengths.
- What is the matter shows on the page and is never said. **Uneven lines**: two dividing lines are in the wrong place;
  slide one and the pupil slides the other. **A wrong count**: the bottom number was counted wrong; put a finger on at
  least two parts and the pupil counts on and writes it again. **Nothing**: the page is right, finished or not; a tick in the box is enough.
  From the seventh page on there are two more. **An empty bar**: put one dividing line where one belongs and the pupil
  draws the rest; a line anywhere else is rubbed out again. **Too much shaded**: rub out one part and the pupil rubs out the other.
  How a page is drawn does not give away its kind.
  The first six pages bring the first three kinds twice. After that every three pages hold one new kind, one of uneven lines or
  a wrong count, and one page that is fine. Never twice running, and none belongs to a pupil.
- A pupil who finished a page with their own hand can show the one at the next desk: when that neighbour's hand has been up for
  9 seconds they lean over, and 6 seconds later the page is done. Each finished page can be passed on once. Whoever had the page
  done for them cannot. So a first step and walking on pays off later in the lesson, and the ending says who helped whom.
- The four things to do beside a student open when you tap that student, press Enter beside them, or reach the one you hear
  talking. Stopping beside somebody who is working, or finishing a page, opens nothing.
- Doing the pupil's bit as well (both lines, writing the number, shading for them) works, but the pencil goes down and the
  pupil sits looking at the teacher for 8 seconds. A tick on a page that is wrong brings the hand back up over the same mistake.
- Walk off before helping and the page stays as it was; walk off after a first bit and the pupil finishes alone.
- With a page open, left and right choose something on it, Enter does it, up and down walk away.
- A raised hand or talking out of view is heard from that side and gets a mark with the pupil's face at the edge
  of the view. Tapping the mark walks there. Nothing is told by sound alone. A pupil who is quietly stuck, or has
  given up waiting, gets no mark: noticing them is what walking round is for.
- Who gets stuck, when, and in which way is drawn per play, by its own draw. The rules never see who it is.
- The ending shows one line for each of the eight pupils: stuck without a hand up, hand up, teacher beside them, talking. No score.

`?dev_screen=worktime` (debug web builds only) starts there; `&dev_agreed=signal,token` sets the agreements.

## What it leaves alone

- The diary is `user://real_class.json` on the player's device. The game save is not written.
- The main game's recorder notes every key, click and half-minute. While this mode is open it is
  paused with the recorder's own switches, and switched back on the way out. Going from one lesson to the next keeps it paused. Its buttons are not logged.
  The click that opens the mode is still recorded as a raw click, like any click on those pages.
  The next half-minute pulse after leaving counts the time spent here as time in the game.
- Events already waiting from the main game can still go out in the usual way if the page loses focus.
  Nothing from this mode is among them.

## Wording

`lines.json` marks each line `design` (from the owner's design) or `added`. The English is written first; `{name}` and `{friend}` are filled in. All Korean lines are
drafts until a practising teacher has checked them. Everything is scripted; no AI is called.
