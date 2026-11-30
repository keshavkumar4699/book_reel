# Cloro: premium-feel audit

_30 Nov 2026. Measured against "The Psychology of Premium Apps": premium isn't the look (AI makes every app look decent) but evidence of care in three places._

**Status:** all four phases are done (30 Nov 2026; `docs/UX_DESIGN.md`, Revision 21). The break-it list below is now a set of tests; see "Where each is tested".

1. **Every state answered:** the reader always knows what just happened, can take it back, and knows what to do next.
2. **One product, not 80 screens:** the same situation looks and reads the same everywhere.
3. **Failures handled well:** the worst moments (a payment that fails, a lost streak, no connection) are designed as carefully as the happy path, and can end up feeling better than if nothing had gone wrong.

**How this was done:** I went through all 93 files of the app (27,600 lines) and read:
- every toast (47) and error handler (94);
- every empty state (17) and destructive action;
- every limit, quota and fallback, and every permission request;
- the server endpoints the app does and doesn't use.

References are `file:line` under `app/lib/` unless marked otherwise.

---

## What already works

Copy these patterns everywhere:

- **Books folder** (`features/library/books_folder_sheet.dart`):
  - every state has words ("Looking for new books…", "No new books in …", "Can't read … Choose it again");
  - losing access has a one-tap recovery.
- **"Can't reach Cloro right now" + Try again** (Journal, people, friends, reader profiles). It says what failed, that your reading is safe, and what to do.
- **Kudos:** the heart fills at once, and goes back with a message if the server refuses.
- **Username taken:** an inline error in Edit profile; the sheet stays open with what you typed.
- **On-device AI:** download progress, cancel, and a failure with the full error and **Copy the error**.
- **Account deletion:** says exactly what goes and what stays, and nothing is deleted if the server can't be reached.

---

## 1. Every state answered: what happened, take it back, what's next

### Things that pretend, or go silent

