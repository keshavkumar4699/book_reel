# BookReel — UX & UI Design Guidelines

| | |
|---|---|
| **Companion to** | [`DESIGN.md`](./DESIGN.md) |
| **Status** | Draft v1.0 (Revision 22) |
| **Date** | 2026-11-30 |
| **Lenses** | Behavioural psychology · Interaction & visual design · Flutter engineering |

---

> **Revision 2 (after first device tests).** Testing on a phone showed the "printed page" reader felt like a book and lost attention quickly. The reader now follows a **social-reel** style (§5.2 is superseded by this note):
> - **Snack cards** by default: 1–3 sentences (12–55 words), larger sans text revealed line by line.
> - Each card is a **post**: book avatar + title + chapter header, the author's words, and an always-visible action row (Like · Save · Note · Share · Listen) directly under the text.
> - **Gestures**: double-tap = like (heart burst), tap a sentence = highlight, swipe left = save, swipe right = share, long-press a word = meaning; a one-time guide teaches them.
> - **Calm study vibes**: hand-drawn animated scenes (forest, café, rain, ocean, night, paper) behind a tinted glass card, with gentle parallax while scrolling. Static under "Remove animations"; can be turned off.
> The ethical guardrails in §8 still apply: finite sessions, the session-complete ending, no like counts or public comparisons on cards, calm notifications.

> **Revision 3 (full-screen lyric cards + AI direction).** Cards now fill the whole screen with **lyric-style typography**: the text is split into lines at the AI's emphasised phrases and at clause breaks, the most important phrase is shown very large in the accent colour, supporting phrases in large serif italic, and lines animate in one after another. Text size is fitted to the screen (short cards get big text). Actions sit in a Reels-style right rail with the book shown bottom-left. On paid tiers the AI also picks the **scene** per chapter (Auto, crossfading when the setting changes) and plans the **soundtrack** like a film score.

