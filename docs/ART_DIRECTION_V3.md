# Art direction v3: "chalk light"

A lived-in elementary school in warm window light. The baseline screens were a white grid of
tiles, flat navy panels and web-style forms; this pass gives the same game one place, one pixel
density per distance, and one set of materials.

## Rules

| Thing | Rule |
|---|---|
| Pixel size | Classroom from above: 1 texel = 1 design px. Close-ups, hallway, title yard: 1 texel = 2 design px. Never mix inside one picture. |
| Light | Warm light falls from the windows on the left. Shade is violet, not black. |
| Chalkboard (`board`, `plate`) | Dark slate with a wood frame. Holds state: meters, titles, Coach Vee. |
| Paper (`paper`, `speech`) | Cream with ink text. Holds anything to read or decide: briefing, reflection, debrief, menus. |
| Coral | The one primary action on a screen. |
| Gold | Focus ring, chosen item, badge light. Never used to mark a "right" teaching move. |
| Type | Galmuri pixel face for titles and names. Pretendard for everything that has to be read, in both languages. The first page is all Galmuri (11 Bold at 24, 9 at 20), so that its few words sit on the same grid as its art. `Galmuri9-subset.woff2` is a reduced copy (Latin and 2,350 common Hangul) of Galmuri9 2.40.3, under the same licence file. |
| Emotion | Student faces keep their original twelve expressions; the stage never covers a face. |

## Feedback rule

Effects follow the judgment the game already made. Nothing highlights, orders or animates a move
before the learner picks it, and a move that did not land gets no celebration. Every new motion
is off under **Motion, shake & flashes: Reduced**, and every new sound obeys the sound setting.
The hallway and room walkers use their own random stream so scenery cannot change a lesson.

**Impact.** A result the game has already judged is also felt: a landed move knocks the desks, holds
for less than a tenth of a second and puffs chalk; a near miss taps; a miss sways and sounds dull;
an idea opening up adds scraps of paper. Only the view moves. Input, clocks and logs never wait.

**Lecture.** Each move has its own picture: Present writes on the board, Question has the student
stand, Wait dims the room to the clock and thinking dots, Repair wipes a figure and redraws it another way, Check raises
answer cards or hands. Direction, order and framing vary so a repeat is never the same twice.

**Capstone.** Its own room in a storm. Rain, tilt and the dark edge follow composure and order; one part of
the sky clears for each student who gets there; the closing scene follows the saved result. Losing closes gently too:
the rain eases, the screen straightens and the chair is stood up. A press skips the ending after 1.2 s.

**Hands-on activities** (`scenes/encounter/hands/`, switch in Settings, on by default). Pieces on
the desk while you talk (decimals and fractions lessons), drawing the figure yourself for Present,
wiping a figure and redrawing it on a number line (or as a bar) for Repair,
passing the talking piece for Redistribute. Optional and unscored; the buttons and number keys do
the same moves. The wait clock stands still while pieces or the drawing board are out. They add no
log events. With the switch off none of their nodes exist.

## Where things are

| Screen | Code | Art script |
|---|---|---|
| Classroom from above | `scenes/overworld/` | `tools/art/v3/paint.py`, `props.py`, `cast.py`, `seated.py` |
| One-to-one conversation | `scenes/encounter/Encounter*.gd` | `closeup.py`, `stage.py` |
| Lecture, group table | `scenes/encounter/ClassRow.gd`, `LessonRow.gd`, `LessonBoard.gd` | `classrow.py`, `closeup.py`, `raised.py` |
| Real classroom mode | `scenes/realclass/` ([notes](real-classroom-mode.md)) | `realclass.py` |
| Capstone | `scenes/encounter/CrisisStage.gd` | `capstone.py` |
| Hands-on activities | `scenes/encounter/hands/`, `scripts/Hands.gd` | `hands.py` |
| Hub menus as school objects | `scenes/ui/Hub.gd`, `HubUi.gd` | `school.py` |
| Hallway hub, badge ceremony | `scenes/ui/Hallway.gd`, `BadgeMoment.gd` | `hall.py` |
| Title | `scenes/ui/Login.gd`, `scenes/ui/TitleKit.gd`, `scenes/ui/TitleLogo.gd`, `scenes/ui/SchoolFront.gd` | `title_front.py` (school), `title_menu.py` (logo, die, buttons, sign-in card) |
| Story frames, briefing thumbnails | `scenes/cinematic/` | `cinema.py` |
| Panels, buttons, paper pages | `scripts/UiKit.gd`, `scenes/ui/HubUi.gd` | `ui.py` |

Three drawing rules keep the pictures honest:

- Chalk dust and flying paper are drawn behind the students (`Dust.burst(..., behind)`), so nothing lands on a face.
- A raised hand is part of the student's own portrait (`raised.py`), never a separate prop beside them.
- Door names hang below the hub menu at its measured height (`Hallway.hang_signs`), so a taller menu cannot cover them.

Each script writes straight into `assets/v3/`. Rerun one with `python tools/art/v3/<name>.py`
(Pillow and NumPy).

## Asset sources and licenses

| Asset | Source | License |
|---|---|---|
| `assets/v3/hall`, `stage`, `props`, `title`, `ui`, room backdrops | Drawn by the scripts in `tools/art/v3/`, written for this project | Same terms as this repository |
| `assets/v3/cast`, `assets/v3/portraits` | Cut and recoloured from the sprites, portraits and walk-sheet sources already in this repository | Same terms as this repository |
| `assets/v3/cinematic`, `assets/v3/thumbs` | Composed by script from the assets above | Same terms as this repository |
| Fonts, music | Already in this repository; no files added or replaced | Unchanged |
| Lesson, capstone and activity sounds (`chalk_a`, `wipe`, `rain`, `knock`, `snip`, `whisper`, `drum` and the rest) | Synthesised by `tools/bake_sfx.py` | Same terms as this repository |
| New sound cues (`stamp`, `open_mind`, footsteps) | Synthesised in code in `autoload/Sfx.gd`; `open_mind` is baked from that code to `assets/audio/sfx/open_mind.wav` | Same terms as this repository |

No outside images, packs, fonts, or audio were added, and no generation service was used.

## Checking that the learning design did not move

`scenes/dev/EventStream.tscn` plays one fixed session through a lecture, a discussion room, two
conversations, a group table and the capstone. `tools/qa/compare_events.py` compares the event
logs and final saved state of two builds. Set `HANDS=off` or `HANDS=use` to run it with the hands-on activities switched off, or
with every move that has one played by hand.
