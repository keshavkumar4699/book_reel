# Cloro design language: Dewey's library

_2 Dec 2026. **Every new screen reads this file first.**_

**Colour (2 Dec 2026):** the owner found the brown dampening, so Dewey and every colour around him moved to turquoise (§3.1).

**Status:** phase 1 is done (Dewey, the app icon and splash, and the foundations: `lib/ui/dewey/`, `lib/ui/library_palette.dart`, `lib/ui/chunky.dart`, `lib/ui/library_icons.dart`). Phase 2 starts once the owner approves Dewey's renders.

This follows the method from "the five design genres" video:
1. take the rules of the winner in our genre (Duolingo, in the Character genre);
2. find what to change;
3. add our own character, colour and voice.

Sources are at the end. Duolingo's own pages couldn't be opened from this environment (its network policy blocks them), so the facts come from search results quoting those pages. Anything from unofficial reconstructions is marked as such.

## 1. The idea

Duolingo builds everything around Duo: the brand, the app icon, the streak, the reminders and the widget. Cloro does the same around **Dewey**, a strict librarian owl. Your books live in his library, and he keeps you reading.

We take Duolingo's **system**:
- a character at the centre of everything;
- a path you follow;
- a daily habit loop with a streak;
- celebrations;
- chunky, tactile controls;
- a cheeky voice in every message.

We change the **skin and the meaning**:
- a painted library instead of flat geometry;
- a turquoise owl on cool mist and deep sea, with gold and coral, instead of Duolingo's bright green;
- reading instead of lessons;
- strict instead of playful.

### Take: patterns
- The mascot owns the brand. His face carries the streak, his voice the reminders, and his moods the widget.
- A full emotional range, drawn from simple shapes, silhouette first.
- A linear path home screen: one obvious next step, with review mixed in.
- A tactile UI: thick 3D buttons that press down, bold rounded shapes, thick borders, chunky progress bars.
- A habit loop:
  - streak, daily goal and freezes;
  - milestones, quests and leagues;
  - friend streaks, achievements and the widget;
  - smart reminders.
- Celebrations that get to the point fast and grow bigger on milestone days.
- Colours named in-world, each with a darker "lip" shade for depth.
- A display typeface with character, plus a rounded typeface for the interface.

### Never take: assets (trademark and identity)
- **Duo himself:**
  - his silhouette, proportions or green;
  - his name;
  - his poses from their art.