> **Revision 4 (calm reels: colour, type and space).** Device feedback on Revision 3: text colours sometimes clashed with the scene, large and small type on one card did not sit well together, and text filled the screen. What changed, and why:
>
> | Change | What the reader sees | Basis |
> |---|---|---|
> | **Colours come from the scene** | Each scene has its own palette: a tinted off-white for text (parchment on the forest, latte on the café, moonlight on the night sky), one warmer or brighter tone for emphasis, and a shade over the scene in the scene's own darkest hue. The bright meadow gets dark ink on a light veil instead. No pure white, no grey overlay. | Pure white on dark "vibrates" and blooms (halation), worse for the roughly 30% of people with astigmatism; Material's dark-theme text is white at 87%, not 100%. A scrim that is darker where text sits is the standard fix for text over images. [1][2][3][4] |
> | **Measured contrast** | Body text has at least **7:1** contrast (WCAG AAA) wherever it sits; every colour and control has at least **4.5:1** (AA) everywhere. | WCAG 1.4.3 / 1.4.6. The numbers are checked on the *rendered* scenes at their brightest spots (`app/test/ui/scene_palette_test.dart`), not estimated. [5][6] |
> | **One size per reel** | Every line on a reel has the same size. The one line worth making big gets a **spotlight reel of its own**, in the book's display font. Emphasis inside a reel is colour and weight only, and never more than 40% of the reel. | Mixed sizes on one screen compete for attention; separating them keeps both readable. Spotlights are rare (at least 4 reels apart with AI direction, 7 without) so they stay special. |
> | **Room to breathe** | Text sits in the middle of the screen at the reader's own size, never enlarged to fill. Text that would not sit comfortably (long sentences are common in classics) **continues on the next reel**, split where a clause or sentence ends. | Line length and white space matter more for comfortable reading than raw size. The split follows the screen, the font size and the chosen card length. |
> | **Fonts fit the book** | Each book gets a body and a display face that suit what it is: seven voices (classic, romance, fantasy, sci-fi, suspense, modern, playful). The AI chooses on paid tiers; on-device rules use genre tags, the title and the opening pages. One font for everything (for example Atkinson Hyperlegible for low vision) is still a setting. | Genre conventions in book typography: readable serifs for fiction, clean sans for non-fiction and sci-fi, with the genre signal carried by the display face. Body faces were chosen for reading first. [7] |
>
> Sources: [1] [UX Design Institute, designing for dark mode](https://www.uxdesigninstitute.com/blog/dark-mode/) · [2] [Material Design, text legibility](https://m2.material.io/design/color/text-legibility.html) and the [dark theme codelab](https://codelabs.developers.google.com/codelabs/design-material-darktheme) · [3] [Nielsen Norman Group, text over images](https://www.nngroup.com/articles/text-over-images/) · [4] [Smashing Magazine, accessible text over images](https://smashingmagazine.com/2023/08/designing-accessible-text-over-images-part1) · [5] [W3C, Understanding Contrast (Enhanced)](https://w3c.github.io/wcag/understanding/contrast-enhanced) · [6] [MDN, colour contrast](https://developer.mozilla.org/en-US/docs/Web/Accessibility/Understanding_WCAG/Perceivable/Color_contrast) · [7] [Lulu, which font for my book](https://blog.lulu.com/which-font-should-i-use-for-my-book/) and [Kindlepreneur, typography by genre](https://kindlepreneur.com/book-cover-typography-font/). The dark-mode and genre sources are design guidance rather than controlled studies; the contrast targets are the WCAG standard.
>
> Revision 3's "text fitted to the screen" and "very large phrase on the same card" are superseded. Everything else stands: full-screen reels, the right-hand action rail, gestures, AI scenes and soundtrack.

> **Revision 5 (scene sounds instead of AI music).** The AI soundtrack is gone: licensing music for use inside an app is costly and uncertain. Instead **each scene has its own ambient sound** (rain on the window for Rain, café murmur for Café, waves for Ocean, a crackling fire for Snow, soft brown noise for Paper). It is on for every tier, follows the scene (including Auto scenes) with a crossfade, never pauses the reader's own music app, and one tap on the speaker mutes it for readers who prefer their own music. Steady natural sound also doesn't compete with the words the way speech or music with lyrics can (the "irrelevant speech effect"), so it suits reading better than songs. §6.5 is superseded.

> **Revision 6 (one immersive place, compact settings, smooth reels).** Device feedback: stock Android popups and lists broke the mood, the settings page showed every option at once, the streak and goal pills on reels did nothing, and the app felt a little slow. What changed:
>
> | Change | What the reader sees |
> |---|---|
> | **Our own UI, in the scene's colours** | Every sheet, dialog, menu, option list, toast, switch, slider, chip, time picker and the tab bar is drawn by the app (`app/lib/ui/kit.dart`), tinted with the current scene's palette (deep pine glass on Forest, espresso on Café, a warm veil on Meadow) and laid over the scene itself. No Material ripples, popup menus, snack bars or system dialogs remain. |
> | **One scene everywhere** | The reader's scene sits behind Today, Library, Notebook, Friends and Settings under an even veil, and pages cross-fade, so moving around feels like staying in one place. It moves on Today and in the reader; lists sit on a still frame of it. A floating glass dock replaces the tab bar. |
> | **Toasts that stay out of the way** | Confirmations ("Saved to your Notebook") drop in just below the top bar, leave on their own and let touches through, unless they offer an action ("Add note"). |
> | **Sheets you can flick away** | Sheets rise from the bottom; drag the handle down, tap outside or press Back to close. Text fields in them stay above the keyboard. |
> | **Reels-style share arrow** | The share button is the curved arrow of reels apps, on the rail, the swipe hint and every share button. |
> | **Tappable flame and flag** | The flame opens **Your streak** (this week day by day, best run, freezes left). The flag opens **Daily goal** (progress, daily or weekly, size, reminder, habit anchor). Today's ring and streak open the same sheets. |
> | **Compact settings** | One short list in five groups. Each row shows its current value ("Forest", "On · 60%", "Book's own fonts · 22") and opens a focused sheet; simple on/off options switch in place. |
> | **Smoother** | Scenes paint their still parts once into an image and draw only light motion (fireflies, rain, snow, stars) with pre-blurred sprites, about 30 times a second. Nothing is blurred per frame, the scene no longer repaints while reels scroll (Revision 2's parallax is gone), and it stops when hidden or in the background. Reel entrances move layers instead of rebuilding the card each frame; hard words are found once per reel; covers decode at the size shown; text has one small shadow. CI now builds **release** APKs, which run several times faster than debug builds. |
>
> Accessibility is unchanged or better: every control has a label and its actions for screen readers (switch state, slider up and down), targets are at least 48 dp, and the kit's colours are checked for every scene: text on sheets ≥ 7:1, secondary text and button labels ≥ 4.5:1 (`app/test/ui/kit_test.dart`).

> **Revision 7 (adjustable highlights, a real profile, a natural voice).**
>
> | Change | What the reader sees |
> |---|---|
> | **Highlights you can shape** | A tap still highlights the sentence at once, and now shows two handles (a caret with a round knob, like text selection) and a small toolbar: four colours, note, copy, remove, done. Dragging a handle snaps to whole words and can run across sentences on the reel; dragging one past the other swaps them. The reel holds still while adjusting; a tap elsewhere finishes. Tapping a highlight picks it up again; overlapping highlights merge (notes kept). |
> | **Profile, Instagram style** | Avatar (photo, emoji or initial; a ring once today's goal is done), books / streak / saved, name and pronouns, @username, bio, what you're reading, favourite genres, Edit profile and Share profile, a shelf of book circles with progress rings, and tabs for saved quotes (a grid), books and stats. No follower counts, no public likes: the ethical guardrails (§8) still hold. |
> | **A natural reading voice** | Listen uses a neural voice that sounds close to a person reading, with four voices and a speed setting. Audio is kept on the phone (instant, offline replays) and the next reel is fetched while one plays, so listening flows. The phone's best installed voice takes over offline. |

> **Revision 8 (a light or dark app; scenes are for reading; on-device AI on Free).**
>
> | Change | What the reader sees |
> |---|---|
> | **Appearance** | Today, Library, Notebook, Friends, Settings, Profile and onboarding use a plain theme: warm paper-white with an ember accent, or warm near-black with an amber one. **Settings → Appearance** offers *System default* (follows the phone), *Light* or *Dark*. |
> | **Scenes belong to reading** | The forest, café or rain appears only in the reader (and its session-end screen), so opening a book feels like stepping into it. Sheets opened while reading still wear the scene. Onboarding shows the scene you pick in a small window. |
> | **On-device AI (Free)** | Settings → On-device AI downloads a small model once (345 MB; a 2 GB one on phones with 8 GB of memory). It then adds recaps and quick checks every few minutes of reading, a teaser for the next chapter and "in this sentence" word meanings, all on the phone, free and offline. It can be paused or removed; phones that can't run it say why. |

> **Revision 9 (Cloro: black and white, no boxes).** The app is named Cloro. Every screen is built from black, white and greys: black (light) or white (dark) buttons, switches, chips, sliders and the selected tab. The logo red appears only on the logo, the streak flame, the liked heart and badges. Lists of options have no boxes and no lines between similar options, just one line between groups, as in Instagram and YouTube; row icons are plain. The reader keeps its scene, with menus in the same neutral black or white. Details: `docs/CLORO_PLAN.md` §3.

> **Revision 10 (day and night scenes; the scene follows your mood).**
> - **Scenes:** 4 by day (Meadow, Forest morning, Beach, Snow day) and 4 by night (Night, Rain, City, Café). The three new day scenes have dark text on a light veil, contrast-tested like the others. The picker shows DAY, then NIGHT.
> - **Mood:** while Cloro is learning (the first 15 answers, or two weeks), opening a book asks **"How are you feeling?"**, at most every 3 hours. There are seven moods, plus "Not now". The book opens in that mood's scene, by day or by night.
> - **Prediction:** after learning, Google's **Gemma** predicts the mood for this part of the day: on the phone when Gemma is downloaded, otherwise on the server. The reader's own habit is the fallback. A small **"😌 Calm · change"** chip shows for a few seconds; a tap corrects it, and corrections count double. A check-in comes about once a week.
> - **Privacy:** only the mood log (when, mood, minutes read) is ever used.
> - **Settings:** Settings → Mood turns this off, or stops the asking.
>
> Details: `docs/CLORO_PLAN.md` §5 and §8.

> **Revision 11 (Strava-style profile; following).**
> - **Following:** you follow readers one way, and the profile shows public **followers · following** counts. Revision 1's "no follower counts" guardrail is retired for these two numbers only; kudos counts stay private. Tap a count for the list, with Follow / Following buttons. Find people by @username; an invite code still makes two readers follow each other.
> - **Profile header:** photo, name · pronouns, the counts, bio, what you're reading and up to 3 genres.
> - **Profile body:** one flat scroll of This week (bars), Streak (with the heatmap), Stats (this year / all time), Trophies, Books and Saved quotes.
> - **Edit profile:** pronouns are a choice (he/him, she/her, they/them, or your own), and the photo has a crop step.
> - **Other readers:** their profiles use the same header, with Follow and "Follows you".
>
> Details: `docs/CLORO_PLAN.md` §11.

> **Revision 12 (Today: a Strava-style feed).**
> - **Layout:** Today keeps your goal ring, streak and the book to continue on top. Below is **Activity**: your reading sessions and milestones and those of readers you follow, newest first, loading more as you scroll. Pull to refresh.
> - **A session:** the book and author, time, cards, how far into the book, your mood, and a line you saved. Lines are only shared from public-domain books.
> - **Milestones:** finished books, streak milestones and a new best reading week.
> - **Responses:** kudos (no dislikes) and comments. Authors can remove comments on their own activity.
> - **Offline:** Today shows your own sessions from the phone.
> - **Goal lines** ("hit today's goal") stay out of the feed; the streak already shows them.
> - **League:** the league and the board of readers you follow move to their own League page, opened from Today and hidden with "Hide leaderboards".
>
> Details: `docs/CLORO_PLAN.md` §10.

> **Revision 13 (smooth reels; your own pictures and music; real reading only; a free natural voice).** Device feedback: reels sometimes stuttered or jumped, popups got in the way of reading, the reader wanted their own pictures and music instead of being asked about their mood, skimming still counted, shares left out most figures, fonts were few, and without a server Listen sounded robotic.
> - **Nothing is saved mid-swipe.** The reading time, the place in the book, the goal and the streak are written once the reel comes to rest, between swipes.
> - **No more freezes when recaps arrive.** New recaps, quick checks or the AI's cut used to make the reader lay out the whole book again. Now only the chapter that changed is laid out again (about 0.2 ms instead of 40 ms on the starter book, and far more on a novel).
> - **No jumps.** When the feed is rebuilt, the reel on screen stays: the same text reel, recap, quick check or chapter card, never the text before it. It doesn't fade in again either, and a feed that changes mid-swipe waits until the reel comes to rest.
> - **Goal done is a toast** that leaves on its own after a few seconds, with **See** for the session-complete screen (§5.3). Reading is never stopped.
> - **Controls hide on their own** 4 seconds after the last touch; a tap on empty space shows them or hides them at once. The eye button is gone. With TalkBack (or another screen reader) on, they stay until hidden, since finding buttons by touch takes longer.
> - **Your pictures behind the reels.** Each book opens on a random picture from the app's backgrounds folder, never the one shown last; the painted scenes stand in until pictures are added. A row of thumbnails at the top (with the controls) switches it on the go, as does options → Background, with Plain (the reading theme's page) last. Each picture is measured in 11 bands down the screen and shaded just enough for body text to keep 7:1 contrast and everything else 4.5:1, with light or dark text, whichever leaves more of the picture to see.
> - **Your music.** Each book starts a random track from the app's music folder and plays on through them, with previous, pause and next at the top with the controls and the track's name under the chapter's. The ambient loops (Revision 5) stand in until music is added; they repeat until skipped. Settings → Music sets the volume or turns it off (books then open in silence, with play a tap away).
> - **No more mood.** Revision 10's "How are you feeling?", the mood chip, Gemma's mood suggestions (on the phone and the server) and Auto scenes are gone. Moods no longer show on sessions in the feed.
> - **Only real reading counts.** A card read faster than careful reading (500 words a minute), or too fast for the reader's own learnt speed, still moves the place in the book on but counts toward nothing else: cards, minutes, words, the goal and streak, the session in the feed, leagues. The learnt speed only learns from reads that count. Words read are kept per day and per book; the profile shows them, and the reels skimmed (not counted). A book counts as finished only when at least 60% of its words were really read; otherwise its last card says how much was, and that the skipped parts still count when read.
> - **A natural voice that's free.** Without a Cloro server, Listen used the phone's own voice, which sounds robotic. Now Settings → Read aloud offers the natural voice on the phone: Kokoro (82M parameters, int8), run by sherpa-onnx, downloaded once (103 MB, 141 MB unpacked; other languages' pronunciation data is dropped). It's free, unlimited and offline, and nothing is sent anywhere. A reel is read a few sentences at a time, so it starts as soon as the first is ready while the rest are made; the next reel's first part is made while the last part plays. The voice is chosen in order: on the phone, from the server, then the phone's own. The four voices (Heart, Michael, Emma, George) map to the model's speakers.
> - **More fonts.** Settings → Text & theme offers 17: each book's own fonts, then serifs (Literata, Merriweather, Source Serif, EB Garamond, Crimson Pro, Lora, Libre Baskerville, Alegreya, Newsreader), a slab (Bitter), sans (Inter, Lexend, Nunito), faces for low vision (Atkinson Hyperlegible) and dyslexia (OpenDyslexic), and the phone's own. Each chip is drawn in its own face, with a line on what it's good for. Reading text now carries its weight on variable fonts' weight axis, so emphasis is real bold, not a synthesized one.
> - **Shares carry every figure, Strava-style.** The progress card is a headline, what it was about, and a grid of figures, each a big number over a small label:
>   - goal done (from the session-complete screen): today's cards, words and time, the streak, the reading pace (words a minute) and how far into the book;
>   - a finished book: its words read, cards, time and days, the streak and books read;
>   - the profile: books read, cards, words, time, the streak and the best streak.
>
>   Only reading that counted is in them. The shared text and the web preview carry the same figures in one line.
> - **No upload queue without a server.** Builds without a server no longer queue every card for upload (and save the whole queue each time), and they clear any queue left by earlier versions.

> **Revision 14 (colour that means something; vibration; Journal; the reader's controls).** Device feedback: the app was all black and white, so progress and achievements didn't stand out the way they do in Google Fit; the week's bars and grey streak squares said little; taps gave no vibration you could feel; the controls hid too fast; the music sat at the top; Listen paused silently while a reel was being turned into audio; and the Notebook had no way to see everything at once.
> - **Blue and green, used like Google Fit (§6.2).** Blue is *how much*: minutes, cards, words, how far into a book, the goal on its way. Green is *keeping at it*: the streak, the goal met, a book finished, the days read. Only the headline figure of each part is coloured, never labels or body text; the logo red stays for the flame, the liked heart and badges. Each colour has a light and a dark tone, at least 4.5:1 on the page behind it.
>   - The goal ring is blue as it fills and turns green with a tick once met (Journal, goal sheet, the reader's goal line and rail); your photo gets a green ring that day.
>   - Library and the profile's shelf show progress in blue; a finished book is green.
>   - In the streak sheet, days the goal was met are green circles; today, still to do, is ringed in blue.
>   - On a picture, an accent is mixed with the text colour (72% accent) so it keeps most of the text's contrast whatever the picture.
> - **Profile.**
>   - **This week** is seven circles, one round each day, blue and sized by the minutes read: the area grows in proportion, so the week's best day is the largest (26 to 44 dp across). A day without reading is an empty ring; today is ringed in blue until you read. Tap a day for its minutes, cards and words.
>   - **Streak** in GitHub's contribution greens: the last 12 weeks, five shades from no reading to the goal met (under a third, two thirds, or nearly the whole goal in between), with GitHub's *Less ■■■■■ More* key. The current streak is the one green figure.
>   - **Stats** for *This month*, *This year* or *All time*. Reading time is blue; books finished and reading days are green.
>   - Earned trophies sit on a faint green; the next ones stay plain.
> - **Vibration you can feel (§6.4).** Flutter's selection and medium haptics map to Android's clock tick and keyboard tap, which many Android phones play faintly or not at all, so choosing, liking or saving felt like nothing. Every haptic now goes through one helper that picks feedback Android plays: a crisp click for a choice or a tap that does something, a firm buzz for a long press, two quick clicks for a success, and the faint tick only for things that come often (the next reel, a highlight handle passing a word). **Settings → Vibration** turns it all off; the phone's own touch-feedback setting still applies.
> - **Today is now Journal.** The tab (and the page's title) is *Journal*, with a dated-notes icon; the greeting moves under the title. The book to continue shows its progress as a **coloured outline round its cover**, running clockwise from the top centre: blue while you read, green once finished. Your sessions in the feed show the book's progress the same way, and their time in blue. Old links to the Today tab still open it.
> - **The reader's controls.**
>   - The **rail** (like, save, note, share, listen, streak, goal, more) is always on screen. When the tab bar hides, the rail glides down into its room.
>   - Everything else (the chapter, the pictures, the music, the tab bar) shows with a tap and hides **6 seconds** after the last touch, sliding toward its edge as it fades.
>   - **The music moves to the bottom left**, where a reel's account line would be: a note, the track and its artist, then previous, play/pause and next. The book's name moves to the top, under the chapter's, with your place in the chapter.
> - **Listen shows its work.** When a reel isn't ready to be read aloud yet, a bar slides along the top of the screen in place of the goal line. It moves over the time the voice should take, learned from how fast earlier passages were made, slows near the end rather than stopping, and is gone once the audio starts. With the controls hidden, a line under it says *Converting text to audio…*; with them showing, the rail's Listen button says *Preparing*. While a reel plays, the **next two reels and the one before** are made ready in the background, nearest first and one at a time, so the reel you move to never waits behind them.
> - **Notebook: All.** The Notebook opens on *All*: saved cards, highlights, words and reflections together, newest first. Each kind sits on its own very light shade (blue, amber, green, purple) with its name and a dot in its colour, so they tell apart at a glance; the other chips still show one kind each.
>
> **Revision 15 (bug fixes: music, read-aloud, text on pictures).** Device feedback: the music didn't play after switching books or after listening with the natural voice, and text on some pictures was hard to read.
> - **Music after switching books.** Leaving the Reading tab puts the music on hold; the next book's reader never took it off hold, so the music showed as playing but was silent. Each book now starts afresh: on hold only if its reader opens out of sight, played as soon as it's shown, never quieter because the last book was being read aloud, and never the last book's track for a moment.
> - **Music after listening.** Listening now always ends with the music back at full volume and playing, whatever paused it meanwhile. A word pronounced over a reel, a voice sample, or audio that won't play turns Listen off (with *Couldn't read this aloud* for the last) instead of hanging on silently with the music turned down. A natural-voice file cut short is never kept as finished, and one that won't play is made again. A track that stops on an error is played again, then the next one is tried. *Play music while reading* in Settings now also stops or starts the open book's music.
> - **Listening goes on.** A chapter's title card is passed after a moment while listening, so hands-free listening carries on into the chapter; swiping off a reel stops its audio.
> - **The notification shade.** Pulling it down and back (or a system dialog) no longer fades the music out and in again, and no longer restarts the reel's reading time, which could make a reel you were reading count as skimmed. Only going to the background does.
> - **Text on pictures (§6.2).** Measured on every bundled picture as a phone shows it, softer text (the chapter, a track's artist, labels) fell to about 3:1 and bright spots took body text under 4.5:1. Each picture is now measured finer (128 px wide), over all but its brightest 3 % rather than 10 %; every colour of text is checked (body 7:1 in the middle, softer text and emphasis 4.5:1 everywhere); and each shade stop covers its neighbours' needs, since the shade between stops is a blend of both. Light text on a dark shade is preferred unless a light veil is clearly lighter, as a heavy white veil washes a picture out. Forest, Meadow, Snow day and Café are shaded a little more at the bottom. On pictures, the rail's labels are always in the text colour, the liked heart and flame keep 3:1, and captions over a picture use a stronger grey. `app/test/ui/legibility_test.dart` checks every picture and scene band by band.
> - **Journal offline.** When the server can't be reached, the Journal shows your own sessions from the phone with *Can't reach Cloro right now* and a retry, instead of only an error.
> - **Reading tab.** A book removed from the Library no longer leaves *Could not open this book* behind: the tab moves to the book read last.
>
> **Revision 16 (your pictures, study scenes, the last 7 days, colour by kind).** Device feedback: the save badge hid under the rail, the week started on Monday, the app wanted more colour to tell things apart, and there was no way to add pictures.
> - **The save badge.** Swiping a reel sideways, the rail fades out of the way and the Save (or Share) badge shows on top, where the rail was; it comes back as the reel springs home.
> - **Profile: the last 7 days.** The seven days up to today (today last, each day's letter for its date), not Monday to Sunday. The arrows by the title, or a swipe across the days, go back a week at a time as far as the first day read, the title then giving the dates. Books counted are those read in those seven days.
> - **Your pictures.** A **+** pinned at the start of the row of pictures (and first in options → Background, and in Settings → Backgrounds) adds pictures from the phone, several at once: copied into the app, measured for text colours like the app's own, and the first shown at once. A long press on one you added removes it (from the app, not the phone). JPG, PNG, WebP and GIF; an animated GIF or WebP plays on a loop. A file that won't open as a picture says so.
> - **Study scenes.** Three painted scenes of a girl reading or studying, always among the backgrounds and first in the row, moving on a loop like the other scenes: **Night desk** (writing at a desk by a rainy window, the city lit beyond, a lamp's warm light, steam from a mug), **Café reading** (a book at a café table by the window, cars' lights going by, lamps swaying a little, a page turning now and then) and **Sunny nook** (curled in an armchair by a garden window, clouds drifting, dust in the sunbeams, a bird crossing, the cat asleep on the rug). Their text colours are measured on the moving scenes and tested like the pictures'.
> - **Colour by kind (§6.2).** Kinds of information each have a colour and a very light shade of it: **blue** for how much (time, cards, words, progress), **green** for keeping at it (streaks, goals met, books finished), **amber** for what you keep (quotes, highlights), **purple** for words, **teal** for other readers, grey for the rest. The Profile's figures sit on the shade of their kind (only each section's headline figure in its colour); the Journal's goal sits on blue (green once met), the streak on green, the book to continue on blue, a session's figures on blue, a quote kept from it on amber and a milestone on green; Settings' icons sit in a circle of their kind's shade (reading blue, sound purple, the goal green, people teal, AI and plans amber); the word review card is on purple. Every pairing keeps 4.5:1, light and dark.

> **Revision 17 (the reel's controls rearranged; liked quotes; listening that counts; a half swipe).** Device feedback: after a swipe stopped halfway, the rail's buttons didn't answer; reels read aloud hands-free didn't count as read; the Profile should show the quotes you liked; and the reel's controls should read like a reel's account line.
> - **The reel's controls.** With the controls showing, the top holds only the row of pictures (under the goal line). The bottom, where a reel's account line would be, holds the book's cover; beside it the chapter's own name (without "Chapter I."), with the music playing just below it (♪ title · artist); then previous, play/pause and next at the far end, by the rail. The book's name and the place in the chapter no longer show there (the cover stands for the book; the chapter card and Contents keep the rest).
> - **A half swipe.** A reel swiped part way and let go (or taken over by a system gesture) springs back and lands exactly at rest, so the rail is fully back and answers taps again within about a third of a second.
> - **Listening hands-free.** While reels are read aloud the screen stays on, as a video player keeps it on, so a phone left alone doesn't time out and stop the reels turning; it may time out again on a reel that waits for you (a recap, a question) or once listening stops. If the screen is turned off or another app comes up, listening carries on: reels turn without animation and each still counts as read, the time heard in the background with it. A reel turned on its own gives no vibration. At the end of the book, listening stops by itself.
> - **Liked quotes (Profile).** The Profile's last section shows the reels you liked (double-tap or ♥) instead of saved quotes: the words of the reel as shown, the book under them and a red heart, on the amber of lines you keep, the newest first. Two rows show; **View all** (with the count) opens every one in place, and **Show less** folds them back. A like now keeps the reel's words (synced with it); a like from before gets its words the next time its book is opened. Saved cards and highlights stay in the Notebook.

> **Revision 18 (saved reels that keep your place; three more colours; a books folder; your progress to share; stats kept by the server).** Device feedback: opening a saved or liked reel lost the reel you were reading (and Back then closed the app); the figures were all blue and green; books should arrive from a folder by themselves; the Journal should let you show your progress any time; and every figure should be counted right and reach the database once there is one.
> - **Saved, liked and highlighted reels open on top.** Tapping one in the Notebook or the Profile opens it over that screen, with a back arrow and what it is ("Saved", "Liked", "Highlight") at the top. You can read on from it; what you read there counts toward your goal and streak, but the book's place, when it was last read and whether it's finished stay as they were, so the Reading tab and **Continue reading** still open the reel you were on. Back closes it, back again goes to the Reading tab, and only from Reading does Back leave the app. A reel from a book no longer in the Library says so. The music of the book you were reading comes back with it.
> - **Three more colours (§6.2).** The figures you'd show a friend each have their own: **orange** for time (minutes this week and each day, reading time, minutes a reading day, a session's time), **pink** for books (the book you're reading in the Journal, how far into each book in the Library and the Profile, books read and finished) and **indigo** for pages and words (words read, words a minute). Blue stays for cards and today's goal on its way, green for streaks, goals met and days read. Each reads at 4.5:1 or more on its shade and the page, light and dark, and looks clearly unlike the others and the logo red.
> - **A books folder.** In the Library (the folder button by Import, or the suggestion at the top until it's put away) or Settings → Books folder, pick a folder on the phone, say Download/Books: Android's picker gives Cloro that folder alone, so no storage permission is asked for. Every EPUB and PDF in it (and in folders inside it) is imported by itself: as the app opens or comes back, as the Library opens, and on a pull down. Each file is read once: a book removed from the Library isn't brought back unless its file changes, the same book under another name isn't added twice, and a file that isn't a book is left alone. The Library's line says where new books come from; a folder that can't be read any more says so, and choosing it again mends it. Importing a file by hand works as before.
> - **Share your progress (Journal).** The share arrow at the top of the Journal makes a card of your reading at any moment: **Today**, the **last 7 days** or **all time**, picked above the preview. It shows the book you're reading with its cover and the page you're on ("page 128 of 582"; a page is 275 words), then time, pages, cards and the streak, and words a minute and how far into the book (today), days read out of 7 (the week) or the best streak and books read (all time). On the plain cards each figure wears its colour from the app; the coloured ones stay white. The cards now end with cloro.in.
> - **Every figure checked, and kept by the server.** Locally: only reading really done counts (a skimmed reel adds no words, minutes or streak), a book counts as finished once, and a look at a saved reel never moves a bookmark. Toward the server: each day's reading as the phone counts it (cards, reels skimmed, minutes, words) and the totals it shows (books finished, streak, best streak, pace, words learned) go up with each sync; the first time the app meets a server it sends everything back to the first day, then only the days that change. The server keeps them per phone beside the reading it verifies itself (leagues still rest on verified reading alone), shows the streak your phone counts on your public profile while it's fresh, includes them in your data download and deletes them with your account. A goal in minutes now reaches the server as minutes.

> **Revision 19 (on-device AI that loads; shared cards that keep your highlights; instant taps; tabs that swipe; livelier reels).** Device feedback: Gemma failed to load on the phone; a shared reel lost its highlight, showed no Cloro logo and named Cloro twice; there was no transparent sticker as in Strava; the controls were sometimes slow to appear after a tap, above all on first opening; page mode had no way back; sideways swipes should move between tabs; the music bar should open the list of tracks; the long press offered too much; and reels were cut badly, with nothing made bigger or bolder.
> - **On-device AI.** Gemma now loads its text model alone (the picture and sound parts it doesn't need stay unloaded) on the graphics chip, and on the processor when the graphics chip can't take it. Settings → On-device AI → **Try it** asks it one short question and shows the reply with the chip it ran on, or the exact error to send us.
> - **Shared cards, branded as Strava's are.** The card keeps the reel's look: your highlights in their colours and emphasised words in bold. It carries the Cloro logo with the name once, at the foot. Six styles: Paper, Dark, Ember, Minimal, Ocean and **Transparent**, a sticker with no background (white words with a soft shadow, shown on a checkerboard) to lay over your own photo in a story. Any card can be saved to the gallery (Pictures/Cloro) or shared; stickers keep their transparency as PNG. Sending straight to Instagram Stories needs a Facebook app ID, so for now it goes through the share sheet or the gallery.
> - **Taps answer at once.** A tap on empty space shows or hides the controls on the next frame instead of waiting a third of a second for a possible second tap; a double tap still likes, and a word's meaning still waits so a double tap on words is a like. The pictures' colours are measured off the main thread, two seconds after a book opens, so the first tap is as quick as any other.
> - **Page mode has a way back.** A back arrow at the top left, and the phone's Back, return to the reels where you were. Android 16's predictive Back is turned off for the app: with the tabs' own navigators it could leave a page with no way back, or close the app.
> - **Sideways swipes move between tabs.** Anywhere outside something that scrolls sideways, a swipe left or right goes to the next or previous tab, following the finger, and the dock follows. The swipe that saved or shared a reel is gone: the rail's Save and Share do that. While a highlight's handles are being dragged the tabs hold still.
> - **The music list.** Tapping the music line at the foot of a reel opens the tracks: tap one to hear it, and it plays on from there; tap the one playing to pause or play it.
> - **A shorter long press.** The options are Contents, Page mode, Gestures, Settings and This cut feels wrong.
> - **Better cuts.** A reel holds more (84–98 % of its text area, by card length), so a long sentence mostly stays on one reel and otherwise breaks at a clause, preferring the end of a sentence, and of a paragraph above all. Cards are no longer cut after a colon or a dash, before a line that starts in lower case, or between a question asked aloud and its answer. Books already opened are cut again once.
> - **Emphasis on its own (§6.1).** With no AI, the phone finds what to stress: an emphasised line is drawn larger (×1.32 for a short punchy line, ×1.2 for a longer one), bolder and in the scene's warm tone, and the cutting counts the room it takes, so a reel still fits (a reel too full for both keeps the emphasis at body size; scrolling is the last resort). Spotlight reels also come from striking sentences. Inside lines, the author's own stress, printed in capitals in plain-text editions ("nothing so VERY remarkable"), is drawn bold and bright at the same size, up to three times a reel; a reel with nothing stressed gets one strong word ("suddenly", "never", "impossible"…) the same way. Acronyms, roman numerals and lines all in capitals are left as they are.

> **Revision 20 (a look isn't reading; a Profile where everything answers; a little life everywhere; Gemma that runs on the processor; Cloro Lite as the app opens).** Device feedback: a visit to the Reading tab counted a card as read; most of the Profile didn't respond and its header was cramped; the app should feel alive; Gemma failed on the processor (`NOT_FOUND` in LiteRT-LM's executor factory); and after a couple of days the app should open on a screen that sells the basic plan in one tap.
> - **A look counts nothing.** The reel a book reopens on is the one you left on, so looking at it is not reading: leaving the reader, the tab or the app without having swiped a reel in this visit counts nothing, and the time on that reel waits until you read on from it. Once you have swiped, the reel on screen counts as you leave, as before. And a card counts once, however often it is seen again (a look back, a reel left and come back to, the app paused and resumed): the last 600 cards counted are remembered with the habit data, on this phone.
> - **The Profile answers every tap.** Under the name, Strava-style, three figures with a hairline between them: followers, following and books read when the server knows them; otherwise books read, time read in all and reading days. Each opens what it counts. The header has room: pronouns in a small pill, the bio, **Reading now** as a row with the book's cover and a bar filling to how far you are, the genres as pills, then Edit profile and Share. The last 7 days' figures open the days one by one (bars for minutes, cards or words, and the books read); the streak's open the streak; each figure in Stats says what it counts and how; a trophy shows how it's earned and how close you are; a day on the calendar shows its minutes and cards. **Find people** shows only where there is a server to ask.
> - **A little life everywhere (§6.4).** Each screen's parts come in one after another, a fade and a short rise, the first time it shows; figures count up to their value, the goal ring sweeps to today's progress, a lit streak flame takes a breath as it shows and as it grows, the tab dock's new icon pops as it fills with a short line growing under it, and book covers fade in. Everything is short, plays once and holds still when the phone asks for reduced motion; screen readers read the final values from the start.
> - **Gemma on the processor.** Cloro now downloads Gemma 4 E2B's generic build (2.6 GB), which runs on the graphics chip or, when that can't take it, on the processor; the graphics-only build downloaded before couldn't fall back, which was the `NOT_FOUND`. That earlier file is removed (2 GB freed) and Settings offers the new download. Once the graphics chip has refused it, later loads go straight to the processor. If it still won't load, the whole error shows, selectable, with **Copy the error**.
> - **Cloro Lite as the app opens.** On the Free plan, once the app has been used on two days, it opens on Cloro Lite every time it's opened (and when it comes back after an hour away), never over onboarding or a link to a passage. On it: what Lite adds (Claude reading your books, scenes that follow the story, a typeface for every book, two streak freezes a week) and that everything else stays; then one button, **Start Lite**, with Play's price (a free trial when Play has one), pinned within reach, which opens Google Play's purchase sheet in one tap. Without Play subscriptions in a build it shows the plans. **Not now** and the cross close it; See all plans, Restore purchases, the renewal terms, Terms and Privacy are on it too. A purchase verified by the server closes it with a welcome. It wears the logo's red-orange, the only screen besides the flame, hearts and badges that does. Days of use are counted per day opened (for an install from before, its days with reading stand in).

> **Revision 21 (the reading room; the premium-feel audit, all four phases).** From `docs/GROWTH_PLAN.md` (A1–A3) and `docs/PREMIUM_AUDIT.md`: Cloro gets a character with a job, and every screen and process was checked for honesty, for a system you can see working, and for failures handled well.
> - **The reading room, the Journal's first sight.** A painted room where a girl reads at her desk, and it shows your reading. The books you finish line her shelf in their covers' colours (about thirty, then "+N"). A plant grows with your streak (a sprout, more leaves at 1, 3, 7 and 14 days, in flower from 30) and looks thirsty after two days away, but never dies. Her lamp comes on once a card has been read today, brighter towards the goal. She reads, celebrates the goal, waits, or sleeps at her desk after two days away and wakes as you come back (once a day). The window follows the time of day, and a line from her says how today is going. Tap the room for what it all means, to share it or to read on. It comes alive once as it shows, then holds still; with reduced motion it's still from the start.
> - **The moment people share.** A finished book slides onto her shelf as she celebrates, on the card at the end of the book. **Your week in the reading room**, a share card of the room with the week's time, pages, cards and streak, is shared from the Journal.
> - **Honest and undoable (audit phase 1).** This cut feels wrong now sends a real report: what felt wrong (cut mid-thought, too long, too short, wrong emphasis), where, and how the reel was cut, with its words only for public-domain books. It goes with the next sync, or with Send feedback when there's no server. Removing a book, a saved or liked reel, a highlight, a word, a reflection or a comment comes with **Undo**, and nothing is deleted until that toast goes; reflections can be edited. A comment that can't post keeps its words, with Retry. Raw errors are gone: plain words, with the technical ones behind Copy details. Wrong instructions are corrected (a word is tapped, not long-pressed). Library's Add a free classic works again. Turning reminders on with notifications denied says so and opens the phone's notification settings.
> - **A system you can see (phase 2).** A reel swiped too fast says "Too quick to count: take your time ✨" (once a day). The reel note says how the chapter was cut: "Cut on your phone · Claude's cut comes when you're online", or that this month's AI books are used, and when they renew. Settings → Plan shows what's left of the month's AI books and of today's natural voice; once the natural voice is used up, the phone's voice reads on and says so. A freeze that saves a streak is named at the goal ("A freeze kept your 12-day streak"). A book says what it's doing as it opens ("Cutting it into cards…", only the first time). Settings says when your reading last reached Cloro ("Synced 5 min ago", or how many days are waiting). Saved, liked and highlighted toasts have View.
> - **Failures as moments (phase 3).** A broken streak: "A fresh start: today's goal begins a new streak. Your best stays 23 days 🏅"; with Lite, a broken streak can be repaired once a month. A book that won't open says what happened, with Try again, Back to Library, Remove it and Send it to us. An import that fails says why (copy-protected, a scanned PDF, not a book, damaged) and where to find free DRM-free books. The books folder lists the files it couldn't open, each with its reason. Payments: pending ("Some payments take a few minutes. Keep reading…"); declined ("Nothing was charged", with Check payment method, Try again and Contact us); a restore that finds nothing; a plan that ended, with Renew; and a welcome for a plan bought anywhere. Offline, the Journal says "You're offline: perfect for reading 📖". "Doesn't count as finished yet" offers Read what you skipped. Gemma that won't load offers the smaller model and Report this; a voice that fails says which, with Use the phone's voice.
> - **Polish, and breaking it on purpose (phase 4).** Empty sections offer a next step (Open Library, Keep reading, Find people). Settings and Cloro Lite say plans one way, with one plan row ("Lite · $3.99 a month", "Free for 7 days, then $3.99 a month"). Onboarding has a way back and "1 of 2"; if the first book can't be prepared, it says so, with Try again and Go to Library. The audit's break-it list is now tests, and it found two problems. One failed save (a full phone) could make the next one skip; saves now carry on, and the latest copy lands once there's room. And a full phone mid-download said to try again on Wi-Fi; the voice and Gemma downloads now say how much space to free.

> **Revision 22 (Dewey arrives: phase 1 of `docs/DESIGN_LANGUAGE.md`).** The owner chose a strict librarian owl as Cloro's central character, a Duolingo-like system around him, and a Ghibli-inspired look drawn in code.
> - **Dewey, drawn in code.** A tawny owl with a cream face, round brass glasses and a red-orange scarf. He's built from simple shapes, with:
>   - two-tone cel shading;
>   - warm outlines, heavier on the shadow side;
>   - a rim of lamp light;
>   - a faint paper grain.
> - **Twelve moods.** Proud, pleased, motivated, expectant, worried, stern, angry, heartbroken, sleepy, dusty, celebrating and wise. Each is a pose he blends into, some with a prop: a pocket watch, a hugged book, steam, a tear, a nightcap, a cobweb, falling paper.
> - **Alive, then still.** When he appears or changes mood he blinks twice and catches the light (hopping when he celebrates), then holds still. With reduced motion he's still from the start, and screen readers hear his mood ("Dewey looks worried").
> - **His face is the brand.**
>   - **App icon:** his face under the lamp's glow on parchment.
>   - **One-colour glyph:** glasses as rings and a beak notch, for Android's themed icons and the notification icon.
>   - **Splash:** parchment, or midnight in dark mode.
>   - **Logo:** his face, in the app, on share cards and on the premium screen. The wordmark is set in Fraunces.
>
>   All of it is rendered from the painter (`test/marketing/icon_render_test.dart`).
> - **Foundations for the screens to come.**
>   - **The library palette:** parchment, ink, tawny, lamp, scarf, moss, dusk and berry, light and dark, with every text pairing at least 4.5:1.
>   - **Fraunces** as the display face (soft, at its optical size).
>   - **Chunky parts:** buttons that sink onto their lip, cards, fat progress bars, counter pills, speech bubbles, stat tiles and chips. Screen readers can activate every one of them.
>   - **Dewey's streak badge:** his face in a ring that fills to today's goal, with the streak beneath.
>   - **Nine drawn icons:** an arched door, an open book, a shelf, a trophy, a library card, a sealed letter, a bookmark, an ink drop and a keepsake box.
> - **Meet Dewey** (Settings → About): every mood, his line for each, and a tap on him for the next.

## 0. The answer in one paragraph

The best UI for BookReel is **not** a copy of TikTok or Instagram Reels. Copy the *ease* of reels: one thing on screen, one swipe to move on, no decisions. Do **not** copy their *business model*: endless, variable-reward scrolling built to maximise time spent. We call the right approach a **"calm feed"**:

- A quiet, typography-first card that looks like a good printed page, not a social post.
- **Sessions that end**: a visible daily target and a satisfying finish screen, instead of an infinite feed.
- **Motivation from inside the reader** (feeling competent, choosing for themselves, connecting with friends) more than from points and badges.
- Small, research-backed **memory aids** (recall and reflection cards), so the time spent actually stays in the user's head.

The measure of success is not "minutes in app". It is **books finished, ideas remembered, and users who say the app made their life better.**

The rest of this document explains why and specifies the UI.

---

## 1. The core tension

| Short-video apps optimise for | BookReel must optimise for |
|---|---|
| Time spent, no matter the quality | Real reading and understanding |
| Endless novelty from unpredictable rewards | Continuity: a book is one long story or argument |
| Passive watching | Active attention |
| Compulsion | Habit plus a sense of meaning |

A key research finding guides everything here. A meta-analysis of 54 studies (Delgado et al., 2018, *Educational Research Review*) found that people **understand less when reading on screens than on paper** ("screen inferiority"). The gap was bigger **under time pressure** and for **informational text**. A fast, feed-style UI makes this worse by encouraging skimming (see also Maryanne Wolf, *Reader, Come Home*, 2018).

So the UI's job is to make reading **as easy to start as a reel, but as deep as a page.** Every decision below serves that.

---

## 2. Psychological foundations → design rules

| Principle (source) | What it says | What we design |
|---|---|---|
| **Self-Determination Theory** (Deci & Ryan) | Lasting motivation comes from **autonomy**, **competence** and **relatedness** | Autonomy: the user picks goals, card length and notification times; nothing is forced. Competence: visible growth in WPM, vocabulary, books finished, recall accuracy. Relatedness: friends, clubs, kudos |
| **Overjustification effect** (Deci 1971; Lepper, Greene & Nisbett 1973) | Outside rewards can **crowd out** the love of an activity | Points and badges stay secondary and rare. The main reward is the book itself and the feeling of progress. No XP number on every card |
| **Fogg Behavior Model**: B = M·A·P (BJ Fogg, *Tiny Habits*) | A behaviour happens when **motivation**, **ability** and a **prompt** come together | Ability: zero-friction start (open the app → straight to your next card). Prompt: one daily reminder linked to an existing habit. Motivation: progress and social features |
| **Implementation intentions** (Gollwitzer, 1999) | "When X happens, I will do Y" plans greatly improve follow-through | Onboarding asks: *"After I ___ (e.g. have morning tea), I'll read 10 cards."* The reminder uses those words |
| **Habit formation time** (Lally et al., 2009) | Habits took a **median of 66 days** to form (range 18–254); missing one day did not derail it | Streaks forgive missed days (freezes, weekly goals). Copy says "habits take ~2 months, one miss is fine" |
| **Goal-gradient effect** (Kivetz, Urminsky & Zheng, 2006) | People speed up as they get closer to a goal | A segmented daily-goal bar at the top of the reader that fills card by card |
| **Endowed progress effect** (Nunes & Drèze, 2006) | Goals that start partly complete are finished more often | Onboarding cards count toward day 1's goal. A new book shows "Chapter 1 started" after the first card |
| **Flow** (Csikszentmihalyi) | Deep engagement needs clear goals, instant feedback, and challenge matched to skill | Card length adapts to reading speed. Instant subtle feedback on swipes. Nothing interrupts the reading surface |
| **Peak-end rule** (Kahneman et al., 1993) | Experiences are remembered by their peak and their **end** | Every session ends on a designed "Session complete" screen with the day's best idea, not by just closing the app |
| **Fresh-start effect** (Dai, Milkman & Riis, 2014) | New beginnings (Mondays, months, birthdays) prompt goal-setting | Weekly and monthly challenges start on those dates; "new week, new book?" prompts |
| **Testing effect** (Roediger & Karpicke, 2006) & **spacing** (Ebbinghaus) | Recalling information beats rereading it for long-term memory, especially when spaced out | Optional one-tap **Recall cards** every ~10 cards. Saved cards and words return later in spaced review |
| **Generation & self-reference effects** | We remember better what we produce ourselves and what we link to our own lives | Chapter-end **Reflect card**: "One idea you'll use this week?" (optional, saved to notes) |
| **Social comparison** (Festinger, 1954) | Comparing yourself with people far ahead often **demotivates** | Default leaderboards are Friends plus small **leagues** of ~20–30 similar readers, not a global ranking. Rank by consistency, not raw volume |
| **Loss aversion** (Kahneman & Tversky) | Losses feel about twice as strong as gains, so streaks motivate but can cause anxiety | Use loss aversion gently: freezes, "repair streak", and **never shaming copy**. Option to switch to a weekly goal |
| **Cognitive load theory** (Sweller) | Working memory is small; extra visual detail takes attention away from learning | The reading surface shows only text plus a thin progress bar. All controls fade out while reading |
| **Calm Technology** (Weiser & Brown; Amber Case) | Technology should need little attention and stay in the background | Few, well-timed notifications; ambient progress; no red badges or counters on the app icon |
| **Humane design / "Time Well Spent"** (Center for Humane Technology) & **deceptive patterns** (Harry Brignull) | Don't exploit psychological weaknesses | See the anti-pattern list in §8 |

---

## 3. Design principles for BookReel

Drawn from Dieter Rams ("less, but better"), Don Norman (*The Design of Everyday Things*: signifiers, feedback, mapping), Nielsen's 10 usability heuristics, Material Design 3, and *Refactoring UI* (Wathan & Schoger).

1. **The text is the interface.** Typography does 80% of the design work. Chrome is minimal and fades away while reading.
2. **One thumb, one decision.** Every main action can be reached one-handed in the natural thumb zone. Steven Hoober's field observations found ~49% of phone use is one-handed.
3. **Finite and satisfying.** Every session has a visible target and a designed ending.
4. **Progress you can feel.** Small, honest feedback on every card; larger celebrations only for real milestones. Rarity keeps them meaningful.
5. **Depth on demand.** Meanings, highlights, notes and recall are always one gesture away and never in the way.
6. **Kind by default.** The copy, colours and notifications support the user and never shame them.
7. **The user is in control.** Every motivational mechanic (streaks, leaderboards, reminders, recall cards) can be adjusted or turned off. This is autonomy (SDT) and Nielsen's "user control and freedom".
8. **Fast is a feature.** Responses under 100 ms feel instant; under 400 ms (the Doherty threshold) keeps users in flow. Never show a spinner on the reading path.

---

## 4. Information architecture

Bottom navigation (Material 3 `NavigationBar`) with **4 destinations**, kept to the minimum (Hick's law). (Cloro has five: Reading, Library, Notebook, Journal and Profile; see Revisions 11–14.)

| Tab | Purpose |
|---|---|
| **Journal** (home; called Today until Revision 14) | One big "Continue reading" button, today's goal ring, streak, and one social update. Opening the app → one tap → reading |
| **Library** | Books, shelves, import, starter classics |
| **Notebook** | Saved cards, highlights, notes, word list, reflections: everything the user *kept* |
| **Friends** | Activity feed, kudos, league, clubs, challenges |

Profile and settings sit behind the avatar at the top right of **Today**. The reader opens full screen, outside the tab structure, so nothing competes with the text.

> Why "Notebook" is a tab: what the user *keeps* is the lasting value of the app. Making it a main destination tells users that reading here builds something that belongs to them (Hooked model's "investment" step, used ethically).

---

## 5. Screen specifications

### 5.1 Journal (home; called Today until Revision 14)
```
┌─────────────────────────────────┐
│ Good morning, Asha        (👤)  │
│                                 │
│        ╭──────────╮             │
│        │  6 / 10  │  🔥 23 days │  ← goal ring (fills like Apple Activity rings)
│        ╰──────────╯             │
│                                 │
│ ┌─────────────────────────────┐ │
│ │ [cover] Atomic Habits       │ │
│ │ Ch. 4 · 38% · ~11 min left  │ │
│ │ in chapter                  │ │
│ │      ▶  Continue reading    │ │  ← primary action, bottom half of screen
│ └─────────────────────────────┘ │
│                                 │
│ Rahul finished "Sapiens" 👏      │  ← ONE social item, not a feed
│ Your league: #4 of 24 · ↑2      │
│                                 │
│ [Today] [Library] [Notebook] [Friends]
└─────────────────────────────────┘
```
- **One main action.** Large, in the thumb zone, uses the accent colour.
- The goal ring shows *today*, not lifetime totals; a small, reachable goal.
- Time left is shown **per chapter** ("~11 min left in chapter"), not per book. A small, nearby goal motivates more (goal gradient).

### 5.2 The reader (core screen)

```
┌─────────────────────────────────┐
│ ▬▬▬▬▬▬▬▬▬▬▬▬▬▭▭▭▭▭▭▭▭▭▭▭       │  ← segmented goal bar (Stories pattern), 2dp
│ Ch. 4 · The Habit Loop          │  ← small, 60% opacity, fades after 2 s
│                                 │
│ Why cravings beat willpower     │  ← optional AI title, small caps, muted
│                                 │
│ The author's original text set  │
│ in a reading typeface, left-    │  ← 18–20sp, line-height 1.55,
│ aligned, generous margins, with │     ~35–45 characters per line
│ the key point softly tinted and │
│ rare words dotted-underlined.   │
│                                 │
│                                 │
│   ♡      ✎       🔖      ⤴      │  ← bottom action row, low contrast,
└─────────────────────────────────┘     brightens on touch
```

**Key decisions and why**
| Decision | Reason |
|---|---|
| **Bottom action row, not a TikTok-style right rail** | A right rail takes ~15% of the width of every line of text and puts icons next to the words. Text gets the full width; actions stay in the thumb zone |
| **Chrome fades after ~2 s of no touch**; tap the text margin to bring it back | Reduces cognitive load; same as Kindle and Apple Books. Reading is the focus |
| **Segmented goal bar at the top** | Instagram Stories pattern people already know; shows "how far to today's goal" (goal gradient); finite, not infinite |
| **Left-aligned, ragged-right text** (justification optional) | Justified text on narrow phone columns creates uneven gaps ("rivers") that slow reading (Bringhurst; Butterick's *Practical Typography*) |
| **Text vertically centred** when shorter than the screen; **top-aligned** when long | Short cards feel like intentional "quote" moments; long cards read naturally from the top |
| **Long cards scroll inside the card**; swipe to the next card only from the end of the card | A swipe never skips text the user hasn't seen. A soft "elastic" edge shows that more text is below |
| **Swipe physics:** snap with a slight resistance (critically damped spring) | Gives a "page turn" feeling. Too slippery encourages flicking past cards |
| **Light haptic tick on every card change**, success haptic when the goal is met | Feedback without visual clutter (Norman: feedback) |
| **No like counts, view counts or comments on cards** | Social numbers on content turn reading into scanning for popularity and add noise |

**Special cards (from DESIGN.md §2.2), styled to stand out from book text:**
- **Chapter card:** full-bleed, large serif chapter title, "12 cards · ~8 min". A breathing point.
- **Recall card** (new, optional, every ~10 cards): *"Quick check: what was the main idea?"* with 3 AI-written options, or "Tap to reveal". Feedback in one tap; no penalty for wrong answers. Can be turned off. Uses the testing effect.
- **Recap card:** 2–3 bullets, marked with an "AI summary" chip so it is never confused with the author's text.
- **Reflect card** (chapter end, optional): *"One idea you'll try this week?"* Typing saves to Notebook; "Skip" is equally prominent.
- **"Previously…" strip:** a slim banner shown above the text after breaks of more than 24 h.

### 5.3 Session complete (designed ending: peak-end rule)
Shown when the daily goal is reached and at the end of a chapter:
```
┌─────────────────────────────────┐
│            ✓ Goal done          │
│        10 cards · 9 min         │
│          🔥 24-day streak        │
│                                 │
│  Your idea of the day:          │
│  "You do not rise to the level  │  ← the user's highlight, or the AI key point
│   of your goals…"               │
│                                 │
│  [ Share ]      [ Keep reading ]│
│           Done for today        │  ← text button, clearly visible
└─────────────────────────────────┘
```
- Celebrates the user and gives a **natural stopping point**. "Keep reading" is offered as a choice, not pushed. Users who choose to continue read with intention; users who stop leave feeling good, and that good feeling is what brings them back tomorrow.
- One-tap share of the idea or the progress (DESIGN.md §2.6).

### 5.4 Word sheet
- Long-press a word → a bottom sheet at half height (Material 3 modal bottom sheet). The text above stays visible so context is kept.
- Order: **meaning in this sentence** (largest) → dictionary definition → pronunciation ▶ → translation → **"+ Word list"**.
- Closes with a swipe down; the reading position doesn't move.

### 5.5 Highlight & note
- Double-tap a sentence → highlighted in the default colour with a short spread animation (~200 ms). Double-tap again → a small colour picker plus "Add note".
- Long-press and drag → precise selection with Material handles.
- Highlights use **tints, not saturated colours** (≤ 25% opacity backgrounds) so text contrast stays above WCAG AA.

### 5.6 Share sheet
- The preview appears **immediately** (rendered locally); there is no "Generate" step.
- The share targets the user picked last time appear first.
- Templates are a horizontal carousel, at most 5. Too many choices slow people down (Hick's law; the choice-overload research of Iyengar & Lepper, 2000).

### 5.7 Friends
- **League view** (default): ~24 readers of similar level, weekly, top 5 move up. Ranked by **verified active days and minutes**, with daily caps.
- **Activity feed:** read-only cards with **Kudos** (👏) and short comments; no dislikes, no follower counts on profiles by default.
- **Clubs:** shared current book, a club progress bar ("Club is 63% through *1984*"), and a gentle "Asha is on chapter 9, you're on 7" comparison between friends.
- Anyone can turn off comparisons entirely ("Hide leaderboards"). For some people, competition causes stress.

### 5.8 Progress / profile
- Show **growth**, not just totals: reading speed trend, vocabulary learned, books finished, recall accuracy, longest streak, and a reading calendar heat map (GitHub/Strava style).
- "Year in Review" and monthly recap cards are designed to be shared.

### 5.9 Onboarding (≤ 60 seconds to first card)
1. **Value in one screen:** "Read books in bite-sized cards. Build a habit that sticks."
2. Pick 3 interests → suggested starter book (already processed) → **reading starts immediately.** The tutorial *is* the first 3 cards, with coach marks for swipe, long-press word, and share.
3. *After* the first cards, when motivation is highest: set the daily goal (default 10 cards; offer 5/10/20) and the habit anchor: "After I ___, I'll read." Then ask for notification permission, explaining why first.
4. Sign-in is offered later (when saving or adding friends), not as a wall at the start.

### 5.10 Notifications (calm by default)
| Type | Default | Copy style |
|---|---|---|
| Daily reminder at the user's chosen time | On (1/day max) | "After your morning tea: 10 cards of *Atomic Habits*? ☕" (uses their own words) |
| Streak protection | On, **only** if no reading by 8 pm local | "Your 23-day streak is safe with a freeze, or read 3 cards to keep it going." Never threatening |
| Social (kudos, friend finished a book) | Grouped into one daily digest | Positive only |
| League/challenge results | Weekly | Celebrate progress; don't dwell on losses |
| Win-back after 7+ days away | Once, then quiet | "Welcome back anytime, you were on chapter 4." **No guilt** |

No red badge counts on the app icon. Quiet hours by default from 22:00 to 08:00.

---

## 6. Visual design system

### 6.1 Typography (the most important part of the visual design)
| Use | Typeface | Why |
|---|---|---|
| Reading text (default) | **Literata** (serif) | Designed by TypeTogether for Google Play Books, for long reading on screens; open-licensed |
| Reading text (alternative) | **Atkinson Hyperlegible**, Source Serif, Merriweather, system sans | Choice supports autonomy; Atkinson (Braille Institute) is designed for low-vision legibility |
| UI | **Inter** or Roboto Flex | Neutral, legible at small sizes, works with Material 3 type scales |

- Body size **18sp** by default (range 14–32sp; follows the system font scale up to 200%).
- **Line height 1.5–1.6**, paragraph spacing 0.8 em, side margins 24dp.
- **Line length about 35–45 characters** on phones. Bringhurst's ideal of 45–75 characters (66 best) is for print columns; phones are narrower, so don't shrink type to fit more on a line.
- **On dyslexia:** studies of special "dyslexia fonts" (e.g. Wery & Diliberto, 2017 on OpenDyslexic) found **no reading benefit**. Wider **letter spacing** did help (Zorzi et al., 2012, *PNAS*). So we offer a "spacing" slider (letter and word spacing) in addition to fonts.

### 6.2 Colour
- **The reading surface uses fixed, carefully chosen themes**: Paper (#FBF8F1 bg / #1F1D1A text), White, Sepia, Dark (#141414 bg / #E6E1D6 text, slightly warm, not pure white, to reduce halation), and AMOLED Black as an option. All body text ≥ 7:1 contrast (WCAG AAA).
- **App chrome uses Material 3 dynamic colour** (Material You) to feel at home on Android, but the reading surface never takes on wallpaper colours.
- **One accent colour** (e.g. a warm amber "ember") for primary actions, the streak flame and goal progress. *Refactoring UI*: use colour for meaning, not decoration.
- **Informational colour, Google Fit-style (Revision 14).** Two accents carry meaning and nothing else: **blue** (#1A73E8 light, #8AB4F8 dark) for *how much* (minutes, cards, words, progress, the goal on its way) and **green** (#188038 light, #81C995 dark) for *keeping at it* (streaks, a goal met, a finished book, days read). Each has a faint tint for tracks and backgrounds. Only a section's headline figure is coloured; labels, body text and buttons stay black, white and grey. Streak calendars use GitHub's five contribution greens. The logo red stays for the flame, the liked heart and badges. Every pairing is at least 4.5:1 against its page; on the reader's pictures, an accent is mixed with the text colour so it keeps that contrast.
- **No red for losses.** A broken streak shows in neutral grey with a "start again" message; red signals danger and causes stress.
- Highlights: 4 tints (amber, green, blue, pink) at ≤ 25% opacity, also distinguishable by colour-blind users (tested with deuteranopia and protanopia simulators).

### 6.3 Spacing, layout, touch
- 4dp base grid; 8/16/24/32 spacing scale.
- **Touch targets ≥ 48×48dp** (Material), even when the icon is 24dp.
- Main actions in the bottom 40% of the screen; destructive actions never in the easy thumb zone.
- A left-handed mode mirrors the action row.

### 6.4 Motion & haptics
- Material 3 motion: standard easing; **150–300 ms** for UI changes; card swipe driven by a physics spring.
- Celebrations (confetti, flame burst) **only** for the daily goal, finishing a chapter or book, and streak milestones (7/30/100/365). Rarity keeps them meaningful.
- Follow system **"Remove animations"**: celebrations become simple fades.
- Haptics (Revision 14, all through one helper and the **Vibration** setting): a crisp click (`lightImpact`, Android's key click) for a choice (chip, tab, switch, segment, picture, day) and for a tap that acts (like, save, follow, kudos, a button); a firm buzz (`vibrate`, Android's long press) for a long press or a highlight begun; two quick clicks for a success (the goal met, a celebration); the faint `selectionClick` only for what comes often (the next reel, a highlight handle passing a word). On iPhone, choices use `selectionClick` and successes the system's success feedback. None for errors.

### 6.5 Sound
Your own music while reading (or, until you add some, calm ambient loops), on by default, with previous, pause and next in the reader and a volume in Settings (see Revisions 5 and 13).

### 6.6 Voice & tone
- Warm, short, encouraging. Talk about the user, not the app ("You read 3 books this month", not "BookReel helped you…").
- Never shame or threaten ("You'll lose your streak!" → "Keep your 23-day streak going?").
- Plain language at about a grade-8 reading level for all UI copy.

---

## 7. Gamification done right

| Mechanic | ✅ Do | ❌ Don't |
|---|---|---|
| **Streak** | Freezes, repair within 48 h, weekly-goal mode ("5 of 7 days"), celebrate milestones | Punish, guilt-trip, sell streak repairs aggressively |
| **Daily goal** | Small default (10 cards ≈ 5–8 min), user-chosen, adapts if often missed ("Try 5 cards for now?") | Raise goals automatically to increase engagement |
| **Leaderboards** | Small leagues of similar readers, friends, consistency-based, opt-out | A global top-100 by default; ranking by raw cards (encourages skimming) |
| **Badges / XP** | Few, tied to meaningful milestones (first book, 30-day habit, 100 words learned) | A badge for everything; XP numbers flashing on every card |
| **Variable reward** | Comes from the content itself (the next idea in the book) and occasional pleasant surprises ("You've highlighted 50 ideas, see your best ones") | Random loot, spin wheels, artificial cliffhangers |
| **Social** | Kudos, encouragement, shared club goals | Public shaming ("Rahul passed you!") pushes, follower counts, like counts on cards |

---

## 8. Ethical guardrails: patterns we will never ship
Based on Harry Brignull's deceptive-pattern taxonomy and humane-technology principles:
1. **No infinite cross-book autoplay feed** as the default. Feeds are per book and per session, with natural stopping points.
2. **No confirmshaming** ("No thanks, I don't like reading").
3. **No fake urgency or scarcity** in subscription upsells; prices and renewal dates are clearly shown; cancelling is easy and in-app.
4. **No dark nudges at night**: no reminders during quiet hours; a "Wind-down" theme encourages stopping at bedtime.
5. **No hidden auto-advance.** Auto-advance is opt-in and always visibly marked.
6. **No paid ways to beat friends** (no buying XP or leaderboard boosts).
7. **Paywalls never interrupt a card or a session.** Upsells appear only on the Today screen or settings, at most once per week.

---

## 9. Accessibility (WCAG 2.2 AA minimum)
- Text contrast ≥ 4.5:1 for UI, ≥ 7:1 on the reading surface.
- Full TalkBack support: each card reads as one paragraph with semantic headings; custom actions ("Save", "Share", "Define word") in the TalkBack menu; swipe-card navigation also works with TalkBack's scroll actions.
- Dynamic type up to 200% without truncation; the layout re-flows.
- Touch targets ≥ 48dp; no gesture-only features (every gesture has a button alternative, e.g. "Next" in the ⋯ menu).
- Respect "Remove animations" and the system dark theme.
- TTS read-along with sentence highlighting helps low-vision and dyslexic readers.

---

## 10. Engineering notes (Flutter)
| Concern | Approach |
|---|---|
| Design tokens | `ThemeData` (Material 3, `useMaterial3: true`) + a `ThemeExtension<ReadingTheme>` for reading-surface colours, type and spacing, so themes and fonts change in one place |
| Dynamic colour | `dynamic_color` package for chrome only |
| Reader feed | Vertical `PageView.builder` with custom `ScrollPhysics` (spring with resistance) and ±2 pages built ahead. Long cards use an inner `SingleChildScrollView` with `NotificationListener` to hand off to the pager at the edge |
| Text rendering | `Text.rich` with one `TextSpan` per sentence (for highlight, tap and TTS targets). Cache `TextPainter` layouts per (card, font settings). Impeller renderer (default on Android in recent Flutter) |
| Chrome fade | `AnimatedOpacity` driven by an inactivity timer; `IgnorePointer` while hidden |
| Haptics | `HapticFeedback.selectionClick()` / `mediumImpact()` |
| Reduced motion | Check `MediaQuery.disableAnimationsOf(context)` before playing celebrations |
| Text scaling | Respect `MediaQuery.textScalerOf(context)`; test at 1.0, 1.5, 2.0 |
| Performance budget | No frame over 16 ms on a 4 GB RAM test device; check with the DevTools performance overlay in CI integration tests |
| Share images | Off-screen `RepaintBoundary` → `toImage(pixelRatio:)` at 1080×1920; render in a microtask after the sheet opens so opening it is instant |
| Golden tests | Golden (screenshot) tests for every card type × 5 themes × 3 text scales |

---

## 11. Measuring "value added", not just engagement

| Category | Metric | Why |
|---|---|---|
| Habit | % WAU with ≥ 4 active days/week; median streak | A sign the habit is forming |
| Depth | **Books finished per user per month**; % cards verified (not skimmed) | Real reading, not scrolling |
| Learning | Recall-card accuracy; 7-day recall on spaced review; words kept in the word list | Did the reading stick? |
| Wellbeing | Monthly 1-question in-app survey: *"Did BookReel make your week better?"* (1–5); **regret rate**: "Do you wish you'd spent that time differently?" | Checks against building a compulsion |
| Health guardrails | Late-night usage share; sessions over 2 h; notification opt-out rate | Warning signs of compulsive use or annoyance |
| Growth | Shares per WAU; installs per share | Viral loop |

**Rule:** an A/B test that raises time spent but lowers books finished, recall accuracy, or the wellbeing score is a **failed test.**

### Validation plan
1. **Paper/Figma prototypes** → 5-user usability tests per round (Nielsen: 5 users find most usability problems), 3 rounds before beta.
2. **Comprehension study** in closed beta: same chapters read in Reel mode (with and without recall cards) vs Page mode; measure understanding. If Reel mode is worse, tune card length and recall frequency until it matches or beats Page mode.
3. **Diary study** (2 weeks, 10–15 users) on habit formation and feelings about streaks and leagues.
4. Ongoing A/B tests with the guardrail metrics above.

---

## 12. Changes made to `DESIGN.md` because of this document
- The cross-book "Continue reading" infinite feed became a **session-based** experience with a designed ending (§5.3).
- Card actions moved from a right rail to a **bottom action row** (§5.2).
- Added **Recall** and **Reflect** cards (§5.2).
- The default leaderboard scope is **Friends + Leagues**; Global is opt-in (§5.7).
- The streak-risk notification moved to 8 pm and uses non-threatening copy; social notifications are grouped into a daily digest (§5.10).
- Added a **weekly-goal** alternative to daily streaks (§7).
- The dyslexia-font option is joined by a **letter/word spacing** control (§6.1).