| # | Where | What happens now | Change |
|---|---|---|---|
| 1 | **"This cut feels wrong"** `features/reader/reader_screen.dart:1092` | Shows "Thanks! Reports like this help us cut cards better." **Nothing is recorded or sent.** The video calls this *design theater*. | Record the report (book, chapter, the reel's sentences, cut type) on the phone and send it with feedback when online. Ask one optional question with chips: *cut mid-thought · too long · too short · wrong emphasis*. If the report can be acted on (a free book with AI cuts), re-cut that chapter. |
| 2 | **Skimmed reels** `features/reader/reader_screen.dart:633` | A reel read too fast, or only glanced at, counts for nothing, with no sign of it. This is the video's Undertone "too short to count" moment, but silent. | Show a quiet line on the reel, at most once a day: "Too quick to count — take your time ✨". Give the goal line a visible tick when a card does count, so the rule is learnt by feel. |
| 3 | **AI quota used (paid plans)** `data/ai_client.dart:77`, `data/segments.dart:125` | The server answers 402 and the app quietly falls back to cards cut on the phone. A paying reader never learns the month's AI books are used up. | See §2.1: show the limit with a renewal date. In the reader, the chapter card says "Cut on your phone · your 3 AI books this month are used · renews 1 Dec". The server already has **`GET /v1/me/ai-usage`** (`server/src/app.ts:180`); **the app never calls it**. |
| 4 | **AI cuts in general (paid)** `data/segments.dart:125` | Cards cut by Claude arrive in the background, and the feed rebuilds under the reader. Nothing says which kind of card is showing, or that better ones are coming. | A small chip on the chapter card: "Cut by Claude" or "Cut on your phone · Claude's cut on its way". If the AI cut can't arrive (offline, quota), say why once. |
| 5 | **Natural voice used up** `services/read_aloud.dart:253` | When today's natural-voice allowance is used (429), read-aloud switches to the phone's robotic voice for an hour, unexplained. | A one-time toast: "Today's natural voice is used up; the phone's voice reads until tomorrow". Show the allowance left in Settings → Read aloud. *(Needs a speech-usage endpoint on the server; none exists.)* |
| 6 | **Streak freezes** `core/habit/habit_engine.dart:194`, toast at `features/reader/reader_screen.dart:762` | A freeze is spent silently when you come back after a missed day. The goal-met toast says only "Goal done · 12-day streak". | "A freeze kept your 12-day streak 🧊 (0 left this week, back Monday)". |
| 7 | **Streak lost** (same place) | The streak silently restarts at 1. In a habit app this is the scariest moment. | See §3: a kind "fresh start" moment. |
| 8 | **Reminders with permission denied** `features/reader/goal_setup_sheet.dart:75, 207` (result of `services/notifications.dart:50` ignored) | If Android's notification permission is refused, the switch still shows **on** and promises a reminder that never comes. | When refused, turn the switch back off and say "Reminders need notifications" with an **Open settings** button. |
| 9 | **"Add a free classic"** `features/library/library_screen.dart:171` → `data/library.dart:45` | Once the starter book has been imported, removing it and tapping this button **does nothing**. | Let it re-add the starter book (clear the flag on remove, or bypass it here). Show progress while it's prepared. |

### No way to take it back

At the moment the app has only one toast with an action ("See" on the goal-met toast), and no undo anywhere.

| # | Where | Now | Change |
|---|---|---|---|
| 10 | Remove a highlight on a reel `features/reader/cards/text_card.dart:423` | Gone at once, silently | "Highlight removed · **Undo**" |
| 11 | Unsave a reel (rail) `features/reader/reader_screen.dart:964` | "Removed from saved", no undo | Add **Undo**. When saving, add **View** (opens the Notebook's Saved tab). |
| 12 | Unlike `data/notebook.dart:498` | The liked quote's words are deleted with the like | "Removed from liked · **Undo**" (keep the words until the toast goes) |
| 13 | Notebook: remove saved `features/notebook/notebook_screen.dart:226`, swipe away a highlight `:253`, remove a word `:303` | All instant and permanent | Each gets an **Undo** toast. |
| 14 | Remove a book `features/library/library_screen.dart:78` | Confirm dialog, then gone, with no toast | Swap the dialog for "Alice removed · **Undo**" (delete the files when the toast ends). Fewer taps, and safer. |
| 15 | "Start from the beginning" `features/library/library_screen.dart:74` | Jumps to `c0.b0.s0`, which may be the title or copyright page rather than chapter 1 (the rest of the app uses `bodyStart`). Your old place is overwritten once you read. | Start at `bodyStart`. Toast: "From the beginning · **Back to page 128**". |
| 16 | Delete your own comment `features/journal/feed.dart:450` | Instant | **Undo**, or a confirm |
| 17 | Reflections `features/notebook/notebook_screen.dart:310` | Can't be edited or deleted at all | Tap to edit, swipe to delete (with Undo). |

### What's happening and what's next

| # | Where | Now | Change |
|---|---|---|---|
| 18 | Opening a book `features/reader/reader_screen.dart:1171` | A bare spinner, even while a big book's cards are cut for the first time | "Opening *Alice*…", then "Cutting 12 chapters into cards…" with progress. |
| 19 | Comment that fails `features/journal/feed.dart:437` | The text you typed is **lost**; nothing shows it's sending | Show "Posting…" on the comment; on failure keep the text with **Try again**. |
| 20 | "Couldn't load comments." `features/journal/feed.dart:466` | No way to retry | Add **Try again**, as the feed has. |
| 21 | Find people by @name `features/social/people_screen.dart:137` | The prompt closes and a toast says nobody has that name | Keep the prompt open with the error under the field, so a typo is one fix away. |
| 22 | Edit profile while offline `features/profile/profile_screen.dart:1364` | Saves without a word | "Saved · it will sync when you're online". |
| 23 | Sync, anywhere `features/settings/settings_screen.dart:201` | Nothing shows whether reading and notes have reached the server | On the Online features row: "Synced 2 min ago" or "3 days of reading waiting to sync". |
| 24 | Toasts after saving a reel or a note `features/reader/reader_screen.dart:964, 1136` | Say "Saved to your Notebook" | Add **View**: the next step, one tap away. |
| 25 | Onboarding `features/onboarding/onboarding_screen.dart:29` | If the starter book fails, the button stays on "Preparing your first cards…" forever. Step 2 has no back arrow and no "2 of 2". | Catch the failure ("Couldn't prepare it · Try again · Go to Library"), add a back arrow, and show the step count. |

---

## 2. One product, not 80 screens

### 2.1 One pattern for every limit

The video's Undertone fix: one badge, "2 of 2 sessions used", the exact date it renews, and the same wording everywhere. Cloro has four limits, and none is shown that way.

| Limit | Shown today | Where it should show |
|---|---|---|
| AI books a month (paid plans) | Nowhere; silent fallback (#3) | Settings → Plan, the reader's chapter card, the premium screen. **Endpoint exists** (`GET /v1/me/ai-usage`). |
| Natural voice per day | Nowhere; silent fallback (#5) | Settings → Read aloud, the Listen button's sheet. *(Endpoint needed.)* |
| Streak freezes per week | Profile → Streak ("1 freeze left") | Also in the goal toast when one is used (#6), with the refill day. |
| Free on-device AI model size and memory | Settings → On-device AI | Fine as it is. |

**One widget, `KitAllowance`:** "**2 of 3** AI books this month · renews **1 Dec**", with a thin bar, used in all of these places.

### 2.2 One error vocabulary

- **Raw technical errors shown to readers:** 9 messages paste an exception into the text:
  - `features/library/library_screen.dart:47`
  - `features/share/share_sheet.dart:265`
  - `features/reader/reader_screen.dart:1169`
  - `services/billing.dart:264`
  - `services/local_voice.dart:204, 214`
  - `services/on_device_ai.dart:266, 336, 429`

  The AI-model screen is the only place where a raw error helps (its Copy button sends it to us). Everywhere else, say what happened in words and put the details behind "Copy details".
- **Three phrasings for the same kind of failure:**
  - "Could not …" (3 places);
  - "Couldn't …" (19);
  - "Can't …" (8).
  
  Use one voice: "Couldn't …" plus what to do.
- **Four icons for "something went wrong":** `cloud_off` (13), `error_outline` (4), `info_outline` (2), `broken_image` (3). Use `cloud_off` only for connection problems and one icon for everything else.
- **One helper:** `showKitError(context, what, {retry, details})`. It picks the icon, adds **Try again** when a retry is given, and hides details behind Copy. All 19 failure toasts move to it.

### 2.3 "Needs the server", said one way

Today it's handled four ways:
- **Profile:** Find people hidden.
- **Journal:** Find people hidden, and the feed becomes "Your reading shows here".
- **People screen:** "Following needs the Cloro server" (`features/social/people_screen.dart:63`).
- **Plan sheet:** a caption.

Pick one: hide social entry points without a server, and use one sentence where a screen can't be hidden.

### 2.4 Instructions that disagree with the app

| Where | Says | Actually |
|---|---|---|
| Notebook, no highlights `features/notebook/notebook_screen.dart:238` | "Tap a sentence while reading to highlight it." | A tap shows a word's meaning; **a long press** highlights. |
| Notebook, no words `:280` | "Long-press any word…, then Add to word list." | **Tap** a word, then "Add to word list" in its sheet. |
| Gesture guide `features/reader/reader_screen.dart:1819` | Long-press empty space: "Theme, sound, contents and more" | The menu is now Contents, Page mode, Gestures, Settings, This cut feels wrong. |
| Music list, empty `features/reader/music_list.dart:33` | "tracks added to its sounds folder play while you read" | Readers can't reach the app's folder. Point to the music folder setting instead. |

### 2.5 Empty states with a next step

Each of these explains, but offers no button:
- **Notebook:** all five tabs.
- **Profile:** Books and Liked quotes (`features/profile/profile_screen.dart:728, 876`).
- **Journal:** "Your feed is quiet" when offline.
- **Reader profile:** "No reader found".

Give each one action, such as **Keep reading** (to your book) or **Open Library**.

### 2.6 One way to show plans

The premium screen and Settings → Plan show the same plans with different rows, price formats and wording. Use one plan row widget in both. After a purchase from Settings, show the same "Welcome to Lite" moment the premium screen shows.

---

## 3. Failures as the premium moment

The video calls this the *service recovery paradox*: a failure handled well can leave people happier than if nothing had gone wrong. These are Cloro's worst moments, each with the moment it could become.

| Moment | Now | Make it |
|---|---|---|
| **Streak lost** (#7) | Silently back to 1 | A calm card the next time you read: "Fresh start. Your best stays **23 days** 🏅. 3 cards today starts a new one." It shows when freezes refill. A Lite perk could be one **streak repair** a month (the server already tracks streaks). |
| **A book won't open** `features/reader/reader_screen.dart:1169` | "Could not open this book." + a raw error, with no buttons | Plain words, then **Try again**, **Back to Library**, **Remove it**, **Send it to us** (feedback with the error). |
| **Import fails** `features/library/library_screen.dart:44-55` | A dialog with only OK, and sometimes a raw error | Say why in words: "This book is copy-protected (DRM)" or "This PDF is scanned images, not text". Then a next step: "Where to find DRM-free books" (Gutenberg, Standard Ebooks) and **Send us the file name**. |
| **Books folder skips a file** `services/books_folder.dart:217` | Silently "left alone" | "2 files in Books couldn't be opened" in the folder sheet, each with its reason. |
| **Payment pending** `services/billing.dart:233` | "Waiting for the payment to go through…" | "Some payments take a few minutes. Keep reading; Lite switches on by itself, and we'll tell you." |
| **Payment declined** `services/billing.dart:237` | Play's raw message, or "did not go through" | "The payment didn't go through. Nothing was charged." Then **Check payment method** (opens Play's payment settings), **Try again** and **Contact us**. This is the video's crypto-card fix, step for step. |
| **Restore finds nothing** (`BillingController.restore`, `services/billing.dart`) | Silence: did the tap work? | "No Cloro subscription on this Google account" plus "Signed in to another one?". |
| **Subscription ended** `services/billing.dart:220` | The plan silently goes back to Free | "Your Lite plan ended on 3 Dec. Your books and notes are all here." Then **Renew**. |
| **Offline** (Journal feed falls back to your own reading, `features/journal/feed.dart:140`) | Correct but plain | Cloro's "Chrome dino": "You're offline: perfect for reading 📖", with **Continue reading**. Reading never needs the connection, so say so proudly. |
| **"Doesn't count as finished yet"** `features/reader/cards/special_cards.dart:395` | Only "Back to library" | **Read what you skipped**: jump to the first skimmed card, so a disappointment becomes a path. |
| **On-device AI won't load** `features/settings/settings_screen.dart:413` | Try again, Remove, Copy the error | Also **Try the smaller model (345 MB)** and **Report this** (sends the error with feedback). |
| **Read-aloud fails** `features/reader/reader_screen.dart:857` | "Couldn't read this aloud" | Say which voice failed, and offer **Use the phone's voice**. |

### Break it on purpose (a test pass to run before each release)

1. Airplane mode in the middle of an import, an AI cut, a Gemma download and a voice download.
2. Kill the app halfway through each download, then reopen it.
3. Revoke the books folder's access, then delete the folder.
4. Fill the phone's storage, then start a download.
5. Deny notifications, then turn reminders on.
6. Play test cards: pending, declined, cancelled, refunded, expired.
7. A corrupt EPUB, a DRM EPUB, a scanned PDF, a 2,000-page book.
8. A fresh install with no network, no books and no server.
9. Miss two days with one freeze left, then three days.

Most of these can be widget tests with the fakes the suite already has: FakeServer, FakeStore, FakeRuntime, the fake books folder.

**Where each is tested** (all under `app/test/`):

| # | Case | Tests |
|---|---|---|
| 1 | Airplane mode mid-way | Imports need no connection. Claude's cuts offline: `data/visible_system_test.dart`. Gemma's download: `services/on_device_ai_test.dart` (the connection drops). The voice's: `services/local_voice_test.dart` (a failed download says why). |
| 2 | The app killed mid-download | `services/on_device_ai_test.dart` (nothing half-there after a restart); `services/local_voice_test.dart` (the real installer resumes a cut download). |
| 3 | The books folder revoked or deleted | `services/books_folder_test.dart` (a folder that can't be read says so; choosing it again mends it). |
| 4 | A full phone | `services/on_device_ai_test.dart` (space checked first; full mid-download); `services/local_voice_test.dart` (full mid-download); `data/data_layer_test.dart` (a save that fails). |
| 5 | Notifications denied, reminders on | `widgets/undo_flows_test.dart` (reminders the phone refuses). |
| 6 | Play's test cards | `services/billing_test.dart` (pending, rejected and cancelled purchases); `widgets/billing_notice_test.dart` (pending, declined, nothing to restore, a plan that ended). |
| 7 | Bad and huge books | `core/epub_parser_test.dart` (not an EPUB, DRM, a 2,000-page book with and without chapters); `core/pdf_text_builder_test.dart` (scanned, no text); `widgets/undo_flows_test.dart` (an import that fails says why). |
| 8 | A fresh install with nothing | `widgets/fresh_install_test.dart` (no server, no network, no books; the first book failing, then Try again or the Library). |
| 9 | Missed days and freezes | `core/habit_engine_test.dart` (two missed days with one freeze left, then three); `data/visible_system_test.dart` (a freeze or a fresh start, told with the goal). |

**What the pass found, now fixed:**
- One failed save (a full phone) left an uncaught error and made the save queued behind it skip. Saves now carry on, and the latest copy lands once there's room (`app/lib/data/json_store.dart`).
- A full phone mid-download said "Try again, ideally on Wi-Fi". The voice and Gemma downloads now say "Your phone is out of space. Free up about 244 MB, then try again" (`app/lib/services/out_of_space.dart`). Gemma's download errors also lose their type name ("Connection reset by peer", not "SocketException: …").
- A 2,000-page book with no chapters is cut in one piece: about 0.7 s on a desktop, a few seconds on a phone. That's acceptable because it runs in the background once, behind "Cutting it into cards…", and is kept afterwards.

---

## Suggested order

| Phase | What | Effort |
|---|---|---|
| **1: honesty and undo** ✅ | #1 a real cut report; #9 the dead "Add a free classic"; #8 denied permission; #10–#17 undo with one helper (`showKitToast(…, actionLabel: 'Undo')` plus deferred deletes); #19–#20 comments; §2.2 error helper and no raw errors; §2.4 wrong instructions | ~2 days |
| **2: visible system** ✅ | #2 skim feedback; #3/#4 AI cut status and the allowance widget (endpoint exists); #5 voice notice (plus server endpoint); #6 freeze toast; #18 opening progress; #23 sync status; #24 View on saves | ~3 days |
| **3: failure moments** ✅ | Book-won't-open screen; import help; billing pending, declined, restore and expired; streak fresh start; offline moment; "Read what you skipped"; smaller-model fallback; folder skip report | ~3–4 days |
| **4: polish** ✅ | Empty-state actions (§2.5), one plan row (§2.6), onboarding back and step count (#25), the break-it test pass | ~2 days |