- **Typography and colour:**
  - Feather Bold (Duolingo's own typeface);
  - their colour names or values (the Feather Green family).
- **Art and sound:**
  - their characters (Lily, Zari, Bea…);
  - their illustrations;
  - the phoenix milestone;
  - their sounds.
- **Screens:** layouts copied screen for screen.
- **Marketing:** the words "Duolingo" or "Ghibli" in store or marketing copy.

**One thing to fix now:** Cloro's leagues already use Duolingo's tier names (Bronze, Silver, Gold, Sapphire, Ruby, Diamond in `server/src/habit/leagues.ts`). They get our own names (§6.8).

## 2. Dewey

### Who he is
- **The head librarian** of Cloro: your finished books live on his shelves.
- **Always strict.** He's dry and sarcastic about your *reading*, never insulting about *you*. He's proud when you earn it, and never lets it go to your head.
- **He has a job.** His face is your streak, his mood is your progress, and his voice is every reminder. Remove him and Cloro has no streak, no reminders and no home screen.

### How he's built (Duolingo's shape rules, our finish)
Duolingo builds its characters from simple geometric blocks (Duo starts as a circle, with pill-shaped feet). It designs silhouette first, uses exaggeration and varied shapes for humour, and frames art in empty space so it reads on small screens. Dewey follows the same rules:
- **Shapes:**
  - an egg-shaped body;
  - a round pale facial disc;
  - two round brass lenses;
  - triangular ear tufts;
  - a coral scarf band;
  - small wedge wings;
  - two pill feet.

  The silhouette must read at 24 px.
- **Finish (the difference): Ghibli-inspired, drawn in code.**
  - Soft two-tone shading: a base colour and one shadow tone. As in Duolingo's rule, a shadow is always darker than the colour it sits on.
  - Deep sea-blue outlines that vary slightly in width, never black.
  - A faint paper grain.
  - Rim light from the lamp.
- **Two levels of detail, and a glyph:**
  - **Mark:** face only (disc, glasses, eyes, tufts, scarf hint) for the app icon, tab bar, streak badge, notifications and the small widget.
  - **Glyph:** one colour, for the notification icon and themed app icons: glasses as rings, the beak punched out, the facial disc as a line, and the tufts angled out (upright tufts read as a cat's ears).
  - **Full:** painted body and props for the home screen, celebrations and big moments.
- **Moods are poses.** Each mood is a set of values for eyes, tufts, brows, beak, glasses, wings, tilt and props, and he blends smoothly between them. This is our version of Duolingo's state-machine-driven characters.
- **Idle life** (short, then still; nothing with reduced motion):
  - he blinks;
  - his glasses glint;
  - his feathers ruffle;
  - his beak moves when a line appears.
- **The tufts carry the emotion:** up when keen, flat back when angry, drooping when sad.

### His moods (the faces that replace the flame)
| Mood | When | Face | He says |
|---|---|---|---|
| Proud | today's goal met | eyes shut in a smile, chest out | "Goal done. Don't let it go to your head." |
| Pleased | reading today, on track | soft smile | "Better. Keep going." |
| Motivated | a session starts, or a comeback | wings up | "Up. Books won't read themselves." |
| Expectant | nothing yet, before your reading time | taps a pocket watch | "Almost reading time. I'm counting." |
| Worried | evening, streak at risk | clutches a book | "Your 12-day streak is wobbling." |
| Stern | still nothing late, or you skim | glasses down the beak, "Shh" wing | "Shh! That's not reading. Slow down." |
| Angry | a missed day saved by a bookmark | feathers puffed, steam | "I bookmarked yesterday for you. You owe me." |
| Heartbroken | streak broken | drooping, one tear, fogged glasses | "23 days. Gone. I need a minute." |
| Sleepy | reading past bedtime | nightcap, yawning | "Bed. The book will be here tomorrow." |
| Dusty | away 4+ days | asleep on the shelf, cobweb | "Zzz…" |
| Celebrating | book finished, milestone days | flapping, paper leaves falling | "A whole book. I'm not crying. It's dust." |
| Wise | word meanings, tips, report card | wing on chin, glasses glint | "'Sanguine': optimistic. Unlike me about your weekend." |

Screen readers hear the mood: "Dewey looks worried."

## 3. Foundations

### 3.1 Colour
Duolingo names its colours (after animals), keeps neutrals for text and borders, gives each colour a darker shade for depth, and keeps semantic colours for errors and warnings. Ours are named after the library, and they replace the seven category tints in `app/lib/ui/kit.dart`.

| Name | Hex | Lip (darker) | Role |
|---|---|---|---|
| Mist | `#EFF8F7` | | Page background (light) |
| Foam | `#FFFFFF` | | Cards and sheets (light) |
| Sea glass | `#CBE4E2` | `#A6CCCA` | Borders, tracks, dividers |
| Abyss | `#12333B` | | Text (12.4:1 on Mist) |
| Slate | `#4D676C` | | Secondary text (5.6:1 on Mist) |
| (disabled) | `#8FA9AB` | | Disabled, placeholders |
| **Coral** | `#CF4330` | `#9F2F20` | **The one action colour**: primary buttons, the current step (white text 4.7:1) |
| Turquoise | `#2CB9BC` | `#1B8C8F` | Dewey and his things (Abyss text 5.6:1) |
| Deep turquoise | `#0E7C82` | `#09585D` | Turquoise under white text: chosen chips, the streak pill (5.0:1) |
| Lamp | `#F2B544` | `#C68A1E` | Progress and rewards: bars, done steps, stamps (Abyss text 7.3:1) |
| Fern | `#2B7D45` | `#1E5C32` | Success only (white text 5.1:1) |
| Lagoon | `#2364A8` | `#194B80` | Links and information (white text 6.1:1) |
| Berry | `#BB2D44` | `#8C1F32` | Errors and danger only (white text 5.9:1) |
| Deep sea | `#0D2127` | | Page background (dark) |
| Deep sea cards | `#15313A` | | Cards (dark) |
| Seafoam | `#E3F6F4` | | Text (dark, 14.8:1 on Deep sea) |
| Lamp glow | `#FFCE73` | | Progress on dark |

Dewey himself is turquoise (`#2CB9BC`, shaded `#1A8E92`), with a pale face, gold eyes, brass glasses, a coral scarf (`#F26A4F`) and deep sea-blue lines (`#163E46`).

**Rules:**
- One Coral action per screen.
- Lamp means progress or reward, and nothing else.
- Fern only for success, and Berry only for errors.
- No pure black or grey: text is Abyss (or Seafoam on dark), and neutrals lean to sea glass.
- Inside paintings, any colour goes: skies, plants, book covers.
- Text is at least 4.5:1; the disabled grey marks only disabled items.

### 3.2 Type
Duolingo pairs a display face drawn from its mascot (Feather Bold) with a rounded interface face (DIN Next Rounded). Ours:
- **Display: Fraunces** (open-source, SIL OFL; in `assets/fonts`). It's a soft old-style serif with chunky heavy weights, so it reads bookish where Duolingo reads sporty. Weight 800–900 with soft corners (`displayStyle()` in `lib/ui/chunky.dart`), for:
  - big numbers (streak, cards, stats);
  - celebration titles;
  - screen titles.
- **Interface: Nunito** (already bundled). Body 400–600; labels and buttons 800.
- **Scripts:** the bundled Fraunces is its Latin subset (from Fontsource's package). Other scripts (Hindi, Bengali, Arabic, Russian, Chinese) fall back to the phone's fonts, as the rest of the app does.
- **Buttons:** upper case, 800, letter-spacing 0.8 (Duolingo's convention, which reads as tactile).
- **Everything else:** sentence case. Reading fonts stay as they are: the book's text is content, not interface.

### 3.3 Shape and depth
- **Radius:** 16 for buttons and cards, 12 for chips, full pill for counters, circles for path steps.
- **Borders:** 2 px solid Sea glass. No hairlines.
- **Depth comes from a lip, not a blur:**
  - a 4 px bottom edge in the colour's lip shade under buttons, path steps and tappable cards;
  - 2 px under static cards.
- **Paper:** surfaces carry a faint grain, and cards may take a library-card look (a ruled header line, a punched corner).
- **Whitespace over boxes.** Duolingo's core-tabs refresh moved to whitespace around components instead of forcing containers around them, with header sizes tiered by each tab's purpose. We do the same.

(Duolingo's lip depth and radius come from unofficial reconstructions: about 4 px and 16 px.)

### 3.4 Icons
Duolingo's tab icons are thick, rounded and themed (a birdhouse for Home, a chest for quests). Ours:
- **Style:** a thick-stroke, rounded set in two tones (fill and lip shade), drawn in code in Dewey's style, replacing Material icons and emoji in the interface.
- **Library-themed set:**

  | Icon | Drawing |
  |---|---|
  | Home | an arched library door |
  | Read | an open book |
  | Shelf | three spines |
  | Leagues | a bookend trophy |
  | Library card | a card with a punched corner |
  | Assignments | a wax-sealed letter |
  | Bookmark (freeze) | a ribbon |
  | Ink (currency) | a drop |
  | Keepsake box | a small chest with a book clasp |

### 3.5 Illustration
- **Silhouette first:** a key shape must read in a second.
- **Space:** art is framed in Mist or Deep sea so it never crowds the controls.
- **Light:** warm and soft, with sun shafts and dust motes in the library. The window follows the time of day.
- **Finish:** painterly but simple, with two tones and soft edges. No gradients for their own sake, no glassy highlights, no purple neon.

### 3.6 Motion
Duolingo's motion team names "Get to the point" as a rule: respect the learner's time and don't bury the payoff. Its streak tests found that milestone animations lifted 7-day retention for new learners by 1.7% (Duolingo-reported). Our rules:
- **The payoff within a second.** The big number, the stamp and Dewey's reaction come first; flourishes follow.
- **Springs, not fades.** Sheets, buttons and cards settle with a slight overshoot, like real objects.
- **Character motion:** Dewey squashes and stretches on big moments. Counters roll up, and bars bounce as they grow.
- **Milestones are bigger** (7, 30, 100, 365 days, a finished book). Ordinary days stay short.
- **Reduced motion:** everything shows its final frame. Nothing loops forever.

### 3.7 Sound and haptics
Duolingo's success chime is short and simple, and becomes a cue for reward. Ours:
- **Button press:** a soft wooden *thock* and a click haptic.
- **Goal met:** a book thump and Dewey's single *hoo*. This is Cloro's signature sound, and it also plays when a reminder is tapped open.
- **Streak stamp:** an ink stamp *thunk*.
- **Errors:** a low page rustle; no buzzers.
- **Settings:** everything follows the phone's silent mode, a Sound setting and the existing Vibration setting.

### 3.8 Voice
Duolingo celebrates freely ("bust out the exclamation points"), stays supportive after mistakes, and adapted its characters' sarcasm language by language. Dewey's voice:
- **Strict and dry.** He's sarcastic about the reading, never about the reader.
- **Celebrations are grudging:** "Acceptable." "Fine. That was good."
- **Short:**
  - one idea per line;
  - notifications under 90 characters;
  - the book, chapter, streak or cards left named whenever known.
- **Translation:** translators adapt the sarcasm, not word for word. In languages where scolding reads as rude, his firmness stays and the bite softens.
- **Never:**
  - insults about the person's intelligence, body or life;
  - threats;
  - guilt about anything but reading;
  - messages at night.

## 4. Components

| Component | Built like | Use |
|---|---|---|
| **Chunky button** | radius 16, 4 px lip; pressing drops it 4 px and hides the lip (90 ms); thock and click haptic | Primary (Coral), secondary (Foam, Sea glass border and lip), reward (Lamp, Abyss text), danger (Berry), plain text |
| **Card** | Foam, 2 px border, 2 px lip (4 px when tappable), grain | Lists, stats, the library card |
| **Progress bar** | 16 px pill on a Sea glass track; Lamp fill with a lighter stripe along its top; bounces on growth | Today's goal, a book, assignments |
| **Counter pill** | pill with icon and number in Fraunces, 2 px lip | Top bar: Dewey and streak, bookmarks, ink |
| **Dewey badge** | Dewey's face (mark) in his current mood, a Lamp ring filling to today's goal, the streak number | The tab bar, top bar and reels; replaces the flame |
| **Speech bubble** | Foam, 2 px border, rounded tail to Dewey | Every line Dewey says |
| **Dewey's note** | a bottom sheet: his face, one line, one chunky button | Replaces toasts for anything he'd say: feedback, freezes, mistakes |
| **Stat tile** | small card: a label in caps and a Fraunces number, coloured top band | The session complete screen, report card |
| **Chips and segments** | chunky, with lip; the chosen one sinks | Filters, plan length |
| **Tab bar** | five drawn icons; the chosen tab sits on a lit tile with a small lamp glow | Main navigation |

## 5. Navigation (proposal for phase 2)

Duolingo's tabs centre on progress: home path, practice, leaderboard, quests, profile. Ours:

| Tab | Holds |
|---|---|
| **Home** | the reading path with Dewey (today the Journal) |
| **Read** | the reels |
| **Shelf** | your books, with the Notebook as a section |
| **Leagues** | leagues, assignments, reading buddies |
| **Library card** | profile, report card, stamps, settings |

## 6. Screens and systems: Duolingo's, then ours

| Duolingo | What it does | Cloro |
|---|---|---|
| The path home screen | One linear path of steps, new material mixed with review; you always know the next step | **The reading path** (§6.1) |
| Lesson | A short session with a top progress bar | **A sitting**: reels with the Dewey badge and today's bar |
| Lesson complete | Stat tiles (XP, speed, accuracy), a character, Continue | **Session complete**: Cards, Minutes, Focus % (not skimmed), Dewey's verdict |
| Streak and its screen | A daily streak; a screen when extended, bigger on milestones (+1.7% D7, reported) | **The stamp**: Dewey stamps today on your library card; milestones grow; at 100 days he wears a mortarboard |
| Streak freeze | Covers a missed day; holding two raised DAU by 0.38% (reported) | **Bookmarks**: hold up to two; using one makes Dewey angry |
| Streak repair | Restores a broken streak | **Repair**: a Lite perk once a month (exists) |
| Streak wager | Bet gems on keeping 7/14/30 days without freezes | **Dewey's Dare**: bet Ink on 7/14/30 days, no bookmarks |
| Streak Society | A club for long streaks | **The Night Owl Society**: 365 days and up |
| Friend streak | Shared streaks with up to 5 friends; learners with one are 22% more likely to finish the day's lesson (reported) | **Reading buddies**: up to 5; both read each day or the shared streak breaks |
| Daily quests | Three a day, easy to hard; a chest when all are done | **Assignments** from Dewey, opening a **keepsake box** |
| Monthly challenge | Quest-based, so it can't be gamed with one burst | **Monthly badge**, e.g. "December: read on 20 days" |
| Friends quests | A weekly joint goal with a friend | **Book-club assignment** with a buddy |
| Leagues | Weekly; 10 tiers; matched by habit and time zone; top players move up | **Binding leagues** (§6.8), ranked by cards read properly |
| XP | Points per lesson | **Cards read properly**: no new unit; skimmed cards earn nothing |
| Gems | Currency for freezes, wagers, cosmetics | **Ink**, for bookmarks, dares, Dewey's outfits and library decor |
| Hearts | Mistakes cost lives | **Not taken.** Reading isn't a test; skimming lowers a sitting's Focus %, and Dewey shushes |
| Achievements | Badges for milestones and personal bests, on the profile, shareable | **Stamps** on your library card, in bronze, silver and gold ink |
| Profile | All rewards in one place | **Library card** (§6.7) |
| Widget | Duo's mood under the streak counter, more panicked until you practise; widget users retain better (correlational); a post-lesson promo made installs soar | **Dewey's widget** (§6.4) |
| Reminders | Pre-written templates chosen per learner by a bandit algorithm, with a recency penalty and a 2-hour conversion signal | **Dewey's reminders** (§6.5) |
| Onboarding | Mascot-led; daily goal first; a lesson before sign-up | **Dewey's welcome** (§6.6) |
| Super | Premium with its own look | **Lite**: Dewey in gold-rimmed glasses; the premium screen is his |
| Year in Review | A personal recap to share | **Dewey's annual report**, every December |
| Time Spent Learning Well | Minutes on the path, plus half the minutes in other lessons | **Time reading well** (§6.9) |

### 6.1 Home: the reading path
- **Top bar:**
  - left: the book switcher (its cover as a chip, like Duolingo's course flag);
  - right: the Dewey badge (streak), bookmarks and ink.
- **The path:** your book as a winding path of round steps over the painted library, with the window following the time of day.
  - **One step is one sitting:** your daily goal's worth of cards. The path doubles as Dewey's plan: "12 sittings to the end".
  - **Chapters are units:** a banner in the book's cover colour with the chapter title and a Contents button (Duolingo's guidebook).
  - **Step states:**
    - done: Lamp, with a check;
    - current: Coral, with a pulsing ring, a CONTINUE bubble and Dewey perched beside it;
    - ahead: Sea glass.
  - **Special steps:**
    - review (a magnifier: recall cards);
    - reflect (a quill);
    - a keepsake box at 25, 50 and 75% of the book;
    - at the end, the book lands on Dewey's shelf.
- **Speech:** Dewey speaks from beside the current step, one line, in his current mood.

### 6.2 Reels
- **Side buttons:** the Dewey badge replaces both the flame and the goal flag. Then Like, Save, Note, Share, Listen and More, in the new icon set.
- **Dewey pops in only at key moments:**
  - at today's goal (proud, about 2 s);
  - at a chapter's end (a nod);
  - when you skim ("Shh!", replacing the "Too quick to count" toast);
  - after midnight (sleepy);
  - on a comeback ("Look who's back.").

### 6.3 Big moments
- **Goal met:** full screen.
  1. Dewey proud.
  2. The streak number rolls +1, and he stamps today's date on your card.
  3. The week's stamps show, with Share.
- **Bookmark used:** Dewey angry, holding the ribbon: "I bookmarked yesterday for you. Don't make it a habit."
- **Streak broken:** Dewey heartbroken, with Repair (Lite, monthly) or Start again.
- **Milestones and finished books:** bigger versions with confetti of paper leaves, each with a share card.

### 6.4 Dewey's widget
- **Sizes:**
  - small: his face in his current mood, the streak, "6 cards left";
  - medium: adds his line and a READ button.
- **Live:** his mood moves through the day (expectant, then worried, then stern) and settles to proud once you've read. A tap opens the next reel.
- **The offer:** shown after the first goal you meet: "Put me on your home screen. I'll keep an eye on you."

### 6.5 Dewey's reminders
- **Templates:** a pool of lines per mood, each tagged with conditions ("has a streak", "has a book in progress", "a bookmark is available", "goal not met"). Only lines whose conditions hold can be picked, which is Duolingo's "eligibility".
- **Picking a line:** on the phone, each template keeps its rate of "read within 2 hours of being sent". A line is picked at random, weighted towards the better rates, with a recency penalty that fades over days so no line repeats soon. This is a simple version of Duolingo's recovering bandit, which scores templates only against learners like you.
- **The ladder (several a day):** reminders escalate from your reading time (T) and stop the moment today's goal is met. Each carries Dewey's face in that mood, with **Read 1 card** and **Not today**. Not today silences the rest of the day, and he sulks next morning.

  | When | Mood | Example |
  |---|---|---|
  | T | Expectant | "Reading time. I saved your page in Pride and Prejudice." |
  | T + 2 h | Stern | "Still nothing. The books are talking about you." |
  | 7:30 pm | Worried | "Your 12-day streak needs 6 cards. Tonight." |
  | 9:00 pm | Angry | "I am not cleaning up a broken streak. 6 cards." |
  | 10:15 pm | Heartbroken | "Fine. I'll sit here in the dark. With your streak." |
  | next morning | Angry | "You missed yesterday. I noticed. I always notice." |
  | after 4 ignored days | giving up | "These reminders don't seem to be working. I'll stop. For now." Then once a week. |

- **Limits:**
  - at most 5 a day;
  - quiet hours 10:30 pm–8 am, adjustable;
  - Android may deliver a few minutes late.
- **Sunday:** "Your report card is ready. Brace yourself."

### 6.6 Dewey's welcome
1. Dewey introduces himself: "I'm Dewey, head librarian. I keep readers honest."
2. **Daily goal**, with his reaction to your choice ("Ambitious. I'll hold you to it.").
3. **When you read:** this sets the ladder.
4. **Genres.**
5. **First sitting:** straight into the first book.
6. **Notifications are asked for after the first sitting,** once you've seen the point: "I'll need to nag you. It's for your own good." There's still no account required.

### 6.7 Library card (profile)
- **The card:** your name, "member since", and the Dewey badge.
- **Dewey's report card (weekly):**
  - grades for Consistency (days read), Focus (how little you skimmed), Volume (cards against your goal) and Books;
  - his teacher's comment;
  - shareable.
- **Stamps:** milestones and personal bests ("Most cards in a day").
- **Stats:** one big number per section, with Dewey's one-line reading of it.
- **Below:** your finished-books shelf and your buddies.

### 6.8 Binding leagues
- **Tiers:** ten, named after how books are bound, replacing Duolingo's tier names:
  1. Paperback
  2. Hardcover
  3. Clothbound
  4. Gilt-edged
  5. Leather-bound
  6. Illuminated
  7. First Edition
  8. Rare Book
  9. Special Collection
  10. The Archive
- **Season:** weekly, from Sunday in your time zone.
- **Ranking:** cards read properly; skimmed cards don't count.
- **Moving:** the top players go up and the bottom go down; today's 5 and 5 in groups of 24 can stay.
- **Privacy:** you can opt out.

### 6.9 Time reading well (our north-star metric)
Duolingo optimises "Time Spent Learning Well": minutes on the path plus half the minutes in other lessons, aiming for more learners at 15+ minutes a day. Our version:
- **The formula:** minutes on cards that counted, plus half the minutes listening.
- **The target:** the share of readers at 10+ such minutes a day.

A change that raises time in the app but lowers this has failed (as in `docs/UX_DESIGN.md` §11).

## 7. Checklist for every new screen
- [ ] One job, and one Coral button at most.
- [ ] Dewey is present if the screen has something to say. He speaks in a bubble or a Dewey's note, not a toast.
- [ ] Colours come only from §3.1, with no new tints; text is at least 4.5:1.
- [ ] Fraunces for big numbers and titles, Nunito for everything else; buttons are upper case.
- [ ] Depth is lips, not shadows; 2 px borders; radius 16.
- [ ] Drawn icons from §3.4, with no emoji in the interface.
- [ ] Motion settles with springs, the payoff comes within a second, and reduced motion shows the final frame.
- [ ] Copy is in Dewey's voice (§3.8), translated into all 8 languages.
- [ ] Empty and failure states are designed, with a next step.

## 8. Build order
1. **Foundations and Dewey (done):**
   - palette tokens;
   - Fraunces;
   - chunky components;
   - the drawn icon set;
   - Dewey with all 12 moods and idle life;
   - the app icon, splash and logo.

   Renders go to the owner for approval before anything builds on him.
2. **Home and reels:** the reading path, sittings and session complete, the stamp and streak screens, the Dewey badge in reels, and his pop-ins.
3. **Reminders and onboarding:** the template picker and ladder, plus Dewey's welcome.
4. **Widgets.**
5. **Library card and leagues:** the report card, stamps, assignments and keepsake boxes, and the binding leagues.
6. **Ink, the shop and extras:**
   - bookmarks;
   - Dewey's outfits and library decor;
   - Dewey's Dare and reading buddies;
   - the annual report.

Each phase ships with translations, tests, docs, CI and an APK.

## Sources
- Duolingo brand guidelines: [colour](https://design.duolingo.com/identity/color), [illustration](https://design.duolingo.com/illustration), [characters](https://design.duolingo.com/illustration/characters), [shape language](https://design.duolingo.com/illustration/shape-language), [logos](https://design.duolingo.com/identity/logos), [writing: tone](https://design.duolingo.com/writing/tone), [writing: voice](https://design.duolingo.com/writing/voice)
- Duolingo blog:
  - [Shape language: Duolingo's art style](https://blog.duolingo.com/shape-language-duolingos-art-style/), [How to draw Duo](https://blog.duolingo.com/how-to-draw-duo-the-owl/), [Building character](https://blog.duolingo.com/building-character/), [How Zari, Lin, Lucy, Bea and Lily came to life](https://blog.duolingo.com/duolingo-female-character-origin-stories/), [Giving our characters voices](https://blog.duolingo.com/character-voices/), [Lip-syncing (visemes)](https://blog.duolingo.com/world-character-visemes)
  - [The new home screen (path)](https://blog.duolingo.com/new-duolingo-home-screen-design), [Core tabs refresh](https://blog.duolingo.com/core-tabs-redesign/), [The widget](https://blog.duolingo.com/widget-feature)
  - [The streak and habit research](https://blog.duolingo.com/how-duolingo-streak-builds-habit/), [Streak milestone animation](https://blog.duolingo.com/streak-milestone-design-animation/), [Tips for keeping a streak (wagers)](https://blog.duolingo.com/tips-for-maintaining-streak/), [Protecting streaks](https://blog.duolingo.com/protecting-streaks-from-site-issues/)
  - [Friend Streak lessons](https://blog.duolingo.com/product-lessons-friend-streak/), [Friends Quests](https://blog.duolingo.com/friends-quests/), [Leagues and leaderboards](https://blog.duolingo.com/duolingo-leagues-leaderboards/), [Achievements](https://blog.duolingo.com/achievement-badges/)
  - [How Duo picks notifications](https://blog.duolingo.com/hi-its-duo-the-ai-behind-the-meme/), [Time Spent Learning Well](https://blog.duolingo.com/time-spent-learning-well/)
- Research: [Yancey and Settles, "A Sleeping, Recovering Bandit Algorithm for Optimizing Recurring Notifications" (KDD 2020)](https://research.duolingo.com/papers/yancey.kdd20.pdf)
- The 2019 rebrand: [Creative Bloq on Feather Bold](https://www.creativebloq.com/news/feather-bold), [Design Week](https://www.designweek.co.uk/duolingo-rebrand-avoids-silicon-valley-tropes-and-reflects-companys-quirky-personality/), [Monotype on the typeface](https://cms-prod.monotype.com/resources/duolingo-custom-font-inspired-their-owl-mascot-duo)
- Unofficial reconstructions (button lip, radius, palette values): [open-design.ai](https://open-design.ai/systems/duolingo/), [Blake Crosley's guide](https://blakecrosley.com/zh-Hant/guides/design/duolingo), [brand-atoms](https://brand-atoms.pages.dev/palettes/duolingo), [Josh Comeau's 3D button](https://www.joshwcomeau.com/animation/3d-button/)
- Mascot marketing: [TechCrunch on the "death of Duo"](https://techcrunch.com/2025/02/18/duolingo-killed-its-mascot-with-a-cybertruck-and-its-going-weirdly-well), [Fast Company](https://www.fastcompany.com/91313082/duolingo-dead-duo-owl-social-media-campaign)
