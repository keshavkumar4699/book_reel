# Cloro: growth plan

_30 Nov 2026. Drawn from "the five design genres behind every premium app" and the premium-feel audit (`docs/PREMIUM_AUDIT.md`), applied to what Cloro already is._

**Status (30 Nov 2026):**
- **Done:**
  - #1, the reading room, is the Journal's first sight;
  - #3: a finished book slides onto her shelf, and "Your week in the reading room" is a share card;
  - #6: the fresh start, the freeze announced and the Lite streak repair;
  - #15: "Cut by Claude", and "2 of 3 AI books this month" in Settings → Plan;
  - #17, the premium-feel audit: all four phases (`docs/UX_DESIGN.md`, Revision 21).
- **Partly done, #2:** the lamp glow lights the room, the finished-book moment and the room's share card. The premium screen still wears the logo's red-orange halo; changing it to the lamp is a brand decision, left open.
- **Next:** the widget (#4) and the notification copy (#5).

## Cloro's genre: Atmosphere, led by a character

**The problem:** Cloro mixes a reel feed (TikTok), a profile (Strava), colours (Google Fit), a header (Instagram) and a streak (Duolingo). That's "the average of every app", which reads as cheap in the first 50 milliseconds.

**What it already has:**
- the atmosphere: full-screen painted scenes, slow motion, ambient music, very little text;
- a girl reading at a desk under a warm lamp (`app/lib/ui/study_scenes.dart`).

**What it lacks** is what brings people back every day in Finch or Duolingo: a character that needs you.

**The direction:** people step into a reading room, and the room depends on their reading. The stats (the Data genre) and the share cards (the Loud genre) support it; they don't lead.

## The list, in order of growth impact

### A. The signature
1. **The reading room: a character with a job.** The girl's room shows your reading:
   - books you finish line her shelf, in their cover colours;
   - a plant grows with your streak, and droops (never dies) when you miss;
   - her lamp is lit once you've read today;
   - she's asleep at her desk if you've been away, and looks up when you come back.

   It's the hero of the Journal tab. If you removed it, the app would lose its heart; that's the video's test. Later, Lite can add rooms and decor.
2. **One material Cloro owns: the warm lamp glow.** In the room, the finished-book moment, the share cards and the premium screen. Opal has its gem; Cloro has the lamp. *(The app icon stays the Cloro mark for now: changing it is a brand decision.)*
3. **One moment people screenshot.** Finishing a book: it slides onto the shelf, with a share card of your room. Plus a weekly "your week in the reading room" card.

### B. Coming back every day
4. **A home-screen widget, designed first:** the lamp, today's goal and one line of your book. Tapping it opens the next reel.
5. **Notifications that sound like a person:**
   - specific to the book and the habit ("Alice just fell down the rabbit hole. 3 cards before tea?");
   - the room ("Your lamp's still on: 2 cards left today");
   - a give-up note after three ignored days ("We'll stop reminding you for now. Your room will be here.");
   - never more than one a day.
6. **A lost streak as a designed moment:** a kind fresh start, the freeze announced when it saves you, and a monthly streak repair for Lite.
7. **A coach line under every number:** "40% more than last week" or "Slow week. 3 cards tonight keeps it going".

### C. Sharing as the growth engine
8. **Share as video:** a passage as a 9:16 reel (the scene moving, the lines appearing, the music), for Reels, TikTok and Shorts. This is the biggest lever and the most work.
9. **Share themes people pick and pay for:** seasonal styles, and styles in the book's own colours, with a few premium.
10. **Every share opens Cloro:** share links (`/c/:id`, already served) lead to a web page with the passage, "Continue reading in Cloro" and the Play Store.
11. **Referral rewards:** "you both get a week of Lite", on the existing invite codes.
12. **Reading together:** weekly challenges and small book clubs, on top of the existing leagues.

### D. The first 50 milliseconds
13. **The first screen and the store screenshots show the room:** the lamp comes on as you start, not a generic welcome. The marketing screenshot tests produce the images.

### E. Converting at the moment of desire
14. **Moment-based paywalls,** besides the one at launch: a chapter finished ("Want Claude to cut this book?"), the last freeze used, a premium share theme picked.
15. **Paid value made visible:** "Cut by Claude" on chapters, and the allowance badge ("2 of 3 AI books · renews 1 Dec").

### F. The foundation
16. **A design-language file** (`docs/DESIGN_LANGUAGE.md`) that every new screen reads first:
    - the genre and the lamp;
    - one UI font family, one icon set, one spacing scale;
    - motion rules and copy rules ("sounds like a person").
17. **The premium-feel audit** (`docs/PREMIUM_AUDIT.md`): the moments AI skips (the empty screen, the error, the win).
18. **The gap among competitors:** extract the design rules of the top book and reading apps (with Apptweak, or by name) and find what they all do the same.

## Order

1. **The reading room and its signature moment** (#1–3).
2. **The premium-feel audit**, all four phases (#6, #15, #17 among them).
3. **The widget** (#4) **and the notification copy** (#5).
4. **Referral rewards** (#11) **and moment-based paywalls** (#14).
5. **Share as video** (#8), once the room makes those videos recognisably Cloro.
6. **The rest:** themes, web share pages, reading together, the store's first screen, the design-language file and competitor research.

None of this makes growth certain. Cloro still has to reach people: the production steps in `docs/PRODUCTION_PLAN.md`. This list makes each person who arrives more likely to stay, share and pay.
