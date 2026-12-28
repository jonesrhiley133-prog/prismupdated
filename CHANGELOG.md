# Changelog

All notable changes to Prism will be documented in this file.

## [0.104.0] - 2026-12-28

### Added

- Paydays, at the top of Work › Earnings (and Paychecks). Tell Prism the last day you got paid and it plans every payday after it: every 2 weeks by default, or weekly. You'll see the next payday and how many days away it is, plus a list of scheduled paychecks for the next six paydays. Tap one to record it, or use "I got paid". Recording a paid date moves the plan forward on its own.
- Tax estimates for your state. Choose the state you work in (all 50 states and DC) and your filing status to see what each paycheck takes home after:
  - federal income tax;
  - Social Security and Medicare;
  - your state's income tax;
  - any state disability or paid-leave premium (for example California SDI, New York PFL, Washington PFML).
  These use 2026 rates. You can also add children/dependents, before-tax deductions (401(k), health insurance), a city or county tax % and extra withholding. They're in the Paydays card, under Work settings › Taxes, and an "Estimate taxes" button in the paycheck editor fills in tax and take-home for you.
- Optional usual paycheck amount per job, used for estimates instead of your shifts.

### Changed

- Pay schedules still default to every 2 weeks. With no start date set, pay periods now count from the job's start date.

## [0.103.0] - 2026-12-25

### Added

- Holidays from around the world in the Calendar. Over 250 days are shown on their dates, with an emoji on each day in the month view and the full list (who keeps it, and what kind of day it is) under the selected day. The week and day views show them as all-day items. They cover:
  - public and national holidays across Africa, the Americas, Asia, Europe, the Middle East and Oceania;
  - Christian (including Orthodox), Jewish, Muslim, Hindu, Buddhist and Sikh holidays;
  - cultural days such as Lunar New Year, Nowruz, Songkran, Mid-Autumn, Carnival and Día de Muertos;
  - international days such as International Women's Day and DID Awareness Day.
- Holiday dates are worked out on the device for any year, with no internet needed. Jewish holidays and Easter (Western and Orthodox) are exact. Muslim holidays can be a day off from the date announced after the moon is seen, and they say so. A few holidays that follow the moon only appear for the years that have been announced.
- Holidays are on by default. Under Calendar › Filters, you can turn them off, or show only some kinds (public, religious, cultural, international) or regions.

## [0.102.0] - 2026-12-25

### Added

- Discord presence, rebuilt as the Prism Presence Bridge, in Settings › Integrations › Discord › Presence. Templates: "Fronting: names", "System + fronter" ("The Starlight Constellation · Currently fronting: Justin"), "How many", or your own two lines with fill-ins. Privacy controls: headmates who are never shared; showing or hiding the system name (hidden by default), co-fronters and the duration; a pause button; and pausing by itself while Prism is locked. A privacy preview shows exactly what leaves your device. Sharing is off until you turn it on, and turning it off clears your status straight away.
- A Compatibility card shows what your device can do (showing activity, sign-in, background updates, pictures, several fronters). Each item says "Not confirmed yet" until it has actually worked on that device, and a failed update shows as failed and is retried with growing pauses. It's never shown as done.
- Android: Discord presence through Discord's official Social SDK, via the Discord app on your phone or a Discord account you link (Discord's own sign-in, presence-only permissions, never your password). This is only in builds that include the SDK, which Discord gives to developers; other builds say "Not in this build". iPhone says it isn't available yet. Channel webhooks work everywhere.
- Discord now has a row in Settings › Integrations.

## [0.101.0] - 2026-12-25

### Added

- Fronting status in a Discord channel: Prism can post who's fronting to any Discord channel through a webhook, from your phone or any device, no bot needed. Keep one status message that's edited on every switch (pin it for a live status board), or post a new message for each switch as a log. Shows names with pronouns, colour and picture, "since 2:30 PM · 47 minutes ago" in each reader's own time, and an optional footer. Hide headmates, or show only how many are fronting, and it never pings anyone. Set it up in Settings › Discord › Fronting status in a channel. The webhook link stays in this device's secure storage and is never synced.

## [0.100.0] - 2026-12-24

### Added

- Discord Rich Presence: your Discord profile can show who's fronting ("Playing Prism · Fronting: Ivy, Sol"), with an optional second line, the time since the switch, a picture and a button, and it updates by itself when you switch. Choose headmates who are never named, or show only how many are fronting, or only your own text. Discord only allows this from its desktop app, so it runs in Prism on Linux and Mac (switches logged on your phone show up once they sync). Set it up in Settings › Discord; it needs a free Discord Application ID, and the page shows how to get one.
- Discord server widgets: add your servers in Settings › Discord and put them on Home to see how many are online, who's around and who's in voice, with a Join button. Works on every device; the server needs its widget turned on in Discord.
- Discord invite links (discord.gg/…) in posts, boards, journal entries and chat now show the server, how many are online and a Join button.

## [0.99.0] - 2026-12-23

### Added

- Prism for Wear OS: a companion app for the watch. See who's fronting, tap a name to log a switch from your wrist (it's logged on the phone with the time you tapped, even if Prism is closed there), add a "Who's fronting" complication to your watch face, and turn on gentle check-in buzzes every 2, 3 or 4 hours during the day. The watch app comes with each Android build as Prism-Watch; see docs/deploy/wear-os.md to install it.

### Changed

- In-app updates ignore the watch app that now ships in the same release.

## [0.98.0] - 2026-12-23

### Added

- Wardrobe: a new page for clothes and outfits. Add pieces with a photo, what kind they are and who likes or owns them, and mark comfort pieces for hard days. Save outfits from your pieces (or a photo of the whole look), who they're for and what they're for. "What should I wear?" suggests outfits for whoever is fronting, comfort ones first on a hard day, rotating so the same thing doesn't come up every time, or puts one together from their pieces. It's in the More menu.
- NFC stickers (Android): stick cheap NFC stickers around your home and tap your phone on one to log a switch, start or end sleep, check in to a place, note where something is in Lost & found, log a mood, write in the journal or open a page. Set them up in Settings › NFC stickers. A sticker holds only a code that opens Prism, nothing private, and you can change what it does without rewriting it.

## [0.97.0] - 2026-12-23

### Added

- Lost & found: a new page for noting where things were put — keys, meds, a charger — with a photo of the spot, who put it there and when. Search by the thing, the place or who left it. Mark something as "can't find it" and it stays at the top until it's found. Places you've used before are one tap away. It's in the More menu and can be moved to the nav bar.
- Quick Settings tile (Android): add "Fronting" to the pull-down shade to see who's fronting at a glance. Tap it to pick who's fronting now from a short list (recent fronters first) without opening Prism; "Everyone…" or a long-press opens the full front picker. A switch picked while Prism is closed is logged with the time it was tapped.
- Theme songs on switch: when someone with a theme song switches in, Prism offers to play it, or plays it straight away. Choose in Music › Settings › Theme songs, and optionally keep going with their favourites. Music that's already playing is never interrupted.

## [0.96.0] - 2026-12-23

### Added

- Share to Prism: in any app's Share menu (TikTok, Instagram, YouTube, X, Reddit and more), pick Prism, choose who is posting, add a few words if you like, and post it to a board, the journal, a story, a blog post or a chat. (Android)
- Shared posts and videos play right inside Prism. Links to TikTok, Instagram, YouTube (including Shorts), X, Facebook, Reddit, Threads, Bluesky, Pinterest, Vimeo, Twitch, Spotify, SoundCloud, Dailymotion and Streamable show as a card with who posted it and a preview, and play in place using each site's official embedded player. Other links show a preview and open full screen inside Prism.
- Only the link itself opens the post outside Prism. If something inside a player tries to open the site or app, Prism asks first.
- Cards work anywhere a link is posted: board posts, journal entries, blog posts, chat messages and member notes. Pasting a link is enough, on every device.
- Stories can hold a link or video: use "Link or video" in the story maker. The story pauses while it plays.

## [0.95.1] - 2026-12-23

### Changed

- Notes now follow see-through themes too: note cards, the round filter and layout buttons, the All / Pinned / Folders / Tags pills, and a few Notes pickers were still solid.

## [0.95.0] - 2026-12-23

### Changed

- See-through themes now reach the whole app. When a theme makes cards transparent, the Home cards (Activity, Currently fronting, Today at a glance, Upcoming), quick-action tiles, Health tiles and cards, note cards, Headmate tools cards, filter chips, tab bars, search and select fields, round icon buttons and the navigation bar all follow it, instead of staying solid.
- Setting an opacity for cards, inputs or the navigation bar now works on its own, without also having to pick a colour.
- Buttons, chips and tiles follow the card see-through setting unless the theme sets their own. "Reduce transparency" in Accessibility still keeps everything solid.

## [0.94.0] - 2026-12-22

### Changed

- **Choosing headmates is now a dropdown everywhere.** The long walls of name chips and avatar grids that made you scroll to find someone are gone. Each one is now a single field that shows who's chosen; tap it for a compact list with search, avatars, pronouns and checkmarks. Pick several and tap **Done**, or pick one and it closes by itself.
- This covers every editor and filter that listed alters: trackers, habits, health, triggers and exports, dissociation, nutrition, finance, work, school, music, notes, polls, social posts and stories, scrapbook, headspace, subsystems, locations, media, companions, games, cozy mailbox, safety plans, profiles, automations, fronting stats, clinician reports, notifications and more.
- Options like **Everyone**, **Whole system** and **Unknown** sit at the top of the list where they apply, and people fronting now are marked.
- **Logging a front** and **onboarding** now use the compact searchable picker at every system size instead of a big tile grid.

## [0.93.0] - 2026-12-21

### Added

- **Music on your phone (Android).** The first time you open Music, Prism asks once whether it can use the music already on your phone. Say yes and every song shows up in your library within seconds, with no importing: nothing is copied, and songs play from where they are, offline, with every listen timed as usual.
- New songs you add to the phone appear by themselves, and songs you delete from the phone leave Prism, whenever you come back to the app. Covers come from the phone too.
- Ringtones, voice notes and other clips under 30 seconds are left out, and songs you'd already imported as files aren't added twice.
- Removing a phone song from Prism never deletes it from the phone. **Bring back removed songs** restores them, and **Stop using** takes them all out of Prism without touching the files.
- Find it in Music › Settings, the Connections page and the Add music sheet. If Android stops asking, Prism explains how to allow it in Android's settings.

## [0.92.0] - 2026-12-21

### Added

- **YouTube and SoundCloud play inside Prism.** YouTube, YouTube Music and SoundCloud songs in your library now play in Prism through each service's own embedded player, with previous and next buttons and a queue. Prism times them from the player's play, pause and end events, so they count in history and stats like any other song. It also saves the song's length once it knows it. YouTube's rules require the player to stay on screen, so these songs don't keep playing in the background. Videos whose owners block embedding say so and offer to open in the app instead.
- **Listening in other apps (Android).** Music › Connections can now record songs you play in Spotify, YouTube Music, SoundCloud, Apple Music, Deezer and other apps on your phone:
  - **Setup:** turn it on and allow notification access when Android asks. Prism uses this only to see the song each app reports as playing. It never reads your notifications.
  - **Which apps:** you choose. Video and podcast apps stay off unless you pick them.
  - **How songs count:** only time spent playing counts. Songs played while Prism is closed are recorded the next time you open it, credited to whoever was fronting at the time, following your Music settings.
  - **In History:** these songs appear as "Played in another app."
- **Your own YouTube key (optional).** Add a YouTube Data API key in Music › Connections, using the steps shown there. With it:
  - The Search page can search YouTube. Results play right away or can be added to your library.
  - Saved YouTube links get their exact length.
  - Pasting a YouTube playlist link imports the whole playlist.

  The key is checked once when you save it and kept in this device's secure storage. It isn't synced, backed up or exported. A free key allows about 100 searches a day.

## [0.91.0] - 2026-12-21

### Added

- **Music, rebuilt (part one).** Music is now a set of pages instead of a single list. Listen, Discover, Library, Headmates and Stats sit in a row at the top, and everything else is under **More**: Search, Playlists, History, Sessions, Inbox, Memories and Connections. You choose which pages stay pinned in Music's settings. Your songs, playlists and favourites carry over.
  - **Listen.** A greeting, a **System Radio** mix of everyone's favourites, quick picks, recently played, mixes for each headmate, on repeat, recently added, your playlists and **On this day**. Tap the sliders to reorder or hide sections.
  - **Discover.** Daily, comfort, time-of-day, rediscover, never-played and shared mixes, built only from songs Prism can play. Each headmate gets a mix too. Artist radio and genre and decade shelves use what's in your library. **Explore elsewhere** opens a search on YouTube Music, SoundCloud, Spotify or Bandcamp.
  - **Search.** Searches songs, artists, albums, playlists, headmates, memories and past listens at once, with filters and recent searches. Paste a link to add it.
  - **Links and streams.** Add YouTube Music, YouTube, SoundCloud, Spotify or Bandcamp links; Prism fills in the title, artist and cover from the link. Internet radio and direct audio addresses play inside Prism. Links to services open in their own app, because those services don't allow other apps to play their music.
  - **Who's listening.** Listening is credited to whoever is fronting, the primary fronter, headmates you choose, the whole system or nobody. You can also turn on private listening. If fronting changes mid-song, you choose whether the song stays with the first listener, is split, or goes to the new front. Music never stops for a switch, and what's playing is never used to guess who's fronting.
  - **History.** Every listen made in Prism is recorded with the time actually played; paused time doesn't count. A song counts after 30 seconds or half its length, and you can change both. View history as a timeline or by month, headmate, artist, source or session. You can filter it, fix who a listen belongs to, split one in two, log one by hand, select many at once, delete, and export to CSV or JSON. Plays from older versions appear as history too.
  - **Import history and playlists.** Spotify (extended and account data), Google Takeout (YouTube Music, and YouTube videos if you want them), Last.fm CSV, ListenBrainz files or a public ListenBrainz username, other CSVs, and M3U and PLS playlists. Repeats of listens already recorded are skipped. Imported listens can be credited to whoever was fronting at the time.
  - **Headmate music profiles.** Each headmate has a bio, theme song, current and favourite songs, comfort songs, favourite artists, albums and genres, things to skip, the platform they use, a colour and their own listening. A **Music** card also appears on their headmate profile. **Listen as** changes who listening is credited to, never who's fronting. **Compare** shows what headmates have in common, without ranking anyone.
  - **Stats.** Listening time, songs, artists, streaks, skips, how much of each song was heard, top songs, artists and albums, day by day, a weekday and hour heatmap, sources, who was listening and new artists. Choose a range and one or more headmates.
  - **Playlists.** Playlists can have a description, a colour, a folder, owners, archiving and notes on each song. You can reorder, duplicate, merge, remove repeats and export to M3U. **Smart playlists** update themselves from rules such as times played, not played lately, favourite of a headmate, source, artist, genre or tag.
  - **Library.** Songs, artists and albums, plus **Tidy up**, which finds missing files, possible duplicates, and songs with no cover, artist, album or genre, or in no playlist.
  - **Sessions.** Start a session for a study block, an album listen or time together. Songs played during it are gathered into a recap you can save as a playlist or share as a track list.
  - **Inbox and memories.** Headmates can recommend or dedicate a song to each other and react to what they get. Memories attach a moment, a note and the people there to a song, and come back on **On this day**.
  - **Player.** Playback speed and a sleep timer that fades out, either after a set time or at the end of the song.
  - **Connections.** Shows what each service can honestly do in Prism and whether listening is being recorded. You can also stop a source from being recorded.
  - **Still to come.** Some things need access Prism doesn't have yet, so they aren't in this release:
    - In-app playback and account sign-in for Spotify, YouTube Music and SoundCloud.
    - Recording what other apps play.
    - Lyrics, music widgets and taste maps.
    - Music in Wrapped, Journal and Passport.

## [0.90.0] - 2026-12-21

### Added

- **More pages in the nav bar.** Headmate tools, Care, Medical ID, Presences and Triggers are now tabs, so they're easier to find. If you've customised your nav bar, they're added to your extra tabs once, and you can move or hide them in Settings > Navigation.
- **Swipe the nav bar.** The bottom bar now works like a phone's home screen. Swipe left for more pages of tabs, and the dots show which page you're on.
- **Presences.** A new page for noting presences you sense: someone new, a feeling that isn't yours, a figure in the inner world. Each time, you note how they seemed to feel, how clearly you sensed them, how they seemed toward the system and who noticed. Presences can be marked as coming back, emerging, faded or identified as a headmate. Their patterns appear in **Statistics > Presences**: how often they're noticed, common feelings, time of day and new presences over time.
- **Triggers.** A new Health section, also a tab of its own, where each headmate keeps track of their own triggers. Tap **I was triggered** to record what set it off, how strong it was, what happened, how long it lasted and what helped. Each trigger shows its history and what usually helps, and the page shows the last 30 days at a glance. Triggers are shared with Headmate tools > Triggers & glimmers.

## [0.89.0] - 2026-12-20

### Added

- **Care.** A new page for looking after the body and each other, opened from Home's actions or Health > More. It has five parts:
  - **Quiet signal.** Each headmate can pick a symbol, colour or word that means "I'm not OK", plus a short message. Sending it puts a note on chosen headmates' boards and opens a text to trusted contacts, so you can check it before it goes. Other headmates see it at the top of Home and can answer with **I see you**.
  - **Lost time.** Tap **I just lost time** to note when you came to, roughly how long it was, where you were and what you found, such as purchases, messages or an unfamiliar place. Each entry shows who was recorded as fronting then, and patterns show the time of day and places it happens most.
  - **Basic needs check.** A ten-second "have you eaten, had water, taken meds, rested…" check, with a small suggestion for anything you haven't done yet. You choose which needs it asks about. It's also offered after catching up in Headmate tools, since the new fronter may not know what the body has had.
  - **Low-capacity mode.** For hard days. Home shrinks to who's fronting and the basics: medication, food and water, rest, your support plan, the quiet signal and lost time. Birthday, holiday and horoscope notifications pause; medication and other reminders keep working. It can also turn on by itself when chosen headmates front.
  - **Early-warning heads-up.** Prism compares the last week with the six weeks before it, using sleep, mood, switches, dissociation, health symptoms, missed doses and lost time. When several get worse at once, a calm card on Home links to your support plan, the needs check and low-capacity mode. You choose which signals count and how many have to change. It's a nudge, not a diagnosis, and everything stays on your device.

## [0.88.0] - 2026-12-20

### Added

- **Headmate tools.** A new page for sharing a body, opened from the Members options menu or from a headmate's profile. It has five sections:
  - **Catch-up.** "What did I miss?" for whoever just came back. It shows who fronted while they were away, doses, appointments, mood, health and dissociation entries, triggers and glimmers that came up, changed agreements and plans made for them. Tap **I'm caught up** when you're done. Private entries stay hidden.
  - **Agreements.** System agreements, such as "no big purchases without a 24-hour wait". Each one records who agreed and who has concerns, so concerns stay visible instead of being overruled. You can mark one as active, a trial, paused or retired, and set a review date. Earlier wordings are kept.
  - **Front plans.** Plan who covers a work shift, a class, an appointment or bedtime, with backups. Afterwards, each plan shows whether it went to plan. Switching isn't always a choice, so this is a plan, not a promise.
  - **Body-sharing.** For each headmate, choose whether they do things on their own, check first, or don't do them while fronting. Activities include driving, spending money, taking medication and posting online. You can add a note to each.
  - **Triggers & glimmers.** Note what sets headmates off and what helps them feel safe, with the sense involved, how strong it is, who it affects and what helps. Tap **Noticed it** to keep track of how often each one comes up.
- **On profiles.** A **Sharing the body** section on each headmate's profile shows their body-sharing rules, their triggers and glimmers, their upcoming plans and the agreements they're part of. It also links to their catch-up.
- **Medication check.** If whoever is fronting agreed to check first, or not to handle medication, Prism reminds them before a dose is logged.

## [0.87.0] - 2026-12-20

### Added

- **Medical ID.** A card with what a paramedic or doctor would need. Open it from Health > More > Medical ID. It can hold:
  - your name, date of birth and blood type;
  - allergies, with the reaction and whether they're severe;
  - conditions and medications, which can come straight from Health;
  - emergency contacts you can call or text in one tap;
  - a note for responders, such as "I may not answer to my name or may seem confused";
  - communication needs and other details.

  It can also be shown from the lock screen with a new **Medical ID** button. You choose exactly which parts appear there.
- **Medication timeline.** In Medications, a timeline shows when each medication was started, changed or stopped. Editing the strength, amount or times records the change, and you can add a reason for it.
  - **Before and after.** Tap any change to compare sleep, mood, switches, dissociation and symptoms in the two weeks before and after it. This shows timing, not cause.
  - **Check-ins.** Note how a medication is going and any side effects you've noticed. Each medication's page shows its recent changes.
- **Therapy diary card.** A new **Therapy** section in Health.
  - **The daily card.** Rate urges and emotions from 0 to 5, mark whether you acted on an urge, and note the skills you used. The skills include DBT, grounding and inner-communication skills. You can turn rows off or add your own.
  - **Week at a glance.** A grid shows the week's ratings at once.
  - **Bring up next session.** Keep a list of things to talk about in therapy, and send them to your next therapy appointment in one tap. A homework list sits alongside it.
  - **Support.** High self-harm or suicidal urges show a link to your grounding & support plan.
- **Visit catch-up for headmates.** After an appointment, headmates who weren't fronting during it see a **Catch up on a visit** card in Health for two weeks. It shows medication changes, what to do now, what was discussed, tests, referrals and the next appointment. Each headmate taps **Got it** once they've read it. You can also open it from an appointment's **After visit** tab.

## [0.86.0] - 2026-12-20

### Added

- **Patterns across trackers.** Insights has a new section that compares your last 90 days of sleep, fronting, mood, health and dissociation. It shows what tended to happen together, for example "After nights under 6h, there were 4.2 switches on average, compared with 2.1 after longer nights". Each pattern shows how many days it is based on. These are things that happened together, not causes.
- **Log a past day from the calendar.** Tapping an empty day in the Sleep, Health or Dissociation calendar opens the log with that date already filled in.
- **A dashboard on every profile.** Each headmate's profile has a Dashboard section with their own calendars for fronting, mood, sleep, health and dissociation. Only views with data are shown. Private and locked entries stay hidden.
- **Grounding & support plans.** Make a plan for the whole system or for one headmate, with:
  - grounding steps to check off;
  - people to call or text in one tap;
  - what helps, reasons to keep going, and warning signs.

  If you haven't made a plan yet, a built-in 5-4-3-2-1 grounding exercise is shown instead. Open plans from the Dissociation page, from a profile's menu, or from the lock screen with the new **Grounding & support** button. Only plans you choose to show there appear on the lock screen, and they can't be edited from it.
- **Summary for a clinician.** Make a PDF to bring to a therapist or doctor from the Insights page (PDF button) or the Health menu.
  - **Choose what goes in.** Pick the dates, the headmates and the sections: sleep, fronting, mood, health symptoms, dissociation and patterns.
  - **What it contains.** Each section shows a calendar strip of logged days, key figures and tables.
  - **Privacy.** Names are replaced with "Headmate A, B…" unless you turn them on. Private dissociation entries are never included, and locked dissociation is left out.
  - **Saving.** Save the PDF or share it straight away.

## [0.85.0] - 2026-12-20

### Added

- **Calendars for Sleep, Health, Dissociation and Fronting statistics.** Each page has a new Calendar tab showing which days (or nights) have something logged.
  - **Month view.** Logged days are shaded and coloured, and today is outlined. Swipe or use the arrows to change month, or jump back with **Today**.
  - **Year view.** All twelve months at a glance. Tap a month to open it.
  - **Month summary.** Days logged, days missed, the current and longest streaks, plus figures for each page.
  - **Day details.** Tap any day to see what was logged, or log something for it.
- **Sleep:** each night shows how long you slept, coloured by whether you met your sleep goal. The summary shows average, longest and shortest nights, how often you met your goal, and average quality.
- **Health:** days are coloured by the strongest symptom. The summary counts check-ins and severe days and names your most common symptom. Tap a day to see its logs.
- **Dissociation:** days are coloured by the most intense entry. The summary shows entries, average intensity, time recorded and what was logged most.
- **Fronting statistics:** each day takes the colour of who fronted most, with dots for the top three and a switch count. Tap a day for each headmate's time and the day's fronting logs. This calendar covers all your history, whatever date range is chosen.

## [0.84.0] - 2026-12-18

### Added

- **Make your own flags in the Icon Creator.** Under "Flag on the Prism", tap **Make a flag** to build one stripe by stripe: pick any colours, reorder or remove stripes, and add a triangle on the left if you like. Your flags are saved for next time. You can edit or delete them later, and they also work with the Pride parade scene. A shared design code carries its flag with it.
- **Use your own picture as the icon.** The new "Your own picture" section lets you pick a photo or image, crop it, and use it as the whole icon. Turn on "Show the Prism on top" to keep the Prism, its flag and its decorations over your picture.

## [0.83.0] - 2026-12-14

### Added

- **Custom Field Studio.** Add images to custom fields for one alter or many at once, without changing how custom fields work. Pick alters, pick a field, drop images from a tray, and review a summary before anything is saved.
  - **Single, Multiple and Bulk modes.** Edit one alter, give several alters the same images, or match many images to many alters in one go.
  - **Image tray.** Import several images at once, crop them with Prism's usual cropper, and keep them handy while you switch between alters and fields.
  - **Gallery styles.** Show a field's images inline or as a grid, masonry, row, carousel, collage, stack, polaroids or thumbnails, with size, shape and alignment options.
  - **Shared images.** An image used by several alters is stored once.
  - **Templates, undo and redo.** Start from a template and step back through any change before saving.
  - **Open it from** the Headmates menu, a profile's menu (Quick edit custom fields), Custom Fields settings and Media settings.

### Changed

- **Medium mode is easier to see.** Cards, fields, buttons, borders and dividers now stand out more clearly against the page, and secondary text is brighter.

## [0.82.0] - 2026-12-13

### Fixed

- **Tabbed pages open at the top.** Switching tabs or views no longer leaves the page scrolled part-way down. This uses the same fix as Cycle, Fitness and Journal, and covers Cozy, Relationships, School, Bulletin, Locations, Mood, Statuses, Dissociation, Music, Work, Health, Achievements, Astrology, Polls, Prism Social, Games, Subsystems, Availability, Calendar, Automations, Media, Scrapbook and Chat.

### Changed

- **Drop-downs animate both ways, every time.** On the statistics page, alter entries now slide closed as smoothly as they open. Before, they vanished at once when closed. The same now applies to drop-downs in Journal, Health, Contacts, Notes, Nutrition, Relationships, custom fields and Appearance.
- **No more snapping.** A drop-down whose content fills in after it opens, like an alter's stats report, keeps sliding to its full size.

## [0.81.1] - 2026-12-13

### Fixed

- **Journal tabs really open at the top now.** Switching between Journal, Dreams, Prompts and Reflections, or opening a Journal page, no longer leaves the page scrolled part-way down. Journal now uses the same fix as Cycle and Fitness.

## [0.81.0] - 2026-12-13

### Fixed

- **Journal tabs no longer jump down the page.** Switching between Journal, Dreams, Prompts and Reflections, or opening a Journal page, now starts at the top every time.
- **Journal tabs animate again.** Each tab and page fades in when you switch, including to and from Dreams and on wide screens.

### Changed

- **Smoother motion across the app.** Sections that used to pop in now slide open and fade in, using the same motion as the rest of Prism:
  - **Drop-downs and expandable sections:** relationship cards and the map legend, cycle log and history days, the notes folder tree and toggle blocks, nutrition price and extras, health symptom details, astrology and habit "show more" lists, and error history details.
  - **Tabs inside pages:** chat collections, saved messages and looks, Yumeships editors, the notes side panel, background, sticker and pattern pickers, and the mood check-in emotion groups.
  - **Settings pages:** extra options now slide in when you turn a switch on, for example in Chat, Habits, Reminders, Sleep, Notifications, Terminology, Locations, Fronting stats, Voice, Mood, Dissociation, Smart notifications, Cycle and Nutrition settings, and the Icon Creator's advanced options.
  - **Search bars** in Polls, Work and Media now slide open.

Reduced motion still turns all of these off.

## [0.80.0] - 2026-12-13

### Changed

- **Bigger, more spaced-out Prism Lock Screen buttons.** The number keys on the lock screen are larger (up to 84 instead of 72) with more room between them, so they're easier to hit. On short phones the gaps tighten first, so the keys never get smaller than before.

## [0.79.0] - 2026-12-13

### Changed

- **Medium brightness keeps more colour.** Medium pages used to fade toward plain grey. Their surfaces now carry a soft tint of your accent colour, at the same brightness as before, so text stays just as readable.
- **Alter profile pages in Medium use the alter's own colour**, so each page's tint matches its alter.

### Added

- **Colour saturation slider for Medium.** In Settings → Appearance, choose Medium under Brightness to set how colourful it is, from greyer to more colour.
- **Per-alter saturation.** In the Profile Studio, set the page brightness to Medium to get the same slider for that alter's page. Until it is moved, the page follows the app's setting.

## [0.78.0] - 2026-12-12

### Added

- **Sleep session pages show everything logged about the night.** The page now shows each detail from the sleep details sheet:
  - time asleep and minutes to fall asleep
  - interruptions and their reasons
  - how rested you felt on waking, and comfort
  - where you slept, lighting, sound, room temperature and who you slept with
  - what happened before bed
  - dreams
  - who woke up
  - the night's notes

  An "Add sleep details" or "Edit sleep details" button opens the sheet from here.
- **How the night compares.** The night is compared with the 30 nights before it: time asleep, bedtime, wake time, quality, how long it took to fall asleep, and interruptions, each next to its usual value. It also shows progress towards your sleep goal, how much bedtimes vary from night to night, and sleep debt.
- **The day after.** Mood check-ins in the 18 hours after waking: average mood, energy, stress and feelings.

## [0.77.0] - 2026-12-12

### Added

- **Headmate profiles show mood and health stats.** Two new sections appear under the fronting stats on each profile:
  - **Mood (last 30 days):** average mood, number of check-ins, energy and stress, a 14-day mood chart, mood by time of day, mood while fronting, and what they felt most.
  - **Health (last 90 days):** how many health check-ins about them were shared with the system, when the last one was, what was noted most, and the three most recent check-ins with their severity. Private health entries are never shown.

## [0.76.0] - 2026-12-12

### Added

- **Fronting period page: stats for the group.** Below the list of who was out, you now see the last 90 days for those same headmates:
  - **Together:** how long all of them were out at once, how many times, the average and longest stretch, when they were last together, and what time of day they usually front together.
  - **Time:** each headmate's own time out, and for groups of three or more, the time each pair shared.
  - **Mood:** their average mood while together compared with other times, and what they felt most.
  - **Health:** health check-ins they shared with the system, how many were logged while together, and what was noted most. Private health entries are never counted.
- **Session page: that headmate's stats.** The last 30 days of fronting: total time, this week, number of sessions, average and longest session, their share of all front time, days fronted, and their current streak. Charts show the time of day and day of the week they front, who they front with (and how much time they spend out alone), and their mood: average mood, energy and stress, a 14-day mood chart, mood while fronting, and what they felt most.
- **Insights: a new look across all of Prism.** The Insights page now covers the last 30 days of everything you track:
  - **Numbers:** fronting time and changes, mood, sleep, habits, journal entries, notes, dreams, workouts, study, work, Cozy posts and scrapbook pages.
  - **Fronting:** who fronted most, how much of the time more than one headmate was out, and when fronting happens.
  - **Mood:** a 30-day mood chart, mood by day of the week and time of day, and what was felt most.
  - **How things connect:** mood on days with a workout, journal entry, habit, study session, drinks logged, work, a Cozy post or a dream, compared with other days. A link only shows when there are enough days on both sides.
  - **Body and routines:** habits, workouts, meals and drinks, sleep, and shared health check-ins.
  - **Money, school and work:** money in and out and the biggest spending category, study time, finished assignments, and hours worked.
- **Prism Wrapped: system stats.** New cards cover time fronted, the number of fronting changes, co-fronting, the longest stretch, the average per day, new headmates, the time of day and day of the week fronting changes happen, mood check-ins and feelings, and sleep. Headmates are never ranked.
- **Demo mode fills the newer pages too:** Notes (with folders, a notebook, pinned and archived notes), Finance (accounts, two months of spending, budgets, goals, bills and subscriptions), School (classes with schedules, assignments, grades, study sessions and attendance), Relationships, Health check-ins, and the Cozy lounge and garden. Everything in it is made up.

### Fixed

- **Changing the app icon no longer closes Prism or switches back to a holiday icon.** The new icon is applied once you leave Prism, because some launchers close an app when its icon changes. Automatic holiday icons are now applied once per holiday, so they no longer replace an icon you chose. Turning automatic holiday icons off brings your own icon back.
- **Update notifications and What's New work again.** Prism sends a notification when a new version is available. The in-app changelog had stopped at 0.43.1, so What's New never appeared after an update. It now lists every release, including this one.

## [0.75.0] - 2026-12-12

### Added

- **Icon Creator.** It's a new way to design your own Prism icons in the same style as the built-in ones. Open it from the App icons screen (brush button), from Appearance, or with "Customise in Icon Creator" on any icon.
  - **Easy mode:** start from any built-in icon (gallery, plurality, flags or seasonal), then choose a drawn scene and one of its five versions. Add decorations such as hats, crowns, stars, lights, rings and orbiting moons, pick the glass colour and glow, and lay any pride, disability or plurality flag over the Prism. "Surprise me" makes a random design.
  - **Advanced mode:** all 100+ decorations, split into "behind the Prism" and "on the Prism", with search. A layer list lets you reorder or remove them. You can also change the Prism's style (natural, clear glass, tinted, outline, solid black, pixel) and its size and position, and use patterned backgrounds with your own three colours. Other controls: hue, saturation and brightness for the whole background, "Shuffle details", a frame ring with colour and thickness, and a light beam in the flag's colours.
  - **Preview:** a live preview in every launcher shape on a pretend home screen, a guide showing the area every launcher keeps, and undo and redo.
  - **Saving and sharing:** save designs to My creations (up to 60) and export them as 1024 px PNGs. "Copy design code" and "Open a design code" let you share a design as text.
  - **Using a design:** a design you started from a built-in icon can be used as the real app icon until you change it. On the web, any design can become the tab icon. Android only lets apps use icons built into them as the launcher icon, so other custom designs are saved and exported instead.
  - The old Icon Studio is still available as "Photo and emoji studio".

## [0.74.0] - 2026-12-12

### Added

- **A Pride flags group of 34 app icons.** Each icon lays a flag over the Prism, so every stripe and symbol stays inside the visible part of the icon. Each one has a drawn scene behind it, decorated in the flag's colours: a parade street with bunting and confetti, fireworks over the city, a sunrise with little flags planted on the hills, a pastel sky with hearts, or a night sky with a ring of the flag's colours. Some show a beam of light going into the Prism and leaving as the flag's colours. The flags are:
  - **Rainbow and Pride variants:** Rainbow, Progress Pride, Intersex-Inclusive Progress, Philadelphia Pride.
  - **Gender:** Transgender, Non-binary, Genderqueer, Genderfluid, Agender, Bigender, Demigirl, Demiboy, Intersex.
  - **Sexuality and romance:** Lesbian, Gay Men, Bisexual, Pansexual, Polysexual, Omnisexual, Asexual, Graysexual, Demisexual, Aromantic, Demiromantic, Aroace, Abrosexual.
  - **Disability and neurodiversity:** Disability Pride, Neurodiversity, Autistic Pride.
  - **Plurality:** five community plural and system flags.

  Every one is a real app icon.

### Changed

- **The Pride Month seasonal icons are drawn scenes now.** They used to be flat stripes that the icon's rounded shape cut off at the edges. They now use the Rainbow, Progress Pride, Transgender, Intersex-Inclusive Progress and Non-binary flags on the Prism, with no colours cut off.

## [0.73.2] - 2026-12-12

### Changed

- **Lunar New Year, Seollal, Mid-Autumn and Chuseok each have their own icon scenes.** Before, they shared the same lantern scene.
  - **Lunar New Year:** red and gold, with lanterns, strings of firecrackers, gold coins at the base and a gold border along the bottom.
  - **Seollal:** a snowy morning over a hanok roof, with snowy mountains, a Korean shield kite and saekdong rainbow stripes. Some versions wrap the stripes around the Prism or hang a lucky silk pouch from it.
  - **Mid-Autumn Festival:** a full moon with the jade rabbit, swirling clouds, an osmanthus branch, a paper lantern and mooncakes around the Prism.
  - **Chuseok:** the autumn harvest scene, with saekdong stripes or a lucky pouch on the Prism.

## [0.73.1] - 2026-12-12

### Changed

- **Gift icons look like a wrapped present.** The ribbon on the Prism is now a flat satin band down the front edge and around the middle, with a shaded side, a two-loop bow and hanging tails. Before, it looked like a red letter or a cross.
- **Eid al-Fitr and Eid al-Adha have their own scenes.** Before, they used the same night scene as Ramadan. Eid al-Fitr now shows a festive carved arch with a string of lights, hanging paper stars, a patterned floor and the new moon outside. Eid al-Adha shows golden desert dunes with palm trees, a low sun (or the moon at night) and a small flock of sheep beside the Prism. Ramadan keeps the night sky with lanterns over the city.

## [0.73.0] - 2026-12-12

### Changed

- **Every app icon is redrawn around the Prism shape.** All gallery icons and all seasonal icons now show the Prism pyramid in the middle, with a hand-drawn background and decorations made for each theme. Christmas icons have a snowy night with pine trees, and the Prism wears string lights, baubles, a star, a snow cap or a gift ribbon. Halloween has a full moon, bats and a witch's hat or a glowing pumpkin face. The other holidays and seasons each get their own scenes and decorations too: lanterns, menorah and kinara candles, papel picado, cherry blossoms, carp streamers, fireworks and more.
- **Seasonal icons change Prism's real app icon.** Picking a seasonal icon, or letting Prism change it for a holiday, now switches the actual launcher icon, the same way the other icons do. Prism no longer adds a shortcut to your home screen. When the holiday ends, the icon you picked yourself comes back.
- **Custom icons from Icon Studio no longer add a home-screen shortcut on Android.** Android only lets an app use icons that are built into it, so your own designs are saved in Prism and can be exported as an image. If an older version of Prism added a shortcut, it is turned off the next time you change the icon, and you can remove it.
- Each holiday and season now has five seasonal icons.

### Added

- **20 new plurality icons:** Many Facets, Inner World, System Web, Front Room, Companions, Hall of Mirrors, Kaleidoscope, Patchwork, Nesting, Orbiting, Flock, Shared Journal, Inner Garden, Switching, Mist, Grounding, Bridges, Keyring, Tapestry and Lighthouse. Each one is a real app icon with its own scene around the Prism.

## [0.72.1] - 2026-12-12

### Fixed

- **Prism recovers by itself when the screen stops updating.** Sometimes Android stops asking Prism for new frames, and the screen sits still for several seconds even though the app is fine. Prism now notices after about a second and a half and asks the screen again, so the picture comes back right away.

### Changed

- **Freeze reports say more about what went wrong.** A "stopped drawing" report now shows whether Prism had drawn the frame and the graphics card didn't show it, or whether the screen had stopped asking for frames at all. It also shows which renderer was in use and how long each pause lasted. If the graphics card is the problem, the report suggests the Compatibility setting under Graphics & Performance, Hardware acceleration.

## [0.72.0] - 2026-12-12

### Changed

- **Profile Studio sections are plain text now.** On an alter's profile, everything added in Profile Studio (identity details such as age and birthday, About, Interests, Relationships, Fronting, Astrology, custom cards and the rest) shows as plain text under a coloured title. The boxes, borders and glows are gone. Lists of likes, tags and roles read as plain lists instead of chips.

### Performance

- **Alter profiles open and scroll faster.** Each Profile Studio section is now built only when it scrolls into view and updates on its own, so a profile with many sections, custom cards or pictures no longer builds everything at once.
- **Profile gallery pictures are loaded at thumbnail size** instead of full screen size, which saves memory and makes scrolling past them smoother.

### Fixed

- **Adding a tab in Navigation settings now works for every tab.** Tabs whose feature was switched off in Settings, Features still showed under "Available", but adding them did nothing. Adding one now turns its feature back on, so the tab appears in the bar or the More menu.

## [0.71.1] - 2026-12-12

### Changed

- **The Notes title bar now matches the rest of Prism.**
  - The title is centred and sits a little lower, with the note count under it.
  - Notes now scroll under a top bar that fades out, like other pages.
  - Sort moved into the layout and options button next to the + button, which leaves room for the title in the middle.

## [0.71.0] - 2026-12-12

### Added

- **Formatting in every chat.** Prism Social messages now show formatting the same way the main chat does. Strikethrough (`~~like this~~`) and bulleted or numbered lists now work too. Formatting is typed straight into the message box; nothing extra sits on top of it.
- **A formatting guide in chat settings.** Under Settings, Chat, Messages & data, "Formatting guide" lists every format, what to type and how the message will look.

### Changed

- **A calmer Notes page.**
  - The header shows the page name and how many notes you have, next to buttons for notebooks, sort, layout and options, and a round + button for a new note. Press and hold the + to choose another kind of note. It replaces the floating button.
  - The search bar is rounded, with a filter button beside it.
  - The pills are now All, Pinned, Folders and Tags by default. You can still add more from "Customize categories".
  - Pinned notes are listed as full-width cards with an accent stripe. Tap "2 notes" to fold the section away or open it again.
  - Every note is a card showing:
    - an icon, the title and one line of preview;
    - the date, the first tag, checklist progress, attachments and the author;
    - a ⋮ menu and a star you can tap to favourite it.

    On tablets and computers, cards sit side by side.
  - The moon and clouds by the heading are gone, along with their setting.
  - New installs start with this list layout. If you'd picked a layout before, you keep it.
- **A cleaner note editor on phones.**
  - The top of a note now shows only the back button, the save status and the ⋮ menu. Reading view, distraction-free mode, "Writing as", page appearance and the outline are in that menu.
  - The rows of type, notebook, author and tag chips under the title are gone. Change these from the ⋮ menu instead.
  - The title and text are no longer boxed in outlines. They sit right on the page, lined up with each other.
  - Drag handles only show next to the line you're editing.
  - The formatting bar appears once you start writing.
- **Notes and Nourish animate.**
  - Notes fade in one after another when the page opens, and again when you switch category, sort or layout. Scrolling back to a note doesn't replay it.
  - Nourish's Today cards fade in one after another, and other Nourish tabs fade in when you open them.
  - These animations stay off with reduced motion.

## [0.70.0] - 2026-12-12

### Added

- **A redesigned Notes home.**
  - A new header shows how many notes you have and how many are pinned, with buttons for layout and more options.
  - The search bar now has its own filter button. Search also looks through author names and checklist items.
  - **Category pills** let you jump between All, Pinned, Shared, Tags and Folders. You can choose which pills appear and in what order, from Favorites, Checklists, Headmates, Archived, Recently edited, Notebooks, Templates, Quick notes and Attachments.
  - **Pinned notes** sit in their own row at the top. You can scroll it sideways, reorder it, collapse it or open them all with "View all". The row hides itself when nothing is pinned.
  - **Recent notes** show in a two-column masonry grid with cards of different heights. Tablets and desktops get more columns, sized to the space the list actually has.
  - **The new-note button** is a rounded square above the navigation bar. Tap it to make a note, or press and hold it to pick what kind of note to make.
- **Note cards show more at a glance.**
  - Checklist cards show the items with tick circles, a progress bar and a count such as "1/3". Ticking an item saves straight away. The cards stay where they are for a few seconds so they don't jump while you're ticking.
  - Cards with pictures show the picture or a small collage. Audio shows a waveform with a play button, and links and documents get their own rows.
  - Each card shows the date, tags, author and attachment icons. You can turn each of these off.
- **Card backgrounds.** There are 114 painted backgrounds in 16 styles, such as celestial, cozy, nature, cottagecore, gothic, cyberpunk, pixel and seasonal. You can also use your own picture, cropped with Prism's cropper. For any note, or several at once, you can change the background colour, opacity, overlay, text, border, corners and accent colour. Backgrounds can follow your theme colours, and their illustrations can be turned off for one note or for all notes.
- **More layouts:** Masonry (the new default), Compact masonry, Uniform grid, Detailed list, Compact list, Notebook collection, Sticky-note board and Timeline. The layout menu also sets columns, spacing, padding, corner size, preview length and title size, and which details cards show. Layouts you had already picked are kept.
- **More ways to sort:** oldest first, Z to A, by author and by note type.
- **Note menu additions:** Open and Customize appearance. When several notes are selected, you can change all their appearances at once.
- **Notes settings** are now grouped into Appearance, Organization, Editing, Privacy and Data. New options include:
  - the default layout, category, notebook, template, paper, font and card background;
  - spell check, and a word count in the editor;
  - whether reminder notifications show the note's text.

### Changed

- **More of the app animates.** Some sections used to switch instantly when you changed a filter, range or view. They now fade in like the rest of Prism. This covers:
  - Nourish: switching days on Today, and filtering meals, insights, the pantry, the food library and recipes;
  - Music tabs, Achievements, the Friends list, habit statistics and a finance account's balance range;
  - the work schedule, poll statistics, the Living looks gallery and the fronting statistics calendar.

  These fades stay off when reduced motion is on.
- **Notes redraw less.** Ticking a checklist or editing one note now redraws only that note's card, not the whole list. Cards that haven't changed are reused, and painted backgrounds are drawn once and cached.

## [0.69.0] - 2026-12-11

### Changed

- **Prism is faster and smoother.** This update is about speed: it opens sooner, responds faster and stutters less. Nothing about how features work has changed.
  - **Saving no longer slows the app down.** Before, every save, such as a mood, a note, a habit tick or each item a sync brought in, made Prism re-read and re-sort all of your records about 150 times over. Now records that haven't changed are reused, records are grouped once, and each screen only updates when its own data changes. This was the biggest cause of lag after saving and while syncing.
  - **Home is lighter.**
    - Its sections are built as you scroll to them instead of all at once.
    - It no longer rebuilds for settings changes, sync progress or saves it doesn't show.
    - The timeline only watches the kinds of entries it actually displays.
    - The clock ticks once a minute, on the minute.
  - **The app frame and navigation bar** no longer redraw on every sync tick, only when the sync warning badge changes.
  - **Smoother tab switching.** The fade between tabs is shorter. While it runs, the whole page and the blurred navigation bar have to be drawn off-screen, so less fade means fewer dropped frames. The slide animation is unchanged.
  - **Automatic graphics quality** now changes in a few clear steps instead of 20 tiny ones. Each step redrew every blurred panel and decoration.
  - **Seasonal decorations** that move with scrolling now redraw only themselves while you scroll.
  - **Fonts:** previewing fonts in the font browser no longer rebuilds the whole app. Only loading a font you're actually using does.
  - **Faster launch.**
    - A one-time security clean-up no longer runs on every start.
    - Three start-up safety checks now run at the same time instead of one after another.
    - The ongoing fronting notification, Prism Social alerts and home-screen widgets start updating about 2.5 seconds after launch, so they don't hold up the first screen.
  - **Less background work.**
    - Achievements wait for saves to settle before recounting. Before, they re-ran large queries for each of the hundreds of rows a sync can apply.
    - The habits badge no longer scans every habit completion you've ever logged.
  - **Images** such as profile headers, blog banners, bio images, intro-card avatars and the custom app icon are decoded at the size they're shown, not the photo's full size. This uses less memory and makes scrolling smoother.

## [0.68.0] - 2026-12-11

### Changed

- **Notes has been rebuilt as a notebook workspace.** All your existing notes, folders, notebooks, tags, pins, reminders and versions carry over unchanged. It follows your theme and headmate accent colours.
  - **Layout.** On a computer or wide tablet there are three panes: sidebar, note list and editor. Each scrolls on its own. Drag the edges to resize the sidebar and list, or hide them (Ctrl+\\). Smaller tablets show the sidebar on demand. Phones go sidebar → list → note.
  - **Sidebar.** Twelve built-in collections: All Notes, Quick Notes, Recently Edited, Pinned, Favorites, Shared, My Notes, Checklists, Attachments, Archived, Recently Deleted and Templates. Hide, rename, re-icon or reorder them in Customize sidebar. Below them are collapsible Notebooks, Headmates, Smart collections and Tags sections.
  - **New Note** offers 21 note types, from Checklist and Class notes to Character profile, Recipe, System announcement and Freeform canvas. You can convert a note between types later. Prism asks before turning lines into checklist items, and saves a version first.
  - **Notebooks** can hold nested folders. They can have a colour, a cover (using the image cropper), an icon, a description, member headmates, a group, a collaborative mode and a default template. You can also reorder, duplicate, merge, archive, export or import into them. Deleting a notebook or folder never deletes its notes.

### Added

- **Block editor.** Type `/` for blocks:
  - Headings 1–6, bulleted, numbered and nested lists, and checklists.
  - Quotes, callouts, dividers, tables, code with syntax highlighting, collapsible sections and maths.
  - Images, video, audio, files and sketches.
  - Date, time, links, `[[note links]]`, @mentions, emoji, links to other Prism records, templates and a table of contents.

  The toolbar has bold, italic, underline, strikethrough, highlight, inline code, superscript and subscript, text colour, size, alignment, indent, and undo/redo. Each block's menu lets you drag, duplicate, move up or down, turn it into another block, or copy or move it to another note. Checklist items can have a due date, an assignee and a description.
- **View modes and appearance.** View modes: standard, wide, compact, distraction-free, fullscreen, reading and split. Each note can have its own paper (plain, lined, dotted, graph or grid), tone, texture, accent, font and size, line and paragraph spacing, margins, width, heading style, cover, background image, icon and card colour.
- **Seven list layouts:** List, Notebook, Grid, Masonry, Timeline, Board (drag a note to another notebook) and Minimal. **Six sorts:** modified, created, title, author, type and manual (drag to reorder). Both are remembered for each place.
- **Search and filters.** Search covers titles, text, tags, notebooks and folders. Filters can be combined: type, headmate (including unassigned or shared with the system), tags, notebooks, pinned, favourites, checklists, attachments, reminders, hidden notes, edited within a period, and a created date range. Save any search as a **smart collection**.
- **Templates.** 60 built-in templates in 6 categories. You can preview them, edit them before using them, save any note as a template, and group your own templates into collections.
- **Headmates.**
  - Each note records its author, co-authors, last editor and every contributor.
  - "Writing as" suggests whoever is fronting, but Prism never changes an author on its own. You can turn the suggestion off.
  - Collaborative notes can show who wrote each block.
  - **Hide from previews** keeps a note's text out of list previews, Home widgets, Home activity and notifications. This only controls where the note appears. It is not encryption, and the app says so where you turn it on.
- **Links.** The side panel shows an outline, backlinks, outgoing links, related notes, an optional relationship map, links to other Prism records (School, Calendar, Journal and more), note info and version history.
- **Tags.** Tags can have colours and categories. You can rename a tag, which also merges it if the new name already exists, or remove it everywhere.
- **Quick capture** (lightning button): a thought, checklist, photo, voice recording, link or handwriting, saved straight to Quick Notes. Handwriting is saved as a drawing. Prism doesn't claim to convert it to text.
- **Sketches** use pen pressure only when the device really reports it.
- **Reminders** are only set when you press Save. Prism never creates one on its own.
- **Data safety.**
  - Autosave shows its status as it works, with an adjustable delay.
  - Unsaved text is kept as a draft on the device and offered back if the app closes. Versions are saved as you go.
  - If a note changes on another device while you're typing, nothing is overwritten. You choose keep mine, use the other, or keep both.
  - Recently Deleted keeps notes for a time you choose (or until you empty it).
  - Storage & clean-up finds duplicates and trims old versions.
  - Bulk actions on a selection: pin, favourite, tag, move, set author, archive, export, delete or restore.
- **Import and export.** Import TXT, Markdown, HTML, Word (.docx) and Prism notes backups. Export one note or many as Markdown, text, HTML, PDF or a Prism backup (notebooks, folders, tags, smart collections and templates included). You can also share a note into a chat.
- **Keyboard and accessibility.** Shortcuts: Ctrl+Alt+N for a new note, Ctrl+Shift+N for quick capture, Ctrl+Shift+F for search, Ctrl+\\ to hide panes. Lists are virtualised. Save status is announced to screen readers. Animations respect reduced motion.

## [0.67.0] - 2026-12-11

### Added

- **Import WhatsApp sticker packs.** In Emojis & stickers (⋮ → Import WhatsApp stickers) or the Stickers tab of the chat emoji picker, choose:
  - `.wastickers` files from sticker-maker apps;
  - `.zip` files, including WhatsApp's own pack layout with `contents.json`, or a zip of several `.wastickers`;
  - loose `.webp` sticker files, for example from WhatsApp's "WhatsApp Stickers" folder.

  Each pack becomes a Prism sticker pack, with its name, author, tray icon and the emoji tagged on each sticker (you can search stickers by those emoji). Animated stickers stay animated, and transparency is kept.
- **Stickers and emoji in online chat.** The online chat composer has a new emoji & stickers button. Emoji go into your message. A sticker is sent right away, as an image, so the other system sees it too even if they don't have the pack.

### Changed

- **No more bubbles around images, emoji and stickers in chat**, in system chat and online chat. Messages that are only images or GIFs, only emoji (up to six) or a sticker now sit directly on the chat background, with the name and time still shown. Text messages keep their bubbles.

## [0.66.0] - 2026-12-11

### Added

- **Your account now syncs your devices.** Sign in to the same Prism account on your phone, tablet, computer or the website and they all show the same data: headmates, fronting, chats, journal, polls, habits, notes, trackers, settings and the rest. Changes upload a few seconds after you make them, and other devices pick them up within about 30 seconds while Prism is open (and right away when you come back to the app).
  - It's on by default after you sign in. You can turn it off per device in Settings → Account & backup → Sync.
  - The first time a device syncs, its existing data is merged with the account. Where both have the same item, the account's copy is kept. A backup of the device is saved to the account first.
  - End-to-end encrypted: everything is locked with your recovery key before it leaves the device. The server only stores and orders data it can't read. A device needs the recovery key to sync (signing in with your password unlocks it, as it does for backups).
  - If two devices change the same item, whichever change reaches the server last is kept.
  - Works alongside Prism Sync pairing, and it also works on the website, where pairing doesn't.
  - Photos and files saved outside Prism's database stay on the device that added them.
- **Server 0.3.0:** new sync endpoints. Each account gets an encrypted change log with snapshots, so it can be trimmed and new devices start quickly. Self-hosted servers need to be updated for sync to work.

## [0.65.1] - 2026-12-11

### Fixed

- **The app no longer freezes when opening certain screens.** Any screen opened from a menu inside the main app could lock up Prism, on the app and the website. This included Emojis & stickers, Media & storage, Select and New smart album in the Media library menu. The cause was an endless loop when Prism looked up the page's background. The lookup now only uses the router for real router pages.
- **Website: no more grey box during setup.** On the website, the "pair an existing device" path could fail on the recovery-phrase and Face ID / fingerprint steps, because they asked which phone platform they were on. Those checks are now skipped on the web.
- **Journal:** switching tabs, layouts, prompt views, reflection filters and the dream favourites toggle now animates smoothly. The compact entry strip is a little taller.
- **Animations on newer pages:** tab and view switches now fade and slide in Mood, Locations, Emoji Studio, Groups, School, Relationships, Dissociation, Health appointments, Chat Studio, chat expressions, Companions, Polls, Media library, Notes, Scrapbook covers and Decoration Studio. The top bar fades and collapses properly on the Journal page. All of this is off when reduced motion is on.
- Nourish and Fronting Statistics now use Prism's own buttons, chips, menus, dialogs and expandable sections everywhere.

### Changed

- **Headmates: the quick front button toggles.** Tap + to put a headmate in front. While they're fronting, the button turns into −, and tapping it takes them out of front. Headmates set to always front keep only the fronting badge.

## [0.65.0] - 2026-12-11

### Added

- **Fronting Statistics is now a fronting history explorer.** Range chips (7d, 30d, 90d, 1y, All, Custom) and seven tabs:
  - **Overview:** 16 system statistics, each compared with the previous period. They include total recorded front time, sessions, switches, average/median/longest/shortest session, switches per day, unique fronters, unrecorded time, co-fronting and solo time, combined headmate-hours, the day with the most switches, the longest unchanged front and logging coverage. Also: a coverage bar (solo, co-front, sleep, unrecorded), front time by headmate, insights, a switching heatmap and optional context from other features.
  - **Headmates:** the expandable list you know, now with full individual reports. A report covers first and most recent front, days fronted, time between sessions, a session-length distribution, weekday and time-of-day patterns, time per status, status history, monthly history, the most common co-fronter and who usually fronts before and after. Groups and subsystems are also shown.
  - **Switches:** frequency, interval, morning/afternoon/evening/night counts, rapid transitions (window you can change), status and group transitions, switch notes, recent switches, and a transition diagram you can filter by group, with an optional "Unrecorded" node.
  - **Patterns:** an interactive weekday × hour heatmap of switches, front duration, co-fronting, one headmate or one status. Tap any cell to see its logs.
  - **Co-fronting:** an overlap matrix, top combinations, status combinations, co-conscious time, solo vs shared over time and co-fronting by time of day.
  - **Compare:** any two periods side by side, with quick presets for last month, last semester and last year.
  - **History:** a timeline in headmate colours with day, week, month and year views. It has zoom (buttons or pinch) and scrolling, and you can tap a block to open and edit its session. Monthly trends cover duration, sessions, session length, co-fronting and status distribution.
- **Settings** cover:
  - Filters: include or exclude headmates, group or subsystem, statuses, ongoing sessions, archived headmates. Filter presets can be saved.
  - Display: units (minutes, hours, days, %), the base for percentages, chart colours, bar or line trends, sort order and the rapid-switch window.
  - Layout: overview sections can be reordered or hidden, and so can individual statistics.
  - Insights: on or off, by category, how many, and a minimum amount of data.
  - Across Prism: choose which other features add context.
- **Export:** CSV (one row per session), JSON, or a PDF report with the sections you choose. Each chart can also be shared as an image.

### Accuracy

- Elapsed time, combined headmate-hours and individual time are kept separate, and every percentage names its base. Missing logs are shown as unrecorded, never as inactivity. Status changes are not counted as switches. Ongoing sessions count up to now. Edits show up straight away.
- Insights only describe recorded data. They never treat frequent switching, long sessions or absence as a sign of anything. Cross-feature context is shown side by side and never implies cause.

## [0.64.1] - 2026-12-11

### Changed

- **Nourish Today is now a dashboard.** New cards: a greeting, an overview ring with progress bars, a week strip, the water glass with +250 ml, +500 ml and Custom buttons, a meal timeline (Breakfast, Lunch, Dinner, Snacks) with add buttons, a nutrition donut, quick-log tiles, goals, and an insights bar chart for this week or the last 4 weeks. On wide screens the cards sit two per row. Colours follow the theme accent. You can still reorder and hide every card.
- **Goals and reference ranges** are optional and can be edited from the Goals card, the Today customise sheet, or Nourish settings. The defaults are gentle: drink water (only if you set a water reference), enjoy something, and eat 3 different foods. There are no streaks. The week strip shows "days logged" instead. Gentle mode hides nutrient goals, reference ranges and the nutrition donut.
- Values that were never logged are left out, not counted as zero, in the donut, overview and insights.

## [0.64.0] - 2026-12-11

### Added

- **Nourish, rebuilt.** Ten tabs (Today, Meals, Drinks, Restaurants, Food Library, Recipes, Meal Planner, Pantry, Shopping and Insights) that you can reorder and hide. A headmate filter is shared by the tabs that show logs, and it can start on the current fronter.
  - **Today** is a diary for one day. It has a date strip and a quick-action toolbar you can customise, plus hydration, the food diary, planned meals, "log again", favourites, recent orders, food spending, reminders and the food journal. You can reorder and hide every section. The diary has five layouts: daily timeline, meal diary (expandable meal sections), compact list, photo journal and personalised overview.
  - **Logging** can start from scratch, the library, recents, favourites, quick text ("burrito for lunch at 1pm $12.49"), a barcode, a photo, a restaurant or a recipe, or by copying a past meal. Forms decide which optional fields show. Built-in forms are Quick, Standard, Sensory, Eating out and Everything. You can also make your own forms and fields.
  - **Food Library:** 276 starter foods from many cuisines, plus your own foods. You can make nested collections with banners, and duplicate, edit, archive, import and export templates. Open Food Facts search is optional and off by default.
  - **Drinks:** 63 starter drinks, your own drinks, and a library of your cups and bottles. Drinks can record ice, milk, flavour, caffeine and brand. Hydration history uses plain bars; a daily amount, if you set one, is only a reference line.
  - **Restaurants:** a directory of 68 chains by name only. Prism does not make up menus, prices or nutrition. Menu items you add are labelled official, estimated, outdated or your own. Each restaurant has a profile page. The order builder handles several items with quantities, sizes, changes and who each item is for. You can save an order or set a usual order for each headmate.
  - **Recipes** can be imported from a link (recipe data on the page) or typed in. They have scaling, step timers, cost, pantry checks, "add missing to shopping" and "log it".
  - **Meal Planner** has day, week and month views, an idea board and a recipe schedule. Plans can repeat weekly. You can skip one without it counting against you, move it, turn it into a log, shop for the week or share the week as text.
  - **Pantry** has storage places, expiry and low-stock reminders (both optional) and a barcode scanner. Pantry items can be used up when you log a recipe, but only if you turn that on.
  - **Shopping** has several lists and templates. Completing a trip moves the items into the pantry and records one grocery expense. Eating them later is never charged again.
  - **Insights** only describe what you logged: most logged, enjoyed most, first tries, variety by week, cuisines, meal times, drinks and food spending. Nutrition totals add only the values you entered, as "x of y logs include this". Nothing unknown is shown as zero.
  - **Headmate food profiles** hold likes, dislikes, comfort foods, sensory notes and usual orders. Body-wide allergies and medical diets are stored separately in settings.
  - **Gentle mode** has no calorie targets, weight goals, streaks or food judgements. It can hide nutrition entirely.
- **Nourish and Finances share one ledger.** A priced meal, drink, order or grocery trip creates one real expense in Prism's Finances that keeps a permanent link to the log. The account balance updates (for example, $150.00 − $12.49 = $137.51), and credit card purchases increase what is owed.
  - **Who paid:** you, someone else, shared (only your share is recorded), a gift, already recorded in Finances (link to that transaction), or don't record.
  - **Editing** a log updates the same expense. **Deleting** a log asks whether to keep or remove the expense; deleting the expense in Finances keeps the meal.
  - **Duplicates:** matching transactions in Finances are offered for linking, so nothing is entered twice. Refunds and reimbursements are recorded, and original dates are kept.
  - **Interruptions:** if the app stops halfway through saving, Nourish finishes the link the next time it opens, without creating a second expense.
  - **Settings:** ask, record automatically or never; default account and categories; remember the last account; tax, tip and delivery; and whether groceries, drinks and homemade meals are recorded.
  - Nothing here moves real money.

### Changed

- The Home hydration card now shows today's meals and drinks with quick drink buttons.

## [0.63.2] - 2026-12-11

### Fixed

- **Cycle and Fitness no longer jump down when you switch tabs.** Switching tabs scrolled the page down, hiding the tab row under the top bar. A tab switch now returns to the very top.

## [0.63.1] - 2026-12-11

### Fixed

- **Cycle and Fitness top bar fades again.** Both pages scrolled their content separately from the page, so nothing passed under the top bar and it looked like a solid strip. Content now scrolls under the bar and fades out as it does on other pages.
- **Cycle and Fitness animate like the rest of the app.** Switching tabs fades and slides the new content in. Cycle's Month/Week/Year views and Fitness Health's 7/30/90-day ranges animate too. Reduced motion still turns this off.
- **Health's "How are you feeling today?" card follows the accent.** Its background is now an accent wash and its drawings use the accent. When an alter's accent is applied, tinted cards and banners across the app now take that colour too, not just buttons.

## [0.63.0] - 2026-12-11

### Added

- **Cycle, rebuilt.** One screen with five tabs: Overview, Calendar, Insights, History and Settings. The separate Insights page is gone; old links open the Insights tab.
  - **Calendar:** month, week and year views, swipe between months, Today and Go to date. Recorded days are filled; estimates are dashed outlines. Day markers (period, spotting, fertile window, ovulation estimate, symptoms, mood, medication, appointments, notes, events) can each be turned off, and the legend only lists the ones that are on.
  - **Insights** come only from what you logged, with counts: cycle length and regularity, period length, symptom frequency, a symptom compared across cycles, symptoms and patterns by phase (sleep, mood, energy, stress and imported active minutes), and what changed between your last two cycles. Ranges include a custom one. Insights never claim a cause.
  - **History:** cycles in pages, filter by headmate (or unattributed), expand a cycle to see its days and most-logged symptoms, compare two cycles, correct dates, and export a cycle or everything as CSV or JSON.
  - **Estimates** are shown as a date range with a confidence level and the reasons behind it. They can be turned off, and Prism says plainly that they are not contraception.
  - **Reminders:** upcoming estimate, daily log, start and end, medication, care and custom. Wording is discreet by default and never mentions periods or cycles on the lock screen. Estimate reminders stop when estimates are off.
  - **Settings:** your own words for "period" and "cycle", phase names and colours, custom phase layout, week start, default view, logging categories, temperature unit, hidden and custom symptoms, section order, per-headmate notes and privacy, discreet mode, an optional lock, and data controls.
- **Fitness, rebuilt.** Seven tabs: Overview, Workouts, Activity, Health, Recovery, Goals and History. Devices & apps opens from the watch icon in the header.
  - **Workouts:** start a workout from scratch or from a saved routine. Pause and resume, tick off sets, add exercises on the fly, and use the rest or interval timer. Finishing asks how hard it felt (optional, 1–10). Routines hold exercises, sets, reps, weight, rest time and optional planned days. Missing a planned day changes nothing.
  - **Activity:** one day at a time, with totals and where each came from, steps by hour (read live from Health Connect or Apple Health when connected), and a timeline of workouts and sleep. You can add your own activity categories.
  - **Health:** charts for steps, distance, active minutes, floors, heart rate, resting heart rate, HRV, blood oxygen, breathing rate, skin temperature, sleep and sleep stages, and active energy, over 7, 30 or 90 days. Each chart shows its unit, how many days have a value, and the source. A metric with no data says why: not available on this platform, not turned on, permission refused, or nothing recorded. Prism does not interpret any of it medically.
  - **Recovery:** your recent values next to your own averages, workout minutes compared with your previous weeks, and days without a workout. There is no readiness or recovery score. The optional gentle notes can be turned off.
  - **Goals** are flexible and never punitive. They can be per day, week or month, and now include steps and active minutes. Calorie goals are no longer offered; existing ones still work.
  - **History** can be filtered by date range, activity, headmate or shared body, manual or imported, and source. It loads in pages and can be exported as CSV or JSON.
  - **Overview:** a running workout, today's numbers with their sources, this week, and goals. The week-streak tile is replaced by "active weeks out of 8", which never resets.
- **Wearables.** Health Connect and Apple Health now provide resting heart rate, HRV, blood oxygen, breathing rate, skin temperature, floors and sleep stages. These are opt-in, so existing setups don't change until you turn them on.
  - **Devices & apps** shows each source app and the devices it reported, its manufacturer when known, which metrics it sent, and when it was last seen. Every source is labelled "via Health Connect" or "via Apple Health".
  - You can set source priority, sync now, turn automatic sync and sync-on-open on or off, see sync history with errors and retry, read troubleshooting tips, and remove the workouts imported from one source.
  - When two apps report the same metric for the same day, Prism uses one of them by your priority order and never adds them together. Disconnecting is separate from deleting imported data.
- **Imported data belongs to the shared body by default.** An optional setting lets History assign imported workouts to whoever was fronting when each was recorded. It uses the recorded time, never the sync time, and asks before changing anything.
- **Home cards:** a new opt-in "Fitness this week" card (or the running workout), and a rebuilt Cycle card that uses the new estimates. The Cycle card is discreet by default, shows nothing while Cycle is locked, and uses theme colours.

### Changed

- Sleep uses theme colours throughout, and Work charts stay inside their cards on narrow screens.
- The Cycle and Fitness screens no longer use hardcoded colours.

### Known limitations

- Background sync while Prism is closed isn't available (the background task runner is disabled in this build). Prism syncs about a minute after it opens and every 30 minutes while it stays open.
- Prism reads Health Connect and Apple Health only; it never connects to a device directly. Device battery isn't shared by either platform, so it can't be shown.
- Elevation isn't offered by the health plugin, so it isn't imported. Health Connect reports skin temperature as a change from your baseline. HRV is RMSSD on Android and SDNN on iOS.
- Steps by hour are read live, so they only appear while connected with step access.

## [0.62.0] - 2026-12-09

### Added

- **Journal & Dream Journal overhaul.** The Journal now has four tabs: Journal, Dreams, Prompts and Reflections. On wide screens a sidebar lists every page; on phones the menu button opens them.
  - **Journal home:** a customizable banner, Quick Write (title, mood, photo and voice optional; drafts save as you type), 12 quick actions you can reorder, hide or make compact, unfinished drafts, On This Day, a collapsible overview, and your entries grouped by month.
  - **Pages:** All Entries, Calendar, Collections (nested; an entry can be in several), Drafts, Favorites, Archived, Insights, Templates, Recently Deleted, Import / Export and Settings.
  - **Entries:** 10 layouts and 8 sorts. Search supports "exact phrases" and -excluded words. Filters cover headmates, types, tags, collections, mood, dates, favorites, media and private, and you can save filters. Headmate pills include "Everyone" and "Anonymous". Long-press to select several entries for bulk actions.
  - **Editor:**
    - Rich text: headings, sizes, colours, fonts, highlight, underline, checklists, tables, collapsible sections, spoilers and alignment.
    - Photos, video, voice, drawings and stickers placed inline.
    - Undo and redo, a preview and a distraction-free mode.
    - 30 entry types plus your own, and 55 templates you can edit, duplicate, reorder, hide, import and share.
    - Optional details you can hide in settings.
    - Version history with restore.
  - **Banner studio:** 33 presets plus your own colours, gradient, image (position, opacity, darkening), text colour, font, alignment, stickers, height, corners and border. Banners can be system-wide or for one headmate.
  - **Dreams:**
    - A night-time look, with a low-brightness mode you can turn on yourself or have come on automatically at night.
    - 10 quick actions, including a quick log, fragments, voice and a dream guide.
    - Pages: Diary, Calendar, Patterns, Recurring, Symbols, People, Places, Themes, Collections, Dream Atlas and Prompts.
  - **Dream editor:**
    - Wake time and a link to a logged sleep session, with naps supported.
    - Recall level, authors, and headmates who appeared.
    - 21 classifications plus your own.
    - 13 characteristics on a scale you choose (1–3 up to 1–10) and can rename.
    - Nine senses, and emotions before, during, after and later.
    - A scene builder with reordering and an "order is uncertain" option.
    - Symbols, dream people, dream places, recurring dreams, themes, private notes on meaning, and an optional content warning for nightmares.
  - **Dream libraries:** symbol, people and place directories that show counts, first and latest appearance, and what often appears together. Dream people never become headmates, and dream places are separate from real Locations. Connections between dreams are only suggested; nothing is linked unless you approve.
  - **Prompts:** 216 prompts in 18 categories, with a daily prompt, random, search, saved, recent, your own prompts, depth levels and hidden categories. You never have to answer one.
  - **Reflections:** daily, weekly, monthly, yearly, entry, dream, milestone and shared reflections. A reflection can link to several entries without changing them, and you can turn off resurfacing for any item.
  - **Settings:** look and layout, writing, dreams, prompts, privacy and data. Most can be set for the whole system or for the current fronter.
  - **Privacy:** an optional unlock (PIN or biometrics), hidden previews and private entries. The unlock does not encrypt entries. Nothing is ever published automatically.
  - **Data:** drafts, version history, duplicate, archive, Recently Deleted (kept 7–365 days), and export as TXT, Markdown, JSON, HTML, PDF or a Prism file. Prism files can be imported again without creating duplicates.
  - **Mood:** link an entry to a nearby mood check-in, or create one from the entry's mood. An entry can't be linked to a second check-in.

### Changed

- Existing journal entries and dreams open in the new screens unchanged. Older dream types, emotions, lucidity, symbols and reflections are read into the new fields.
- Journal stats no longer count drafts, archived entries or deleted entries.

### Fixed

- **Media › Emojis & stickers froze and closed Prism.** The studio built every emoji and sticker at once and played all animated ones together, which could run the phone out of memory with a large pack. It now builds only what's on screen and keeps previews still; open one to see it animate.
- Plain-text exports now mark where a photo or other media was, instead of dropping it silently.
- The headmate media button now follows your display-name preference.

## [0.61.2] - 2026-12-09

### Fixed

- **Dissociation: setting start and end times.** Tapping "Started" or "Ended" opened the date picker below the bottom of the screen, so the screen just dimmed. The picker now appears on screen, and this also fixes any other screen that had the same problem. An end before the start, or a corrected start in the future, now shows a message instead of being saved.
- **Chat freezes and crashes:**
  - Chat's popups (message long-press, attachment menu, who's-speaking picker) no longer use live blur on Android. Redoing the blur on every frame of the opening animation, often while the keyboard was also opening, could stall the screen.
  - The @-mention list no longer uses live blur; its background was already nearly opaque.
  - "Remind me → Pick date & time…" crashed when the message already had a reminder that had passed.
  - The remaining stock date and time pickers in chat (event cards, countdowns, search filters) now use Prism's pickers.
  - Photo previews in the message composer and the full-screen image viewer now load a smaller copy instead of the full-size photo, which could run the phone out of memory and close the app.

## [0.61.1] - 2026-12-09

### Fixed

- **Freeze when opening sheets on Android:** fixes the freeze in your report, where the screen stopped drawing while a sheet opened on the Work page. The nav bar no longer runs its live blur while a sheet or dialog covers it.
- **Reminders:** a change made while Work or Dissociation reminders were being rescheduled was skipped. It is now picked up straight after.

## [0.61.0] - 2026-12-08

### Added

- **Dissociation Tracker**, an optional feature that is off by default. Turn it on in Settings > Features. Its tabs are Overview, Log Experience, Timeline, Insights, Grounding and Settings.
- **Overview:** check-in and quick log, an ongoing-experience timer, a seven-day view, recent entries, grounding shortcuts, a collapsible patterns summary and a personal note. You can reorder, resize, hide and restore these sections.
- **Logging:**
  - Modes: Quick (only the experience is needed), Detailed, Earlier (with approximate or unknown times) and an ongoing timer. The timer can pause and resume, take updates, correct its start and save with no end. It never ends on its own.
  - Closing without saving keeps what you entered as a draft.
- **Descriptors and intensity:**
  - Built-in descriptors, plus unlimited custom descriptors with icon, color, emoji, category, favourite and notes.
  - Intensity scales of 3, 5 or 10 points, labels, emoji, color, custom or none. Intensity is kept separate from nine optional measures, which are never combined into a score.
- **Context and who:** 17 context categories plus custom tags. "Occurred alongside" is kept separate from "I believe contributed". Headmate attribution is optional and never changes fronting.
- **Log Builder:** templates with sections you can reorder, rename and switch on or off, plus custom questions of 8 types and 16 presets. Edits to a template don't change past entries.
- **Timeline:** daily, weekly, monthly and calendar views, with search and filters. You can edit, duplicate, export, hide, archive or delete entries.
- **Insights:** neutral summaries of what you recorded. They say when there isn't enough data and include no diagnosis, predictions, scores or streaks.
- **Grounding toolkit:** works without logging. Custom cards can hold steps, an image, audio, a color and a trusted contact. Cards can be favourited, reordered and hidden, and feedback is optional.
- **Comfort and privacy:**
  - Low-stimulation mode, which never turns on by itself.
  - Reduced motion and options to hide numbers or history.
  - Discreet reminders with quiet hours, off by default.
  - An optional lock, private entries, a retention period, a full delete, and an option to leave the tracker out of data exports.

### Fixed

- **Health:** the page now uses the app's standard fading header.
- **Dissociation:** closing the log sheet no longer causes an error when it saves your draft.

## [0.60.0] - 2026-12-08

### Added

- **Work: Shift & Earnings Tracker** replaces the Work page. Your existing jobs and shifts carry over unchanged.
- **Tabs:** Overview, Shifts, Earnings, Schedule and Goals. More pages are under the "More" pill: Jobs, Paychecks, Timesheets, Availability, Time off, Notes, Insights and Work settings.
- **Overview:**
  - A job card with the hourly wage, status and a Clock In button.
  - Today, This Week, This Month and Custom range buttons.
  - Earnings Overview: time worked, total earnings, shift count, a daily chart and averages.
  - An Earnings Predictor.
  - Quick actions and the shift history.
- **Accurate totals:**
  - Work is counted to the second.
  - Paid and unpaid breaks are handled.
  - Overnight shifts are split at midnight.
  - Daylight-saving changes are handled.
  - Duplicate shifts are not counted twice.
  - Each shift uses the wage that applied on its date.
  - The week can start on any day.
  - Completed, in-progress and scheduled amounts are kept separate. All amounts are labelled as gross estimates.
- **Shifts:**
  - A live tracker with breaks, a front-change log and notes.
  - Manual logging with tips, bonuses, mood and attachments.
  - Edit, duplicate, delete and restore.
  - List, calendar and timeline views.
- **Earnings:**
  - Week, month, year and custom periods, with a like-for-like comparison to the previous period.
  - Charts: bar, line, area and heatmap, plus by-employer, wage history, and projected vs completed.
  - CSV export.
- **Predictor:**
  - Five modes: simple, custom week, from schedule, from history, and pay period.
  - Optional tips, differentials and overtime.
  - Saved scenarios to compare side by side.
- **Schedule:**
  - Repeating shifts with statuses.
  - Day, week and month views.
  - Copy a week.
  - Conflict warnings.
  - ICS import and export, with no duplicate entries.
- **Goals:** earnings goals and savings goals, kept separate. Pace hints are gentle and never suggest working more.
- **Paychecks:** record payslips and compare them with logged hours in neutral terms. You can add received pay to Finance once; predictions never change your balance.
- **Timesheets:** CSV and PDF export. Headmates are left out unless you include them.
- **Jobs:**
  - Full profiles: logo with cropper, positions, pay schedule, differentials and overtime rules.
  - Availability, with School Life and Calendar conflicts.
  - Time off with PTO balance.
  - Workplace notes.
- **Insights:** written in your chosen dialogue style.
- **Reminders:**
  - Before a scheduled shift.
  - A missed clock-in.
  - A shift that runs very long.
  - Breaks.
  - Payday, time off and goals reached.
  - An optional ongoing notification while on shift.
- **Calendar:** shows scheduled and logged shifts in the day view. You can turn this off in Work settings.
- **Work settings:** tab order and visibility, section visibility, calculations, plurality, connections, reminders and recently deleted.

## [0.59.1] - 2026-12-08

### Changed

- **Mood page redesign.** The Mood page now opens on five tabs: Overview, Log Mood, Insights, Calendar and History. Headmates, Mood Library, Reflections, Comfort Space, Mood settings and data management have moved to the layers button in the top bar.
- **Overview:**
  - A seven-face mood row (Very Bad to Amazing) with Quick Log.
  - Quick emotion chips.
  - Log Details shortcuts that open the check-in at the right section.
  - Range pills: Today, 7, 30, 90 or 365 days, or a custom range.
  - Average mood, check-in and streak cards, each with its change from the previous period.
  - A "Mood over time" chart with line and bar views and a full-screen view.
  - A mood distribution donut, top emotions and recent check-ins.
- **Log Mood tab:** the full check-in sits inside the page. It starts with the seven-face row.
- **Insights:** now opens with the same stat cards, mood chart and distribution.
- **Calendar:** each day is shaded by its average mood and shows that mood's face. Below the calendar are the month's totals and the day's check-ins.
- **History:** filters are more compact, and check-in rows use the new design.
- Check-ins can now record one of seven mood levels. Older entries are mapped onto the new scale.

## [0.59.0] - 2026-12-08

### Added

- **Mood & Emotional Wellbeing Center** replaces the Mood page. Its pages are Overview, Calendar, History, Insights, Headmates, Mood Library, Reflections and Comfort Space.
- **New check-in**, used by every mood button in the app. Every section is optional.
  - Feelings come from 12 groups (Positive, Peaceful, Neutral, Sad, Angry, Anxious, Low energy, High energy, Affectionate, Disconnected, Vulnerable, Mixed), plus favourites, recent emotions and the full library.
  - Mark a main feeling, and give each feeling its own intensity.
  - Scales for intensity, energy, stress, mental clarity, concentration, social energy, sensory comfort, physical comfort, motivation and stability, shown as numbers, words or dots.
  - How long a feeling has lasted, and whether it's getting better, getting harder, staying the same or going up and down.
  - What's going on: Daily life, Social, Environment, Wellbeing, Activities and System influences, plus your own influences and categories, and "I don't know".
  - What you need, your own text or scale questions, and a note with the date and time.
- **Plural check-ins**:
  - Check-ins start with the current fronter, and you can change who it's about.
  - An entry can be about several headmates, about the system as a whole (collective), or about no one in particular (unattributed).
  - A change in mood is never treated as a switch.
- **Private check-ins** stay hidden on Mood pages until "Show private" is on, and are left out of exports unless you include them. The app explains that they are not encrypted separately.
- **Modes**: Quick, Standard, Detailed and Custom. In Custom mode you choose which sections appear, and you can drag sections into any order.
- **Overview**:
  - the latest check-in, quick check-in buttons, today's timeline and mood frequency
  - recent patterns, headmates this week and earlier check-ins
  - sections can be shown, hidden and reordered
- **Calendar**: a monthly heatmap that shows every mood group logged each day.
- **History**: search, filters by group, headmate and influence, editing, and bulk changes (private, collective, unattributed, delete).
- **Insights**:
  - intensity over time, moods by day and time of day
  - moves between moods, emotions logged together and influences logged alongside moods
  - sleep and activities, and headmate trends
  - Insights describe patterns; they never claim causes or diagnose.
- **Headmates**: each headmate has their own patterns, history, mood library and check-in preferences.
- **Mood Library**:
  - custom moods with a name, emoji, colour, meaning, group and owner (whole system or one headmate)
  - favourites, renamed and recoloured groups, and custom influences and questions
- **Reflections** with gentle prompts, and private reflections.
- **Comfort Space**:
  - box breathing and a 5-4-3-2-1 senses exercise
  - your own lists: things that help, people to reach, a safe place, comfort media and kind words
- **Display options**: show moods as emoji, an illustrated face, an icon or text.
- **Optional streaks**, off by default, with no guilt messages.
- **Reminders** with several times a day and quiet hours. With private previews on, they don't say they're about mood.
- **Export, backup and import** as JSON. Everything works offline.

## [0.58.0] - 2026-12-08

### Added

- **Interactive messages**: cards that show inside the usual message and update in place.
  - Types: polls, checklists, decisions, events, countdowns, mood check-ins, notes, announcements, quotes, greetings, profiles, before/after comparisons, carousels, memories, questionnaires, contacts and shared Prism records.
  - Each card message also carries plain text, so previews, search, copy and older app versions still work. Unknown or newer card versions show that text instead.
- **Tools menu**: a new Tools item in the attachment menu opens a searchable, categorized sheet. It has favorites and reordering, and tools can be hidden in one chat or everywhere.
- **Threads**: a message with replies shows a reply count that opens its thread, as a sheet on phones and a side panel on wide screens. Threads have their own reply box.
- **Acknowledgments**: a sender can ask for one and others tap Acknowledge. Opening or scrolling never counts as acknowledging.
- **Private notes, collections and reminders on messages**: private notes never reach online participants or exports. Reminder notifications only use your own note, never the message text.
- **Scheduled messages**: send by date, delay, weekdays, monthly, yearly, a birthday, a calendar event, the next recorded front (anyone, or a chosen headmate), or manually. A page lists pending, delivered, canceled and failed messages. Prism sends them from this device while it runs; a missed repeat sends once.
- **Time capsules**: locked in the app until their date, then opened by each person. They are locked, not encrypted, and the app says so.
- **Fronting handovers** for whoever fronts next:
  - templates
  - per-item states (acknowledged, completed, postponed, needs attention) that record who and when
  - history and a handovers page
- **Letter studio** for mailboxes: 22 papers, 35 stamps, 12 envelopes, fonts, 32 templates, an envelope-opening animation and image export.
- **Conversation types**: 17 types, including Lounge, Planning, Creative Studio, Study, Quiet, Journal, Project and Custom. A type suggests tools but never changes the layout, and changing it keeps every message. Quiet rooms don't animate messages.
- **Conversation Studio** (from conversation info or the Tools menu):
  - **General**: name, icon, accent, description, purpose, welcome message, guidelines, type, participants, default sender, and linked groups and subsystems.
  - **Tools**: turn threads, reminders, voice, media, emoji or the tools menu off for one chat. Star tools as shortcuts and drag to reorder them; hide the ones you don't use.
  - **Look**: that chat's own appearance.
- **Conversation templates**: a built-in template for each type. You can also:
  - save a chat as a template or start a new one
  - duplicate, rename, categorize or favorite a template
  - update it from a chat, reset it or delete it
  - apply it to a chat. This changes settings only, never messages, people or attachments.
  - share, copy or import a template as JSON. It holds settings only; member, group and subsystem IDs are never exported.
- **Chat appearance**: presets now show in the real chat. They can apply to all chats, one chat or one sender, with a live preview. Backgrounds can be a color, gradient, pattern or library image. Prism Default stays until you change it.
- **Welcome screen**: empty conversations show their welcome message, purpose and guidelines.
- **Conversation index**: browse a chat by month, person, media or card type, and pinned, saved or bookmarked messages. Tap a message to jump to it.
- **Save to Prism**: copy a message to Notes, Journal, Calendar or Dictionary. You choose it each time and edit the draft before it saves.
- **Expression library**: kaomoji, emoticons, symbols, tone tags, greetings, decorative text styles, and your own expressions, which can belong to specific members.
- **Activities**: 18 relaxed activities (question of the day, would you rather, trivia, story chains, poems, compliments, postcards and more), with no streaks.
- **Separate drafts per sender**: optional, in chat settings.

### Fixed

- Sender names stay readable on solid colored message bubbles.

## [0.57.0] - 2026-12-07

### Added

- **Media Library**: one place for every image, GIF, video, audio clip and file in Prism.
  - Albums can be nested, have covers, and be reordered. Collections group albums. Smart albums fill themselves from rules that can be combined with AND or OR, and a rule can be negated.
  - Each alter has their own library view. You can also browse Favorites, Recently used, Recently viewed, Unsorted, Downloads, Archived and Recently deleted.
  - Select many items at once to add them to an album, tag, favorite, archive, delete, restore or export them.
  - Each item's info page shows rating, color labels, tags, description, alt text, owners, custom fields, file details, its albums, and **Used in**: every place that uses it, each one tappable.
  - Adding to an album saves a link to the existing file, not a copy.
- **Universal picker**: wherever Prism asks for an image, you can now pick from the Prism library as well as the device or camera. Choose "Use as is" to reference the existing file, or crop a copy with Prism's usual cropper.
- **Image editor**: adjustments, filters, crop, rotate and flip, frames, rounded corners, borders, text and drawing, and export size and quality. Editing never overwrites the original. Save as a copy, or save and swap the new version into every place that used the old one.
- **Video and audio**: play in the app with speed, loop and mute controls, plus trimming that doesn't change the file. You can also pick a video's poster frame.
- **Media & Storage page**: a breakdown of the space used by each kind of media. Tools to find duplicates (and merge them), large files, unused items and broken references, empty the trash, and clear temporary files. Settings for retention, size limits and download quality. Export the whole library, one alter's library, or a single album.
- **Custom emojis and stickers**:
  - Emoji Studio creates emojis from an upload, the library, a GIF or a sticker. Preview at every size on light and dark bubbles.
  - Each emoji has a name, shortcode, tags, aliases, category, pack and scope (system, alter, conversation and more).
  - Packs can be reordered, turned off, exported and imported.
  - In chat, custom emojis show inline, and messages that are only emoji are shown large. Stickers are sent as their own message. Custom emojis also work as reactions.
  - Type `:` for suggestions. A new picker (from the attachment menu) has tabs for recent, custom, stickers, library GIFs and standard emoji.
  - Messages store each emoji's ID, so renaming an emoji never breaks old messages. A deleted emoji shows as its `:code:`.
  - Animation follows the system's reduce-motion setting.
- **More from a message's menu**: a new **More…** item at the end of the long-press menu lets you:
  - pin or save a message
  - bookmark it with a label
  - forward it to another chat
  - set it to disappear after 1 hour to 30 days (only after you confirm)
  - open **Message info**: sent and edited times, who it was first sent as before an author change, forwarding, and attachments
- **Conversation info**:
  - new rows at the bottom of the sheet: pin to top, favorite, hide from the list, notes
  - pinned, saved and bookmarked messages
  - shared media, files, voice notes and links, each jumping to its message
  - export as text, Markdown, HTML or JSON
- **Chat list**: long-press a chat to pin it to the top, favorite it or hide it. **Show hidden chats** in the chat menu brings hidden chats back.
- **Search filters**: filter by sender, conversation, mentions, date range, attachment type, pinned, saved, edited, links or voice. Results jump to the message, loading older history if needed.
- **Chat settings**: **Saved messages** across all chats, **Emojis, stickers & reactions**, and **Chat storage & data** (space used by each conversation, and export of one or all chats).

### Changed

- The default chat look and layout are unchanged. Every new chat feature is reached from existing menus, sheets and settings.
- Changing a message's author now records the original author for Message info.

## [0.56.2] - 2026-12-07

### Fixed

- **Text boxes behind the keyboard**: on phones that report the keyboard as shorter than it is (seen on Samsung phones with button navigation), Prism now checks the keyboard's real height with Android. It lifts the chat composer and every other text box by exactly the missing amount. Phones that already reported the right height are unchanged.
- **Page titles too small or missing**: titles in the top bar no longer shrink to a tiny size on pages with several buttons, and can no longer end up hidden under a wide button. A title stays centred when there is room; otherwise it sits between the buttons, shrinks only to a readable size, then ends in "…".
- Session, sleep, fronting period, contact and custom field detail pages now show a title.
- The text size setting no longer cancels out the UI scale setting's layout when both are changed.

## [0.56.1] - 2026-12-06

### Fixed

- **Lag after opening the app**: Prism no longer stays sluggish for minutes after launch, whatever your graphics settings.
  - Reminders are no longer cancelled and rescheduled one by one on every launch. Prism now only touches reminders that are actually scheduled, and skips a module entirely when its reminders haven't changed.
  - Each module keeps at most its next 64 one-time reminders scheduled, and schedules more as those pass. This also stays within Android's limit on scheduled alarms.
  - Saved records are read once instead of being re-read for every detail, which removes most of the work done on screen while you use the app.
  - Background start-up tasks and the Health Connect sync now start a little later and spread out, so the first minute stays responsive.

## [0.56.0] - 2026-12-06

### Changed

- **Health redesign**: Health opens on an Overview with a "How are you feeling today?" banner, quick tiles (Quick Log, Add Symptom, Log Med, Add Visit, Scan, Voice, Custom), a row of shortcuts, Today's Health ("X of 5 logged today", never a score) and Today's Snapshot (mood, energy, pain level, body temperature). Below them are cards for ongoing concerns, current focus, metrics, appointments, medications, the body map, insights, trends, a symptom breakdown, the log timeline, care tools, filters and compare, and a note on the week. Every card can be reordered, hidden or resized. Health uses your theme colours, has no streaks or wellness score, and its wording stays neutral.
- **Shortcuts, not copies**: Sleep, Hydration, Nutrition, Activity, Mood, Cycle, Goals, Contacts and Calendar open the pages Prism already has, so nothing is recorded twice.
- **Sections**: Overview, Logs, Body Map, Episodes, Medications, Appointments, Records and Insights. Other sections open straight on their content, without the overview header.
- **Medications**: a daily agenda grouped by time of day, as-needed medications, and a history for each day. Doses can be recorded as taken (now or at another time, marked late when over an hour after schedule), missed, skipped, not sure or not applicable. Corrections keep the original entry. You're warned if another headmate already logged the same dose, because the body is shared. Profiles cover strength, the amount as prescribed, the schedule, supply and refills. Prism never suggests doses.
- **Appointments**: an itinerary by day, past visits and providers linked to Contacts. Each visit has Prepare (questions, things to discuss, things to bring, a checklist and a shareable visit summary) and After visit workspaces, and you can book a follow-up. Appointments appear in the Calendar without duplicates, and their titles are hidden there while Health is locked.
- **Logging**: Quick, Detailed and Custom modes; 25+ templates with conditional questions; a template studio to build, duplicate, pin, assign and share templates as JSON; 21 symptom categories; and updates to ongoing concerns that add to the history instead of overwriting it.
- **Records**: measurements with history, documents (scans, photos, voice notes, files) with folders, tags and search, and conditions marked as diagnosed or observed.
- **Episodes**: besides their open, improving or resolved state, episodes can be described as Recurring, Stable, Archived or with your own word.
- **Privacy**: lock Health with the app PIN or biometrics, and use private notifications that leave out medication and visit names.
- **Reminders**: dose reminders, with one follow-up after your snooze time if the dose isn't recorded; appointment reminders; and refill reminders. Each can be turned off on its own.
- **Export**: choose dates, headmates and what to include (medications and doses, appointments, measurements and conditions are now available), then share as text, PDF, CSV or JSON. Headmate names and private notes stay out unless you add them.

## [0.55.0] - 2026-12-05

### Changed

- **Home redesign**: Home is built from a saved layout. Your existing card choices and their order carry over. The page has a welcome header (system name, date and time, a greeting in your chosen personality, a notification centre, quick create and customize), a Currently Fronting card in four styles, a status board, a quick-action dock with your own shortcuts, Today at a glance, Upcoming, a system motto, a compact music bar and an activity timeline. The Currently Fronting card shows only who is recorded as fronting and never guesses. The timeline includes Finance only when you allow it and can hide private entries.
- **Home Studio**: 12 presets, drag to reorder, section sizes, renamed titles, density, a banner with crop, layouts for each headmate (with an option to follow whoever is fronting), a system default, restore, and import or export of a layout.
- **Finances redesign**: an Overview with your balance, quick actions, accounts, this month's cash flow, spending, budgets, categories and goals. There are tabs for Accounts, Transactions, Budgets, Savings, Bills, Subscriptions, Income, Calendar, Reports, Wishlist and Settings. Every number comes from your own records. Transfers never count as income or spending. Entries are never credited to a headmate automatically. Finances stay private by default. Bill, renewal and trial reminders and budget alerts follow your privacy settings, and can leave out amounts or names.
- **Notes redesign**: a new Notes tab with search, count tiles, a quick note, pinned notes with tickable checklists, folders with covers, and recent notes with sorting and a layout switch. Large screens get a sidebar. Existing notes, their ids and their headmate links are untouched; folders, tags and the other extras are stored alongside them.
- **Organising notes**: All, Pinned, Favorites, Recent, Folders (nested, plus smart folders, shown as covers, a tree, paths or chips), Notebooks, Shared, Personal, Reminders, Templates, Archive, Trash and Tags. There is also an optional map of linked notes. Ten layouts (list, compact, grid, cards, gallery, masonry, timeline, table, board by tag and checklists) are remembered for each place. You can select several notes at once.
- **Note page**: formatted text, tickable checklists, `[[links]]` and backlinks, appearance (a cover with the image cropper, icon, colour, paper style), who wrote it and whether it is shared or personal, version history with restore, and export to Markdown, text, PDF or JSON. Editing keeps the previous version.
- **Writing**: a formatting bar in the note editor (headings, bold, italic, strikethrough, checklists, lists, quotes, code, dividers and note links), 63 templates in 7 categories plus your own, and note reminders. Trashed notes are removed after 30 days.

## [0.54.0] - 2026-12-04

### Changed

- **Polls redesign**: the Polls page has been rebuilt in place, and existing polls, options and votes carry over. It follows your theme and accent colours, has a large title with a subtitle you can change, search, an activity bell, a create button and a menu (collections, categories, templates, calendar, analytics, decisions, archived polls, trash, export and settings). There is no statistics dashboard and no invented numbers.
- **Tabs**: All, Active, Awaiting my vote, My polls, Participated, Scheduled, Completed, Saved, Drafts, Templates and Archived. The tab row scrolls sideways; long-press it to reorder or hide tabs.
- **24 poll types**: quick, single and multiple choice, ranking, rating scale, stars, emoji, open-ended, image, date, time, availability, agreement, slider, priority, budget allocation, tournament, this-or-that, matrix, questionnaire, suggestions, consensus, preferences and anonymous feedback. Each type has its own voting screen, settings and results.
- **Cards**: vote right on the card, or open results, comment, react, bookmark, pin, share to a chat, duplicate, edit, archive, reopen, close, delete or add the poll to a collection. There are eight layouts (expanded, standard, compact, cover grid, grouped, timeline, calendar and minimal), plus sort and filter options and saved filters.
- **Creation studio**: a cover, category, tags and attachments; options with emoji, colours, pictures, descriptions and headmates; reorder options with drag or up/down buttons; voting rules (quorum, threshold, tie rule, minimum and maximum picks, changing or withdrawing votes, reasons, when results show); audiences (everyone, chosen headmates, groups, subsystems or roles); opening and closing times and repeats; discussion settings; and a live preview. Drafts save automatically. Editing the options of a poll that already has votes asks whether to keep the votes or start a new round.
- **Voting identity**: you vote as the primary fronter by default and can switch who is voting. Changing who is fronting never casts a vote. In anonymous polls, voters are stored as one-way keys and never shown in results, participants, activity, reactions, exports or notifications.
- **Poll page**: Overview, Vote, Results, Discussion, Participants, Activity and Settings tabs. Charts match the poll type: bars, columns, donut, a date calendar, rank tables, distributions, a heatmap, a histogram and a bracket. Percentages say whether they are out of voters or out of selections, and each chart has a text summary for screen readers.
- **Discussion**: threads, replies, quotes, mentions, references to options, pictures, GIFs, stickers, reactions, pinned comments, editing and deleting, sorting, and anonymous comments where allowed.
- **Decisions**: nine decision statuses, notes, tasks, review dates, related polls and follow-up polls, plus a Decisions page.
- **Organising**: 22 categories plus your own, nested collections, 65 templates, saving any poll as a template, and a trash that keeps deleted polls for 30 days.
- **Across Prism**: polls on the calendar, a "Polls" homepage card, a Polls section on headmate profiles (public votes only), links to journal entries, events, habits and other records, and a native "Polls" home-screen widget that shows only counts unless you allow titles.
- **Notifications** (each one optional): new polls you can vote in, polls opening, closing soon and closing, replies, mentions, results, follow-ups, decision reviews and changed options. They respect quiet hours, can be silent, can be muted per headmate, and are never shown twice.
- **Export and analytics**: export to JSON, CSV or PDF (anonymous votes stay anonymous). A separate analytics page shows totals and your own participation, with no leaderboards.

## [0.53.0] - 2026-12-04

### Changed

- **School Life redesign**: School Life is now a full student planner with seven tabs: Overview, Classes, Assignments, Study, Progress, Activities and More. It keeps the app's navy and lavender theme, without glows or a statistics dashboard, and sections stack in a single column on small phones.
- **Overview**: a greeting with your school, grade, semester and week; a week strip; quick actions (start studying, log attendance, add homework, class schedule, record practice, add a goal); today's schedule next to quick info (GPA, credits, attendance, term end, lunch); assignments split into Due soon, Upcoming and Completed; study tools; extracurricular cards; school reminders; goals; academic progress; and who fronted during class this week. Every section can be reordered, collapsed or hidden.
- **Customize**: turn 12 modules on or off (data is kept when hidden), switch between school profiles and archived years, choose density, set custom statuses and assignment types, reminders, Pomodoro lengths, which items appear on the Prism homepage, and per-headmate layout preferences. School data can be exported as JSON.
- **Class pages**: teacher, room, contact, office hours, seat, period and level; colours; regular, A/B-day and block schedules; attendance with one-tap logging; weighted grade categories with a what-if calculator; assignments, exams and group projects; resources and flashcard decks; notes; headmates in each class; and connections to the rest of Prism.
- **Assignments**: types, statuses, priorities, reminders and grades, with list, board (Kanban) and calendar views.
- **Activities**: add several activities at once from templates. Marching band and sports are full trackers with profiles, weekly schedules, rehearsal, practice and game logs (attendance, results, scores, hours and reflections), music and equipment lists, rosters, season planning, deadlines, notes and appearance. Clubs, music, volunteering, jobs and more have their own templates.
- **Study center**: a Pomodoro timer with an immersive focus mode, flashcards with spaced repetition and quizzes, notebooks, playlists, documents, study history and per-headmate study preferences.
- **Academic progress**: weighted and unweighted GPA for the term and overall, an editable grade scale, GPA what-if, credits towards a goal, graduation requirements, report cards, honors and awards, and college prep.
- **More**: reflections with mood, energy and sensory notes; school events and announcements; classroom comfort and accommodations; counselor details; lunch; morning and afternoon routines; supplies; responsibilities; and holidays.
- **Across Prism**: a "School today" homepage card, school items on the calendar, school reminders, new School achievements, and links from classes and activities to fronting, journal, mood, habits, contacts and locations.

## [0.52.0] - 2026-12-04

### Changed

- **Locations redesign**: Locations is now a location journal with five tabs: Overview, Places, Timeline, Map and Settings. It uses the app's navy theme and rounded cards, without glows or a statistics dashboard.
- **Overview**: a current-location card shows where you are, when you arrived, how long you have been there and whether the visit was logged by hand or automatically. Quick actions log a visit, change location, pause or start automatic logging, and save a place. A "Where am I?" check suggests your nearest saved place or offers to save a new one.
- **Map**: saved places and their radius on a map. With permission, it also shows this phone's position and GPS accuracy. Long-press the map to save a place. Street-map tiles are off by default (they load from OpenStreetMap); without them a plain grid is shown.
- **Places**: 14 built-in categories plus your own, folders, favourites, custom order, collapsible groups, category banners, search and four layouts (list, compact, banners, map). Templates speed up adding a place, and addresses are optional.
- **Place profiles**: a banner and photos (picked with the usual cropper), icon or emoji, accent colour, description, address, category, radius, visit history, headmates seen there, comfort level, sensory notes, a journal and scrapbook, linked people, arrive and leave shortcuts, arrival reminders and privacy options.
- **Timeline**: visits grouped by day, with time spent between places, durations, and linked fronting, mood and journal entries. You can edit times, split, merge, bookmark, add notes and private notes, tag headmates, filter by headmate and switch to a calendar view. Duplicate visits can be merged.
- **Optional automatic logging (Android and iOS)**: uses battery-efficient geofences, not constant GPS. Entering a place starts a visit once you have stayed the minimum time, and leaving ends it. Settings cover arrivals, departures, confirming before saving, the minimum stay, per-place radius and auto-detect, battery saver, a schedule, pausing, and notifications. It is off by default, asks for permission first and only uses this device's location. The web version cannot track in the background.
- **Arrive and leave shortcuts** (optional, per place): a welcome message, a reminder, School, grounding, journal, notes, mood and habits. Prism never assumes that changing location means a switch or a mood.
- **Privacy**: location history stays private and is not shared. Precise coordinates are optional, and you can set history retention, delete single visits, clear all history, hide place names in notifications (on by default) and stop tracking immediately. Export and import are available; exports leave out private notes.

## [0.51.0] - 2026-12-04

### Changed

- **Groups redesign**: Groups is now an organisation hub with four tabs: Groups, Members, Tags and Templates. Glows and heavy gradients are gone; cards use the app's navy and lavender theme with a thin accent band.
- **Nesting and organisation**: parent groups collapse and expand with a small arrow, at any depth. Collapsing hides the subgroups without changing any data, and your collapsed groups, layout and archive view are remembered on this device. Long-press a group and drop it onto another to nest it, onto the gap before a group to place it there, or onto "Drop here" to move it to the top level. Prism refuses moves that would put a group inside its own subgroup.
- **Five layouts**: Compact, Comfortable, Banner, Grid (one level at a time, with breadcrumbs) and Folder (a file-explorer tree).
- **Pinned and archived groups**: pinned groups appear at the top. Archived groups are hidden without being deleted, and you can show them from the menu.
- **Search** covers group names, descriptions, member names, tags and labels, including groups inside collapsed parents.
- **Tools menu**: layout, collapse/expand all, archived groups, selecting groups (pin, move, archive or merge several at once), bulk member editing (add, move or remove many members), merging, finding members without a group, templates, and the classic drag-handle reorder. Members can still belong to several groups.
- **Per-group appearance**: banner (picked and cropped with the usual cropper; adjust position, opacity and height, always kept inside the card), icon (group picture, emoji, built-in icon or image), accent colour, text colour, font, member pictures, member count and subgroup count. Subgroups can inherit their parent's look. Groups also get labels and tags; the Tags tab can rename a tag or remove it everywhere.
- **Group profile**: the banner shows at the top. New sections hold pinned notes, custom fields, related groups (linked both ways) and a shared scrapbook, plus quick buttons for appearance, smart rule, pin, archive and saving as a template.
- **Template library**: 105 templates in 16 categories (Identity, Roles, Ages, Origins, Sources, Fronting, Availability, Headspace, Relationships, Interests, Aesthetics, Communication, Daily life, Organization, Personal preferences, Custom). Each has a preview of its structure. You can favourite it, customise it before adding (rename, remove or add subgroups, change colour), duplicate it, or export it. You can also import templates and save any group as a template. Templates only create empty groups.
- **Smart groups (optional)**: a rule can suggest members using only what is written on their profiles (for example roles, pronouns or hobbies); nothing is guessed. You preview the matches before anyone is added, and Undo removes only the members the rule added. "Keep in sync" adds new matches but never re-adds someone you removed by hand.

## [0.50.0] - 2026-12-04

### Changed

- Relationships hub redesign: the six statistic boxes are replaced by a compact overview that expands into counts by category and status (tap one to filter the directory). Five tabs: Network, Directory, Family Tree, Timeline and Insights.
- The relationship map is the centrepiece: larger, with alter avatars, labelled lines (toggle), interactive nodes, Organic / Circle / Clusters arrangements, and a collapsible legend where categories can be shown or hidden.
- Directory entries show overlapping profile pictures, title, label pills (custom labels marked), a status pill and the latest activity. Each one expands into an inline profile with shared memories, boundaries, milestones, notes and relationship history. Choose Compact, Detailed or Visual layouts.
- Changes are now recorded: adding, relabelling, status or confidence changes, renaming, privacy and removal. The new Timeline tab shows them together with events, check-ins and notes, filterable and grouped by month.
- Custom categories get their own colours, used for map lines, the overview and the legend.

## [0.49.0] - 2026-12-03

### Changed
- **Sleep page redesign**: a calm overview with section chips (Overview, Log sleep, Analysis, History). It opens with a Sleep health rating (from how much of your goal you slept, how regular your bedtimes were and how nights felt) and four key numbers — last night, 7-day average with the change from the week before, sleep debt against your goal, and average rating. Below, sections pair up on wide screens and stack on phones: your last 7 nights as bedtime-to-wake bars (with your planned times), how nights felt over 30 days, last night's summary and environment (editable), this week's sleep against your goal, what seems to help (from the details you log), and a compact "More for your sleep" area with dreams, your sleep plan, who usually fronts in the morning, and links to analysis, habits, integrations and settings. Recent nights sit at the bottom; the full list is under History. Everything shown comes from what you've logged — nothing is estimated or made up.

## [0.48.0] - 2026-11-28

### Added
- **Graphics & Performance** (Settings → Graphics & Performance, also linked from Appearance → Performance & storage): six presets — Ultra, High, Balanced, Performance, Ultra Lightweight and Adaptive — plus individual controls for target frame rate, hardware acceleration (Android: automatic, compatibility or software renderer, with automatic rollback if a launch can't draw), particle density, animation quality, background animation quality, texture quality, blur quality, shadow quality, decorative animation frequency, dynamic resolution, adaptive graphics, battery-saving graphics and pausing hidden animations. Changes apply immediately and are kept per device.
- **Adaptive graphics engine**: reads real frame timings, thermal state, battery saver and device memory, and lowers decorative detail gradually when the device struggles — ambient particles and lighting first, then living decorations, then blur and shadows — restoring it once things are calm. The interface itself is never throttled.
- **Performance monitor**: an optional draggable overlay with measured FPS, average FPS, UI and GPU-raster frame times, dropped frames, CPU use (Android), memory, image memory, active animations, current quality and the likely bottleneck.

### Improved
- **Decorations draw far less often**: all decorative motion (living and seasonal decorations, companions, habitats, banners, waving flags, holographic cards, star fields) now runs on one shared frame-synchronised clock at its own rate instead of separate full-rate tickers, requests no frames in between, steps aside while you touch, scroll or type, pauses on hidden pages and stops when Prism is in the background.
- **Static decorations no longer repaint** when the overlay rebuilds for unrelated reasons (scrolling, timers, route changes).
- **Cheaper effects**: decoration transparency, shadows, outlines and textures use offscreen layers sized to each item instead of the whole screen; shadow and glow quality follow the graphics budget (flat shadows skip the blur pass entirely).
- **Glass and shadows** scale with blur and shadow quality, falling back to tinted glass with a slightly more opaque surface when live blur is off.
- **Memory**: pictures are decoded at the size they're shown (never above screen resolution), the image cache is sized to the device, backgrounds bake at the chosen texture resolution, and caches are released when the system reports low memory.
- **Lighter page transitions** (a short cross-fade) at low animation quality.

## [0.47.0] - 2026-11-28

### Added
- **Yumeships** (optional, off until you turn it on in Settings → Features): a creative organizer for yumeshipping, self-shipping and F/Os.
  - **Yumeship profiles**: unlimited, each with its own detailed page — any number of fictional others (names, nicknames, pronouns, source, biography, birthday), relationship types (romantic, platonic, familial, queerplatonic, comfort, custom), ship name, status, anniversary and significant dates, sharing boundaries and a boundary notice, dynamics, tropes, headcanons, lore, backstory, alternate universes, timeline, songs and Music playlists, custom fields, categories, labels and tags.
  - **Sonas & self-inserts**: biographies, reference sheets, appearance, personality, outfits, lore, AUs, artwork and custom fields. Linked to any number of yumeships. Sonas and F/Os are never alters and never appear in fronting or fronting statistics.
  - **Gallery & scrapbooks**: fanart and commissions with artist, source link and credits; photos, GIFs, videos, audio, moodboards, letters and stories. Each yumeship can have its own scrapbooks in Prism's full scrapbook editor.
  - **Anniversaries & events**: anniversaries, character birthdays, appreciation days, creative challenges, commission deadlines and celebrations, once or repeating. Each one chooses whether it goes on your Calendar and whether it notifies; dashboard countdowns and an optional Home card.
  - **Collections**: romantic, platonic, familial, comfort, primary, archived, by source, favorites or custom — smart ones fill themselves; covers, drag-and-drop order, pinning, search, filters (alter, subsystem, source, relationship type) and five views (gallery, scrapbook, compact list, detailed cards, collection shelves).
  - **Creative Studio**: ship intro cards, relationship charts, ship bingo, questionnaires, matching icons, moodboards, fic & scenario organizer, development timelines, headcanon collections, art & commission wishlists, appreciation journals and prompt collections — save, edit, duplicate, organise in folders, export as images or text.
  - **Alters & privacy**: yumeships belong to the alters you choose, with collaborators, transfer and duplicate between alters, an opt-in section on alter profiles, links to journal entries, scrapbooks, IDs, events and more. Private, system-visible or selected-alters visibility, optional Yumeships PIN per item, and you choose what appears on exported profiles. Nothing is shared outside Prism unless you export it.
  - **Looks**: nine aesthetic presets (Romantic Scrapbook, Celestial, Kawaii Journal, Vintage Letters, Gothic Romance, Cottagecore, Dreamcore, Manga, Minimalist), accent colours, heading fonts, card styles, frames, ribbons, stickers, page backgrounds, living decorations, profile layouts and section order — always on top of your current theme and accessibility settings.

## [0.46.1] - 2026-11-28

### Fixed
- **Light / dark mode**: switching between Light, Dark, Medium and System now always works with custom themes. A theme's background picture (such as a dark collection background) no longer forces the whole app into one mode; backgrounds made for the other mode get a soft wash so text stays readable.
- **Brightness settings** now explain when the active theme is set to one mode only, with one-tap options to make it work in both, use the default theme, or open Themes.
- **Living decorations, layouts and environment**: turning them on, off or switching them now changes the Digital Room that is showing them, so they no longer ignore the switch or come back on their own.
- **Launch animation** no longer leaves a timer running after it closes.
- Fixed tests that failed depending on the time of day or teardown order.

## [0.46.0] - 2026-11-27

### Added
- **Living Collections**: 80 permanent decoration genres in 8 families (space, futuristic, cozy, academic, environmental, artistic, cute, lifestyle), 25 looks each (2,000 looks). A living look is its own layer and never changes your theme, colours, background or fonts.
- **Decoration asset library**: 1,500+ individually placeable decorations in 56 categories (emoji, tinted line art, frames, washi tape, shapes, garland/light/border/corner/weather styles), with search, favourites and recents.
- **Living behaviours**: 25 motions (sway, walk, swim, orbit, flutter, real-time clocks, record players that spin with music…), with range, direction, tap-to-interact, sound, time-of-day visibility, idle motion and a reduced-motion choice per decoration.
- **Environmental effects**: time-of-day light, manual or real weather (city picked from Prism's offline list, no location permission), evening fireflies, birds, music reactions. Companions follow the app's weather.
- **Layouts**: optional per-look ornaments for headers, cards, dividers, profile frames, the navigation bar and hanging trims, each part switchable.
- **Digital Rooms**: saved decorated spaces with their own look, layout, weather, lighting, ambience and companions; assign to alters or subsystems; Home shortcut; import/export.
- **Decoration Studio**: shadow, outline, texture, safe-area and scroll-with-page placement; subsystem decoration profiles with inheritance.
- **App icons**: 60 new launcher icons, a seasonal library of 15 icons per holiday (applied as a home-screen shortcut or browser tab icon, with opt-in holiday scheduling), gallery with search, groups, favourites, mask previews and export.
- **Icon Studio**: patterns, textures, frame, sticker, label, shadow, transparency, overlays, saved designs and PNG export.
- **120 collection backgrounds** in 12 collections, with a gallery, colour temperature, zoom and position, tiling, textures, parallax and scroll-with-page, complementary and monochrome tints, and backgrounds for alter/subsystem profiles, contacts, companions, games and settings.
- **Appearance hub**: searchable sections, recently used, an independent-layers overview, ambient audio, imported assets and a performance & storage screen with battery saver.

## [0.45.0] - 2026-11-27

### Added
- Scrapbook Rentry notes: import a public Rentry page by link or paste
  Rentry text, edit it with a live preview and a formatting toolbar, and
  export it as Markdown. Headings, lists, tables, dividers, links, images,
  centred text, coloured text, highlights, note boxes and tables of contents
  all render; scripts and HTML never run.
- Companions: 16 emotions (new: sad, grumpy, scared, loving, curious,
  proud, bored, silly), each with its own face, movement and little effects;
  moods that follow personality, the habitat's weather and time of day, and
  what just happened; personality sliders; an umbrella in the rain and misty
  breath in the snow; dance, stretch, spin, peekaboo, nod, shiver and
  celebrate; and an animation-strength setting.
- Seasonal Living: 20 new decoration styles (kente, papel picado, streamers,
  tassels and flags; icicle, neon and diya lights; mkeka, zigzag, lace and
  stitched borders; kinara, fan, rangoli and sunburst corners; feathers,
  glitter, sky lanterns and ribbons). Each holiday mixes in its own
  signature styles.

### Changed
- Holidays with traditional colours now use only those colours (for
  example Mardi Gras is purple, green and gold, with no pink).
- Kwanzaa has its own look built around the kinara, kente and mkeka, with
  25 new looks named for the seven principles and the celebration.
- When Seasonal Living is off, it no longer keeps a clock running.

### Fixed
- Seasonal "Reduced motion" turning itself back on after being turned off.
- Moving seasonal decorations staying frozen.
- The background tint blinking and taking a long time to return after
  opening an alter's profile and going back.

## [0.44.0] - 2026-11-27

### Added
- Scrapbook Studio.
  - Cover Designer: front and back covers with 36 materials, colour,
    multicolour gradient or picture backgrounds, a texture overlay with blend
    modes, 8 binding styles, thickness, corner rounding, custom proportions,
    14 starting templates and 12 opening animations. Covers autosave.
  - Page editor: multi-select, group, lock, layers, alignment and spacing,
    copy and paste, snap guides, zoom, undo and redo, autosave, page
    backgrounds with gradients and 70 textures (or your own picture), custom
    page sizes, two-page spreads, 9 page transitions and reusable page
    templates.
  - 500+ stickers in 23 categories with search, favourites, recents and your
    own collections; import PNG, SVG, GIF and WebP, and share sticker packs.
  - 83 shapes, 100+ frames that mask a picture without stretching it (move and
    zoom the picture inside its frame), 26 washi tape patterns and a drawing
    pad with 7 brushes.
  - Seasonal covers, textures, stickers, frames and page templates from every
    holiday and season look, listed by what is closest to today.
- App-wide font system with 150 fonts, and a Font Studio.
- ID cards: 66 templates, 30 shapes and a much richer designer.
- Contacts redesign with profile extras.
- Seasonal Living and Decoration Studio, with scheduling that is off until
  you choose it and ambient sound that is off by default.
- One shared image cropper across the app.

### Fixed
- Several videos on one scrapbook page no longer interfere with each other.
- Choosing an ID card template now keeps your selection.

## [0.43.2] - 2026-11-25

### Added
- Introduction card patterns: 47 motifs and 29 tiled patterns, with presets,
  a second layer, colour, opacity, size, density, rotation, line width,
  scatter, size variety, filled or outline shapes, placement (border,
  corners, sides, centre, frame and more) and fades.
- Each card can use its own pattern instead of its design's.
- Companion birthdays and adoption days in notifications and the calendar.

### Changed
- Squared, Rounded and the Look corner setting now apply across the app,
  including story rings, avatars, chips, sheets and cards.

## [0.42.0] - 2026-11-24

### Added
- Launch animation with greetings and launch settings.
- Fronting statuses (Primary, Co-front, Co-conscious, custom), a Who's There
  check-in on Home, a Home roles strip, and Primary attribution for new
  entries and calendar events.
- Birthday, holiday and horoscope notifications with quiet hours and a
  coming-up preview; tapping a horoscope opens the alter's astrology page.
- Optional accounts on the Prism server with zero-knowledge encrypted cloud
  backups, device sessions, two-step (TOTP) sign-in and recovery keys.
- Online multiplayer rooms (Tic-tac-toe, Four in a Row, Rock Paper Scissors,
  Word Chain) refereed by the server.
- Integrations page and cycle history import (Clue, CSV, JSON).

### Changed
- Health sleep sessions are added to the Sleep log; period flow can be
  imported into Cycle; Home shows a health summary with source and time.
- Server 0.2.0: account, backup and room endpoints.

### Fixed
- Class Schedule time picker opened tiny at the top of the screen.

## [0.15.3] - 2026-09-30

Patch release. Prism does less work on the main thread while unlocking,
resuming, and handling photos, which on iOS is the thread the system watches
for hangs. It also gets a new app icon, and several PIN, double-tap, and sync
fixes. The sync pin stays at `v0.15.2` (`b5836cba7f1cb9fde246cc18ef56d6fdc98467ae`).

### Changed
- New app icon on iOS, Android, macOS, Windows, and Linux, a themed Android
  icon, and the new logo on the icon's gradient throughout Prism.
- PIN hashing, cached media reads, photo compression, thumbnails, and avatar
  resizing run off the main isolate, so unlock, resume, and sending photos no
  longer block the UI.
- Overlapping media hydration walks coalesce into one follow-up walk instead of
  running side by side.

### Fixed
- Changes made during some edits (fronting in particular) waited to sync until
  a later change flushed them; they now send as soon as the edit commits.
- Android notifications use a flat Prism glyph as their small icon instead of
  the full-color launcher icon.
- Pressing Back while a new PIN was saving could leave the PIN stored with PIN
  lock off, and Back on the first setup step also closed PIN lock settings.
- PIN entry and biometric unlock ignore input while a check or save is in
  flight, and PIN storage operations no longer interleave.
- A second tap no longer repeats promoting or deleting a group, generating a
  replacement recovery phrase, disconnecting sync, or enabling biometrics
  during onboarding.
- A cached file evicted mid-read counts as a cache miss instead of aborting a
  pairing media push.

### Internal
- Debug and profile builds log main-isolate stalls with a label for what ran
  just before them.
- Responsiveness tests for the off-main-isolate paths, and an iOS simulator
  smoke test covering the real keychain and native image encoder.

## [0.15.2] - 2026-09-22

Patch release. Prism retries when saved sync information is temporarily
unavailable at startup, so new changes are less likely to wait unsent. Resetting
sync also clears more state from the previous connection before pairing again.
The sync pin moves from `v0.15.1` (`d705889f78b5af1bae6a076fc6cabadc3aae8db0`)
to `v0.15.2` (`b5836cba7f1cb9fde246cc18ef56d6fdc98467ae`).

### Fixed
- Startup retries deferred sync initialization after a temporary secure-storage
  read failure instead of leaving new changes waiting to sync.
- Sync reset removes stale rotation and sender-health state for the reset group.

### Internal
- Added focused retry, reset-isolation, and rollback tests; refreshed generated
  sync bindings and stabilized CI checks.

## [0.15.1] - 2026-09-17

Patch release. Automatic sync now recovers when a notification connection
silently stalls, while startup, media processing, encrypted exports, and
fronting-session repair do less work on the main isolate. The sync pin moves
from `v0.15.0` (`e6ea45ea3ffb8e4806e7496554b5defbc7c2e349`) to
`v0.15.1` (`d705889f78b5af1bae6a076fc6cabadc3aae8db0`).

### Changed
- Large-media hashing, profile-header normalization, and encrypted export writes
  run away from the main isolate, reducing visible stalls during heavier work.
- Bio-media reconciliation is batched, fronting-session repair uses indexed
  lookups, and startup processing yields between chunks to keep the app
  responsive.

### Fixed
- Automatic sync replaces a silently stalled notification connection and
  resumes without requiring a manual sync or app restart.
- Chat drafts stay with their conversation when switching the selected member.
- Inline Markdown images without explicit dimensions and inline spoilers keep
  their surrounding text on the same line.
- Linux prefers native Wayland sessions instead of forcing X11.
- Template QR import accepts JPEG images as well as PNG images.
- Count-privacy settings use the selected system terminology.

### Internal
- Added reusable local Android responsiveness and paired-device sync resilience
  qualification harnesses.
- Added mixed-version fronting compatibility coverage and focused calendar
  reproduction fixtures.

## [0.15.0] - 2026-09-15

Feature release. Prism now speaks your system's language: fronting terminology
and system terminology are customizable across the app. Underneath, sync
recovery was rebuilt for the hardest PluralKit history cases — orphaned fronts
with missing local member references, devices that lost their pairing key, and
duplicate inbound sessions — and image loading that failed on first use now
initializes on startup. The sync pin moves from `bf2890c6`
(`bf2890c6abb075ba5919be2ed95d102df8596d76`) to `v0.15.0`
(`e6ea45ea3ffb8e4806e7496554b5defbc7c2e349`).

### Added
- Fronting terminology and system terminology can be customized and are
  applied throughout the app, with drafts retained across saves and compact
  settings controls.
- Custom terminology drafts survive saves, serialized selection intent, and
  retained activation.
- Simply Plural member identities are derived from account-scoped data, with
  ambiguous SP-to-local member matches surfaced instead of duplicated.
- Durably streamed avatar ZIP imports with progress reporting.
- AVIF images are accepted as inputs.
- Habits gain visibility filters.
- Onboarding lets empty systems through the welcome screen, confirms an empty
  add-members step, and flags pairing completion so an empty peer reaches
  home.
- Inbound pull liveness is surfaced in sync debug logs.

### Changed
- The native image codec moved into the app and initializes on startup, so
  image operations no longer fail on their first use.
- Custom-field value and definition reconciliation converges divergent value
  incarnations and mints fresh value rows on refill over a burned id.
- Large-system member streams are slimmed for performance, and numbered names
  sort naturally.
- Markdown preserves small-text line breaks.
- Linux secure storage pins were updated through the keyring fix; Windows uses
  the patched permission handler.
- Selectable icons stay bundled in release builds.

### Fixed
- Sync recovery restores a missing pairing key when another paired device can
  provide it, with clearer guidance when no recovery source is available.
- Orphaned PluralKit fronts with missing local member references recover
  without losing delayed deliveries, including after interrupted delivery and
  later replay.
- Duplicate open fronting sessions received through sync are reconciled
  without discarding valid session history.
- PluralKit sync replay, group entry apply, create-lease handling, member
  identity, and fronting back-fill are hardened.
- Websocket auth failures pause instead of repeatedly failing the sync cycle.
- Restored and deep-linked navigation preserves the active tab and destination
  across compact and wide layouts.
- Timeline day context stays visible, and the current chip duration survives
  midnight.
- Sheets stay above system navigation, dirty sheet drag dismissal is restored,
  popups stay within window bounds, and repeated save submissions are
  prevented.
- Field template QR cards are scannable again, and repeated Simply Plural
  imports reconcile custom-field values and definitions instead of diverging.

### Internal
- The sync engine revision moves to `v0.15.0` for the recovery behavior used
  by this release.
- Required native integration, provenance, benchmark, and split test lanes
  plus the emit-after-commit audit are in place.
- Test fixtures for timezone and lock behavior are stabilized; ripgrep is
  installed in the fast CI lane.

## [0.15.0-rc.3] - 2026-09-14

Release candidate. Improves sync recovery for PluralKit fronting history,
pairing keys, and duplicate inbound sessions. The sync pin moves to
`bf2890c`.

### Fixed
- PluralKit fronting history can recover safely when a referenced member is
  missing locally, including after interrupted delivery and later replay.
- Deferred fronting updates remain available while held sync data is retried.
- Sync recovery restores a missing pairing key when another paired device can
  provide it, with clearer guidance when no recovery source is available.
- Duplicate open fronting sessions received through sync are reconciled without
  discarding valid session history.
- The native image codec initializes during startup so image operations do not
  fail on their first use.
- Restored and deep-linked navigation preserves the active tab and destination
  across compact and wide layouts.

### Internal
- Updated the sync engine revision to `bf2890c` for the recovery behavior used
  by this candidate.
- Added required native integration, provenance, benchmark, and split test lanes
  with broader real-sync recovery coverage.
- Stabilized timezone-dependent UUID and transient database-lock fixtures, and
  installed ripgrep in the fast CI lane.

## [0.15.0-rc.2] - 2026-09-05

Release candidate. Includes fixes reported during RC1 testing. The sync pin
remains on `bfe45c3`.

### Changed
- Simply Plural imports now use saved export files and skip unavailable media
  from the retired service.

### Fixed
- Custom terminology drafts survive preset changes, and selecting a retained
  draft activates it. Simple fronting terminology keeps its setup during saves.
- Rapid terminology changes and text edits no longer apply stale updates.
- Long-running fronting labels use the singular form for one profile while
  preserving existing custom phrases.
- Member-list behavior controls show Add and Replace, and trailing actions
  align consistently.
- The compact chat sender picker displays profile avatars.
- Nested markdown links retain their custom-field text styles.

### Internal
- Mocked image-fetch tests no longer depend on external DNS resolution.
- Updated the onboarding import test to match the saved-export button label.

## [0.15.0-rc.1] - 2026-09-04

Release candidate. Terminology is now customizable and localized throughout
Prism, migration and PluralKit sync paths are more resilient, and several
custom-field data-integrity edge cases are repaired. The sync pin moves to
`bfe45c3`.

### Added
- Member, system, and fronting terminology presets, plus custom terminology
  editors with simplified and advanced fronting controls.
- Complete English and Spanish terminology support, including localized preset
  phrases and agreement-safe Spanish sentence templates.
- Habit visibility filters for narrowing the habits shown in lists and today
  views.
- Import progress for large Simply Plural avatar archives and an explicit
  mapping step when imported members have ambiguous local matches.

### Changed
- Selected terminology now updates later onboarding steps immediately and is
  used across settings, appearance, boards, import previews, navigation,
  notifications, analytics, history, empty states, and accessibility labels.
- Custom terminology changes save inline without a separate save action.
- Simply Plural avatar archives are streamed instead of loaded entirely into
  memory.
- Member names sort naturally, sheets stay above system navigation, popups stay
  within window bounds, and fronting timelines keep their day context visible.
- Image normalization now lives in an app-owned native package and accepts AVIF
  input.

### Fixed
- Refilled or concurrently edited custom fields converge without reviving
  deleted values, and deleting a member scrubs references from member fields.
- Repeated Simply Plural imports reconcile custom-field definitions and values
  instead of duplicating or silently dropping them.
- PluralKit imports preserve stable member identities, page tied switch times,
  repair replayed creates, and propagate member name updates.
- Empty systems can complete onboarding, including after pairing from another
  device.
- Small-text markdown preserves line breaks, selectable icons remain bundled in
  release builds, and platform storage and permission dependencies include the
  reviewed Linux and Windows fixes.

### Internal
- Added focused coverage for terminology localization and onboarding flow,
  import identity and custom-field reconciliation, sync atomicity, large avatar
  archives, and timeline day boundaries.

## [0.14.0] - 2026-06-25

Feature release. Field templates can now be shared and imported,
custom-field groups gain profile display options, markdown gains richer fenced
styling, member names can follow display names everywhere, and Linux desktop
releases now include Flatpak packaging. The sync pin remains on
`prism-sync v0.13.1` (`1044886`).

### Added
- Custom fields can be shared as portable field templates, including branded
  image cards, PF1 share codes, text fallback for large templates, import
  preview, validation, and paste/file/scan entry points.
- Custom-field groups can render inline, collapsible, or as their own page on
  member profiles, including member self-reference fields and inactive-group
  coverage.
- Markdown supports alignment fences and styled fences.
- Member-facing surfaces can choose whether Full Name or Name is primary,
  optionally show the alternate name where there is room, and sync that
  presentation across devices and backup export/import.
- Linux desktop CI now packages Flatpak bundle and website-hostable repository
  artifacts alongside the existing tarball and `.deb`.

### Changed
- Long-text custom-field values show in full instead of truncating.
- Profile header and batch avatar normalization run off the main isolate in the
  expensive paths.

### Fixed
- Embedded markdown images in member and custom-field text are persisted as media
  attachments instead of raw image bytes, and existing markdown image references
  are preserved on save.
- Editors now prompt before discarding staged media.
- Uploaded GIFs keep playing after media upload handling.
- Alignment-fenced markdown renders at the full available width.
- A transient keychain read failure no longer causes Prism to recreate the
  encrypted sync database.
- Sync bootstrap only creates the singleton system-settings row, and mutation
  runner transactions drain the sync outbox after commit.
- Legacy biometric prompts no longer appear during startup.
- Hidden member counts stay hidden in grouped member surfaces, and cyclic groups
  no longer break the grouped member list.
- Older month-day custom-field dates can be entered again.
- Active-front comments default to the current time.

### Internal
- Added public contributor onboarding docs and GitHub issue/PR templates.
- Added focused v38-to-v39 migration coverage for the new member-name display
  setting.
- Added pairing snapshot delivery coverage and custom-field group display tests.
- Flatpak branding CI avoids native hooks.

## [0.13.1] - 2026-06-17

Patch release. Navigation labels split visibility from text style, custom-field
display gets a focused readability pass, notes resolve member mentions in more
places, and import/manual-sync recovery is safer. The sync pin moves to
`prism-sync v0.13.1` (`1044886`).

### Added
- Navigation label settings now separate when labels appear (always, when
  opened, or never) from whether visible labels use full or truncated text. This
  makes the previously-unavailable "full labels when opened" combination
  selectable.
- Choice custom fields can choose Auto, Compact, or Stacked profile display.

### Changed
- Backup export/import now carries synced app preferences that live outside
  `system_settings`, including the new expanded-navigation-label text style.
- Custom-field profile display renders grouped choices as chips, keeps compact
  labels inline, scales member-chip avatars, preserves compact scale semantics,
  and shows every selected choice instead of truncating after a few chips.
- Note previews and note search resolve `@member` mentions, and markdown mention
  previews refresh when the mentioned member's name or color changes.

### Fixed
- Backup imports no longer resurrect duplicate open fronting sessions. The import
  pass collapses duplicate opens, standalone devices can self-heal, and fresh
  fronts preserve the newest active row instead of showing a stale "fronting
  since" date.
- Sync recovery replays consumer-delivery spill rows from quarantine and ACKs
  duplicate bootstrap journal rows only after strict snapshot apply commits. The
  app pins `prism-sync v0.13.1`, which raises the FFI consumer-delivery journal
  cap to 250,000 rows and fixes pairing a new device after a 90-day auto-revoke
  leaves the group waiting for a rekey, including the post-registration epoch
  wrap.
- Manual sync and automatic sync cycles drain Prism's app-side outbox before
  asking Rust to sync, so queued local edits are not left behind by a direct
  sync-now trigger.
- Disabled navigation-layout sync now behaves like a true local preference:
  navigation layout fields are not exported or applied while it is disabled, and
  the current local layout is sent when it is re-enabled.
- Chat GIF settings distinguish disabled sync from GIF relay/config failures, so
  synced users no longer get sent back to sync setup when GIF config is
  unavailable.
- SimplePlural imports dedupe repeated group memberships while preserving the
  same member in different groups.
- Blockquoted bio images, grouped member-list scroll position, inactive member
  visibility, quick-front avatar alignment, and member chips inside profile
  custom fields were tightened.

### Internal
- Added component golden coverage for custom-field matrices, custom-field sheets,
  and member-profile headers, plus a readable golden failure report helper.
- Added sync-now boundary coverage and real-FFI e2e coverage for chat reaction
  sync plus custom-field pairing snapshots.

## [0.13.0] - 2026-06-14

Feature release. PluralKit sync is substantially more reliable, sync correctness
and delivery were hardened across multiple CRDT review waves, custom fields gain
header icons and member layouts, markdown supports member mentions, and media
sync moves toward self-healing delivery. The sync pin moves to
`prism-sync v0.13.0` (`2992d60`).

### Added
- Custom fields can display profile header icons, with a combined icon picker,
  filled icon variants, and inline icon editing.
- A new member custom-field type and per-member field layout options.
- Markdown supports @member mentions that open the member in a sheet.
- Navigation settings gain label display modes (full, truncated, icons-only), and
  the home navigation item can be reordered.
- The sync settings screen was redesigned.
- Context menus support secondary-tap (long-press) and right-click overflow menus.
- Sleep gains a recovery banner and sheet, and accidentally deleted sleep sessions
  can be recreated.
- Fronting sessions can start at an earlier time, and notes can now be cleared
  from a session.
- The notes list gains search and per-member filtering.
- Media heals on demand and via pairing push, with thumbnails, a persisted upload
  queue, and eager hydration of referenced media on newly paired devices.

### Changed
- PluralKit sync was hardened end-to-end: per-member push isolation, per-field
  PATCH payloads, client-side field caps, a stable service identity, token
  rotation, a mass-deletion breaker, and corrective imports that preserve data.
  Group-sync catch-up now backfills only the fields a peer is missing rather than
  re-broadcasting.
- Sync delivery is durable: each change and its sync intent commit together
  through a write-ahead outbox, ops are never dropped while the engine is
  unconfigured, and the delivery journal drains and acknowledges after commit, so
  a crash or interrupted pull no longer loses what you sent or received.
- Hybrid logical clocks tolerate device clock drift — watermarks advance
  monotonically, the push queue orders by logical time, forward excursions repair
  against validated relay time, and snapshot imports gate on drift — so a device
  with a wrong clock can't reorder history.
- Key rotation is crash-safe: revoke and rekey journal ahead of the rotation,
  verified epoch-key history travels in the pairing bundle, and batches that
  arrive before their key are quarantined and replayed once it does instead of
  being dropped. A device revoke still wipes only after a cryptographically
  verified self-revocation.
- prism_sync is built as a native asset, so a Rust toolchain is required at app
  build time.
- phosphor_flutter now tracks a maintained fork that compiles on Flutter 3.44+.

### Fixed
- Switches and fronting sessions no longer resurrect through import, re-import, or
  stale snapshots, and primary-key tombstone collisions on import are handled.
- Pairing holds its snapshot until a new device catches up and persists a
  refreshed session token, so pairing no longer deadlocks or drops its session
  after a relay refresh; a stale device recovers through a signed session-refresh
  instead of re-pairing.
- Schema migrations run transactionally and idempotently, and migrated synced
  columns re-emit through a repair queue, so a half-applied upgrade can't strand
  data.
- Imported media and board posts now emit sync ops, and fronting orphan-rescue
  rewrites re-emit with normalized member ids.
- iOS recovers and diagnoses unreadable secure storage during sync setup instead
  of dead-ending recovery-phrase entry.
- iOS no longer links SDWebImage through both CocoaPods and Swift Package
  Manager.
- Spam-tapping archive actions no longer pops past the app shell.
- Mention overlays honor the active palette theme, deleted custom-field choices
  can be cleared, inline markdown renders inside blockquotes, and a custom
  notification skip duration is saved.
- GIF API hosts are allowlisted, secure-storage writes and at-rest app data were
  hardened, and the post-capture screenshot warning was removed.
- Backup export now carries the navigation label mode and media thumbnail hashes.
- Camera media compression applies EXIF orientation before storing dimensions.
- Spanish strings were added for image-fetch errors, alongside fixes across
  fronting date display, sleep recovery, navigation pill centering, chat
  speaking-as, and custom-field slider display.

### Internal
- Folded in the CRDT correctness remediation waves (all three critical findings
  closed) and the full PluralKit sync audit.
- The relay serves each pull from one consistent snapshot, prunes batches
  atomically, keys snapshots per audience, guards the prune tail against live
  pairing snapshots, detects a restored database through a log-lineage token, and
  recovers stale devices through a signed session-refresh endpoint.
- Release builds disable icon font tree-shaking so the runtime icon picker can
  render any glyph, and the Windows desktop build links the system OpenSSL to
  avoid the native-asset MAX_PATH limit.
- Squashed the unreleased database migrations into the v32 floor, and added an
  identity-alias table with sync-generation columns.
- Member-add performance work (single-transaction custom-field commit, a
  lightweight member-name map) plus benchmarks and save-timing diagnostics.

## [0.12.2] - 2026-06-06

Patch release: desktop build reliability, sync and pairing hardening, safer chat
authorship, and several custom-field, media, and fronting fixes. The sync pin
moves to `prism-sync v0.12.2` (`1405c5c`).

### Added
- Group chat admins can now archive a chat for everyone.
- Desktop settings now include an explicit webcam picker.

### Changed
- Accessibility typography controls moved to the Accessibility settings area and
  were tuned for the new placement.
- The iOS Soloud Xcode 26 patch now lives in the `flutter_soloud` fork instead
  of release Podfile plumbing, and the fork has been slimmed to upstream
  `v4.0.7`.

### Fixed
- macOS desktop signing and keychain recovery are more reliable across Developer
  ID sideloads, local debug builds, first launch after keychain clear failures,
  and legacy-keychain reads.
- Windows secure-storage writes are serialized to avoid corrupting the
  single-file backend.
- Pairing restore now applies restored data more defensively and retries
  transient relay errors while polling pairing slots.
- Sync delete tombstones are absorbing, so a stale live snapshot can no longer
  resurrect records that another device already deleted.
- Custom-field slider labels align with the track, context menus can open
  upward near the bottom of the viewport, group delete dialogs close safely, and
  shared date-picker selections commit and animate correctly.
- Embedded detail deletes stay pane-local instead of popping the wider shell.
- Oversized lossless banners are downscaled instead of failing to process.
- Group chat author candidates are limited to members who belong to the
  conversation.
- Sleep loading, empty, and error states preserve viewport layout without
  intrinsic-height sliver failures.
- PluralKit mapping completion is more stable.

### Internal
- Added regression coverage for board-post delete resurrection, pairing snapshot
  restore fields, chat author filtering, sleep state layout, relay
  `is_deleted=false` fixture encoding, and real database startup timer cleanup.

## [0.12.1] - 2026-06-05

Patch release: optional centered sheets, wide-screen improvements, and a few more performance fixes. The 0.12.0 sync pin (`v0.12.0`, `417d4ac6`) is unchanged.

### Added
- Two opt-in accessibility preferences under settings: *force centered sheets* (center modal side-sheets on wide windows instead of pinning them to an edge) and *dim background behind sheets* (dim the app while a modal sheet is open). Applied across boards, member detail, fronting session/period, sleep, habits, polls, notes, groups, and several settings sub-screens.
- Editing a member profile now happens inline in the same detail pane on wide layouts instead of pushing a new screen.

### Changed
- Boards, member detail, analytics, media settings, and the markdown text widget now defer offscreen subview construction until the content scrolls into view, so opening these screens on large systems is materially snappier.

### Fixed
- Partially-entered dates (e.g. year-only) in member custom fields no longer get silently cleared when moving between fields.
- Long custom-field forms scroll responsively in the wide edit pane; the group-detail screen's reorderable list keeps its sliver structure under the new pane.
- The Other-input on choice fields no longer auto-focuses a saved selection, so the keyboard doesn't pop up on every visit.
- Back navigation from a group / folder back to its parent works again on wide layouts after editing.
- Desktop sidebar hover fill snaps to its end state instead of crossfading, eliminating the dark flash when moving between items.
- The new accessibility sheet preferences are warmed at startup, so the very first sheet opened already honors the setting.
- The Linux .deb's hardcoded `libjsoncpp25` runtime dependency is dropped (nothing in the bundle links jsoncpp; the phantom dep caused `apt install` to reject the package on Ubuntu 25.x and Debian trixie, which ship `libjsoncpp26`). Flutter Soloud's FLAC / Ogg / Opus / Vorbis codec libraries are now bundled into `lib/` and the launchers prepend `lib/` to `LD_LIBRARY_PATH`, so audio playback works on systems whose codec sonames differ from the build runner's. Verified end-to-end by repackaging the 0.12.0 binaries against `ubuntu:25.10`.

### Internal
- New CI workflow + script to build the Linux .deb on `ubuntu-22.04` (`.github/workflows/desktop.yaml`, `scripts/package_linux_deb.sh`). Supersedes an intermediate `dpkg-shlibdeps`-based approach that proved brittle against flutter_soloud's RPATH-bundled codec libraries.
- prism-sync pin is unchanged from v0.12.0 (`417d4ac6`). No new sync tag; no `prism-sync/CHANGELOG.md` change.

## [0.12.0] - 2026-06-04

This release introduces an adaptive desktop shell with multi-pane navigation, content panes for detail views, polished sheet workflows, and a new opt-in Media tab; a performance pass for large systems that lands on every platform (including bulk-delete coalescing and sync push pacing); a cross-device end-to-end sync test harness; sync hardening and recovery improvements; image paste into markdown editors; and a long tail of markdown, media, member, and settings fixes. Sync pin moves from v0.11.0 to v0.12.0.

### Added
- Adaptive desktop shell: new layout primitives, pane-aware navigation, detail screens rendered in a side pane on wide layouts, and sheet workflows polished for the new shell.
- Media as an opt-in top-level navigation tab. The encrypted media library is reachable from the primary nav (not just Settings), with a responsive 3-column grid that adapts to real content width on wide layouts.
- Media-usage cross-link routes targets through their owning tab's list-and-pane layout. Clicking a media-usage row opens chat messages or notes in their tab as stacked side sheets, with chat jumping to the exact message in the conversation pane.
- Image paste into markdown fields. Pasting an image into a bio, long-text custom field, note, or board post inserts it into the encrypted media library and references it from markdown.
- Fronting timeline session detail opens directly in the side pane on desktop instead of pushing a new screen. Grouped day-card fronting history layout returns inside the new shell.
- Full-screen markdown editor for the system description (Settings).
- Desktop pairing scanner support, so the pairing flow no longer assumes a camera.
- Em-unit image widths with an insert-time size picker in member bios.
- Image library attachments in boards posts.
- Custom color picker for poll options.

### Changed
- Performance pass for large systems: batched member and import queries, optimized group and search surfaces, lazy-loaded fronting history rows, optimistic custom-field reorders, and streamlined picker loading states.
- Bulk-delete coalescing. Group and field clears coalesce into batched tombstones on both sides of the wire (via prism-sync v0.12.0 `coalesce bulk deletes`), so the previous per-row push storm no longer starves sync receive on the other device.
- Sync push pacing. The sync engine caps push per cycle and re-arms to drain the backlog (via prism-sync v0.12.0 `cap push per cycle`); the app keeps sync status steady across mid-drain push continuations so the indicator doesn't flicker.
- Sync pull pages to head within a single sync cycle (via prism-sync v0.12.0), making receive feel steadier after a bulk change or large import.
- Button and surface treatments suppress InkWell overlays, splash, and hover conflicts; hover state drives through `AnimatedContainer` instead. Notes sidebar selection transitions snap immediately rather than crossfading.
- Compose toolbars (boards) stay readable on busy backgrounds.

### Fixed
- Sync setup is allowed after a previous reset, instead of needing a workaround.
- Sync preserves the relay group binding on disconnect, so reconnect resumes cleanly.
- Sync preserves member writes made during engine startup.
- Sync recovers quarantined member ages from the 0.11.0 free-text age migration.
- Sync preserves PluralKit fronter order through apply on paired devices.
- Sync no longer runs destructive cleanup on revoke conflicts.
- Oversized inline avatars and banners are re-normalized so they actually propagate to paired devices instead of silently failing the sync size cap.
- Keychain-unreadable recovery now leads with the action that actually works, rather than presenting a dead-end the user can't resolve.
- Fronting content centering survives narrow widths instead of crashing the layout.
- Markdown fences terminated with CRLF end markers now close properly, instead of leaving the fence open through end of input.
- Markdown `---` on its own line renders as a divider, not an empty heading.
- Markdown line parsing is hardened against several edge cases.
- Spoilers render correctly inside markdown tables.
- Partially-complete blockquote tables survive editing.
- Braille-spaced bio images survive markdown parsing.
- Remote markdown images are imported into the encrypted media library on paste.
- Image tags preserve their original case (case-insensitive lookup, case-preserving display).
- Image library snapshots stay alive across screen transitions.
- Zero-dimension images are guarded in the resize pipeline.
- Chat attachment deletes cascade to media.
- The media screen excludes GIFs from the still-image library view.
- Long group descriptions can expand the member header.
- The parent-group picker uses the full-screen searchable sheet.
- Member list sections honor the configured sort order.
- The display font toggle is honored when accessible fonts is on.
- Biometric probes wait for user opt-in rather than firing on launch.
- Database startup is gated until migrations complete.
- Outbound HTTP requests carry a descriptive User-Agent.
- Polls route through the new color system, no longer using the legacy swatch token.
- Shared chip backgrounds keep readable contrast across themes.
- Custom-field choice "Other" chips stay legible against the surface.
- Boards compose toolbar controls stay readable on busy backgrounds.
- Windows installer covers the VC++ runtime prerequisite, fixing first-launch crashes on clean Windows machines.
- macOS sideload signing is hardened so the Developer-ID DMG path stays valid.

### Internal
- New cross-device end-to-end sync test harness: Dart drives real Rust against a real local relay (consuming prism-sync v0.12.0's `read_field_value` FFI and spawnable test-relay). Coverage spans cross-device pairing convergence, level-1 false-revoke + resume recovery, LWW convergence, relay-outage recovery, pull-to-head pagination across multiple pages, device revocation, bidirectional sync, an incident regression, and an avatar-sync repro.
- Added large-system performance stress fixtures; stress data generator now checks all tables.
- Extended markdown fence and table parser edge-case coverage.
- Cleared the test failures that had been blocking the in-flight 0.11.3 cut; that work rolled into 0.12.0.
- prism-sync pin moves from v0.11.0 (`b99d64d`) to v0.12.0 (`00db70a`) for pull-to-head pagination, push-per-cycle capping, bulk-delete coalescing, the self-deregister prune-stranding fix, the quarantined-op churn drop, and the `read_field_value` FFI consumed by the new e2e harness.

## [0.11.2] - 2026-06-01

This patch release follows 0.11.1 with fixes for text/emoji presentation, PluralKit member identity cleanup, and desktop profile banner image picks. It keeps the 0.11.0 sync pin.

### Fixed
- Text variation selector fallback is now scoped so Prism preserves explicit emoji/text presentation without forcing unrelated characters through the fallback path.
- Emoji presentation is covered across additional member, custom-field, chat, markdown, and theme surfaces.
- Deleted PluralKit member identities are released during pairing/member apply flows, avoiding stale identity state after sync.
- Desktop profile banner image picks are normalized before storage, so PNGs and other desktop-picked images follow the same profile-header path as other platforms.

### Internal
- Added regression coverage for text presentation utilities, emoji presentation surfaces, deleted PluralKit member identity release, and desktop profile banner normalization.
- prism-sync remains pinned to v0.11.0 (`b99d64d`); no new sync tag is needed for this app patch release.

## [0.11.1] - 2026-06-01

This patch release tightens Prism's post-0.11.0 markdown, media, member-profile, and sync behavior. It keeps the 0.11.0 sync pin and focuses on fixes for bio-image layout, markdown table editing, local-only images, PluralKit group replay, blockquote spacing, and text variation rendering.

### Fixed
- Local-only media uploads can now be queued without sync metadata, so images created before or outside sync setup no longer fail the upload path.
- Bio images now keep a visible gutter in profile markdown layouts, including image-heavy tables.
- The markdown table insert button now matches the editor toolbar's button sizing.
- PluralKit group-entry replay now batches sync work more efficiently and has regression coverage for large replays.
- Markdown preserves blank lines inside blockquotes more faithfully.
- Text variation selectors are honored in chat and shared markdown rendering, preventing emoji/text presentation from being normalized away.

### Internal
- Added regression coverage for local media upload queueing, bio-image layout gutters, markdown table button sizing, PluralKit group-entry replay batching, blockquote blank-line preservation, and text variation selector rendering.
- prism-sync remains pinned to v0.11.0 (`b99d64d`); no new sync tag is needed for this app patch release.

## [0.11.0] - 2026-05-31

This release adds Prism's encrypted bio-image system: images can live in the encrypted media store, be inserted into member bios and long-text markdown surfaces, render on profiles, and be managed from a tag-based media library. It also expands Simply Plural import, improves markdown editing, and includes a broad set of sync, fronting, onboarding, and custom-field fixes.

### Added
- Encrypted bio images. Member bios and long-text editors now have image insertion, tagged library lookup, encrypted storage, markdown rendering, and profile layout support for inline/image-table bios.
- Tag-based media library in Settings, including add-by-file/URL, tag editing, usage scanning, reference rewriting, copy-markdown actions, and in-place image replacement.
- Simply Plural bio-image import. Prism can import referenced SP bio/profile images into encrypted media and rewrite imported bios to local image tags.
- Library images in chat and the shared image viewer, with markdown previews that strip image markers cleanly for conversation lists.
- Insert-table button for long-text editors, plus Prism markdown table parsing/rendering tuned for bio image layouts.
- Member creation dates: creation date picker, subtle profile footer, Simply Plural ObjectId backfill, import/export support, and PluralKit `createdAt` pull/backfill.
- Full-screen searchable Manage Groups sheet and a show/hide-groups toggle in member list view settings.
- Composer default member preference for chat and boards, and current fronters float to the top of member pickers.
- Spoiler rendering on all markdown surfaces and `[label](url)` links in short-text custom fields, with launch-safe URL handling.

### Changed
- Member `age` migrated from integer to free-text string, with old-client numeric sync coercion and full migration/export coverage.
- Media attachments now sync `member_id` and `tag`, enabling bio media and library rows to converge across paired devices.
- Markdown rendering preserves blank lines more faithfully across shared/profile surfaces, including image markdown.
- Simply Plural onboarding/import progress states now use clearer labels and localized copy.

### Fixed
- Sync resume now self-heals from disconnect-like failures and requires confirmed revoke before wiping local sync state; Rust panic details can be surfaced through the new sync panic diagnostic hook.
- Fronting history repairs collapse duplicate open or overlapping sessions, prevent duplicate same-member fronts, and dedupe current fronters by member to avoid duplicate-key crashes.
- Sleep end action stays visible, reminder suppression windows are honored, and quick-switch correction behavior is restored.
- Image-heavy markdown tables no longer crash layout, and choice "Other" inputs wrap instead of overflowing.
- Custom field ordering is stable when duplicate order values exist; newly created fields and members append predictably.
- Member profile sections now respect feature flags, long chip labels wrap, buttons cap expanded touch width, and date pickers clamp out-of-range initial dates.
- Onboarding handles encrypted Simply Plural chat imports and no longer shows blank import progress states.
- Settings media usage scans are guarded after disposal.

### Internal
- prism-sync pin moves from v0.10.1 (`7759293`) to v0.11.0 (`b99d64d`) for cross-platform WebP image encoding, FFI panic capture, relay snapshot idempotency, and registry verification hardening.
- Added regression coverage across bio image parsing/layout/rendering, media repository replacement, tag reference rewriting and usage scanning, markdown tables, blank-line preservation, age migration/coercion, fronting repair, onboarding import progress, and sync resume recovery.

## [0.10.1] - 2026-05-28

A polish release building on the 0.10.0 custom-fields rewrite: multi-color slider gradients, a per-type show/hide-title toggle, and a compact/stacked layout choice for scale fields, plus import-reliability fixes (a Simply Plural avatar-zip out-of-memory crash, grouped import warnings) and a longer list of statistics, sync, and profile-rendering fixes.

### Added
- Multi-color slider gradients. The custom gradient editor is now a reorderable row of swatch cards supporting 2-6 colors (tap a circle to edit, drag the handle below it to reorder, tap the corner badge to remove), and labeled sliders render an N-color HSL gradient across the interactive track, the mini track, and the static profile slider from one shared seam. Custom colors survive previewing a built-in preset and returning to Custom. Stored via the forward-compatible config codec — no schema change.
- Show/hide title toggle on every custom field type. Text, color, date, and long-text fields gained a real typeConfig codec so the per-field `hideTitleOnProfile` toggle now works uniformly across all field types; turning it off renders the field value-only and fills the card width, and a child inside a group respects its own toggle independently of the group's.
- Compact / Stacked / Auto layout choice for scale fields, set in the field editor, with a soft suggestion to switch to stacked past 5 steps. `Auto` resolves to a type-aware default (scale compact, slider stacked).
- Clear button for the slider editor, so a slider value can be returned to "not set".
- Grouped Simply Plural import warnings. Import warnings are now bucketed into a categorized summary (avatars, missing references, custom fronts, etc.) on both the migration screen and the first-run onboarding import step, instead of a flat list.

### Changed
- Statistics "All" range now starts at your earliest real session instead of a fixed 10-year lookback, so the gap/untracked-time insight no longer reports ~2000 days of phantom untracked time before your first record. The range self-corrects as sessions are imported or deleted, and the custom date picker covers pre-2020 imports.
- The app shell stays redacted behind the password gate: shell routes are not built until PIN state resolves and the sync password gate clears. Sync status listeners stay alive so revoke and auth-failure cleanup still run while content is redacted.
- Onboarding snapshot restore now shows progress (uses the reshaped prism-sync bootstrap event as the restore denominator).
- Scale display boxes shrunk from 48dp to 32dp so a 5-step scale fits a narrow phone without wrapping; in-group and standalone short-text/scale fields now read left-aligned consistently.

### Fixed
- Prevent an out-of-memory crash when importing a Simply Plural avatar ZIP. The file picker no longer serializes the whole file through the platform channel (dropping `withData` on every platform except web), the ZIP decode + image normalize loop runs on a worker isolate so large systems can't ANR, and a header-only pixel-count probe (24 MP cap) guards the decode against oversized images.
- Crop desktop member profile images before storage instead of storing them full-size.
- Refresh cached PluralKit avatars when they change at the source.
- Discard zero-length PluralKit switch rows.
- Statistics "All" selection is now synchronous, so a newer range-chip tap can't be clobbered by an async race.
- Slider fixes: editor gradient preview matches the rendered track (both sample the same HSL stops and honor `centerHex`); the slider center label gets an equal-thirds range instead of a 1:2:1 split; an unedited pre-migration slider field no longer reads dirty on open; guard the swatch add-flow against a RangeError and single-stop NaN; render profile sliders statically; keep presets authoritative; drop a post-commit `setState` and fix a slider commit race.
- Custom fields profile rendering: drop empty groups from the layout (no doubled spacing), fill the card width for hidden-title fields, unify field/group card corner radius with the rest of the profile, order profile choice chips by settings, localize the editor's "Display" section header, and use the color-picker dialog for choice and color selectors.
- Preserve forward-compat extras when saving choice config (was rebuilding from scratch and dropping the `extra` map and the incoming `hideTitleOnProfile`); clear stale `type_config_json` to NULL when a hidden-title legacy field is reverted to default instead of leaving stale JSON to sync.
- Windows installer no longer trips over hidden install locks.

### Internal
- prism-sync pin moves from v0.10.0 (`c950e03`) to v0.10.1 for the reshaped snapshot-bootstrap event consumed by the restore-progress indicator.
- Fastlane: `:internal` lanes renamed to `:beta` and reconfigured to distribute straight to the closed external beta channel (TestFlight external testers, Play Store beta track); beta lanes read the shipping note from the release-notes file's `store_note` frontmatter (validated ≤500 chars before building); iOS/macOS Info.plist declare `ITSAppUsesNonExemptEncryption = false` to match the App Store Connect export compliance declaration; new macOS Developer-ID sideload DMG lane (signed, hardened-runtime, notarized, stapled, gatekeeper-asserted).
- CI stages matching prism-sync crates on Windows.
- Added forward-compat regression tests for the new TextConfig / ColorConfig / DateConfig / LongTextConfig variants and a `SliderEditState` pure-Dart state model.

## [0.10.0] - 2026-05-26

This release lands a rewritten custom-fields system with new Choice, Group, Scale, and Slider field types and a registry-based architecture that makes future field types additive. It also includes phrase + PIN verification on pairing, broader Simply Plural import compatibility, per-field CRDT patches across the remaining sync repos, and a longer list of chat, fronting, member, and settings improvements.

### Added
- Choice custom fields. Single- or multi-select with a curated color palette, optional "Other" with inline text, and stable option IDs so renaming an option never invalidates a member's value. Deleted options stay visible on members who had selected them.
- Group custom fields. Group container with optional title (or pure visual grouping when the title is hidden), card chrome on member profiles, depth-1 cap (no groups inside groups), drag reorder within a group, and a three-action delete dialog (Cancel / Delete them too / Promote to top level).
- Scale custom fields. Emoji palette (or any custom emoji), 2-10 steps, soft warning when steps exceed 7.
- Slider custom fields. Two modes set at creation: a labeled spectrum with a gradient (17 presets across identity, palette, mood intensity, temperature, and neutral, or fully custom anchor colors via the color picker) or a numeric scale with min/max/step/unit/ticks. Thumb and value indicator are glass-styled and tint with the gradient at the current position; numeric mode paints the value inside the thumb.
- Custom field registry + forward-compatible config codec. Unknown future field types and config keys round-trip byte-equal in storage and on the wire, so older builds will not corrupt fields they cannot render.
- Custom Fields row on the Reset Data screen, with the same CRDT tombstone discipline as the other reset categories.
- Long-press menu on the Custom Fields settings list plus Move-into / Move-out / Move-to actions on the field detail screen.
- Phrase + PIN verification for pairing and saved backups. Pairing pre-flights the credential locally before committing to the sync chain, and Settings can verify a saved backup phrase + PIN without performing a restore.
- Camera-less pairing fallback. The joiner phone exposes a "Copy pairing code" button beneath the QR; the initiator desktop offers a "No camera? Paste a code instead" link that swaps the viewfinder for a multi-line paste field. Pasted text is parsed defensively — long base64-shaped neighbors like PGP signatures and hex hashes are rejected via structural validation. Unblocks pairing for Windows desktops with no camera.
- Member edit sheet: proxy tags and custom fields now collapse to tappable summary rows that slide into in-sheet detail views, so long member forms no longer scroll past those sections to reach the rest of the form.
- Manage PluralKit links screen. Reached from PluralKit settings; lists members in three sections (Synced, Excluded, Unresolved) and offers Refresh from PluralKit, "Add link to existing member" (a two-step search-driven flow), and per-row Exclude / Resume / Link actions. Distinguishes a PluralKit fetch failure from being offline.
- PluralKit section on the member edit sheet. Visible whenever the member has PK fields set, has been excluded from PluralKit sync, or PluralKit is paired with push enabled. Shows the link state and exposes Exclude / Resume / Link from inside the sheet.
- PluralKit link recovery for members with unresolved PK fields. Members imported from Simply Plural can inherit pkId values that don't resolve in your PluralKit system; those locals are now selectable in PluralKit Link rows again (with a muted caption explaining), and applying a mapping pushes them as new instead of failing a PATCH against a missing id.
- Change link action on Manage PluralKit links. The Synced row now has a Change link button so you can re-point a local at a different PluralKit member without excluding and re-linking. A confirm dialog names both the current and the new PK member before applying.
- iOS edge swipe-back works in the new in-sheet detail views (proxy tags, custom fields, PluralKit).
- Startup orphan-media reconciler. If a reset crashes between the database row delete and the encrypted media file unlink, the stranded `.enc` files were stuck on disk forever. Prism now sweeps `prism_media/` on startup and deletes encrypted media files that no longer have a row claiming them (including soft-deleted rows, so sync-pending tombstones still keep their file). Best-effort, per-file try/catch, never blocks startup. Behind a kill switch.
- Reminder suppress-window preference under Fronting reminders, so reminders stay quiet for a configurable window after a recent switch.
- Change message author from the chat long-press menu.
- Small text in chat. Discord-style `-# small text` lines render at reduced size, and the same MarkdownText surface supports them across Prism.
- Search member groups by name in the members search, plus expanded shared search terms.
- Hide total member count locally as a privacy preference.
- Synced preference storage primitive used by future per-member and per-system preferences.

### Changed
- Custom field value edits stage locally and commit when you save the member, instead of persisting on every interaction (focus blur, chip tap, slider drag-end). Cancelling a member edit now reaches the discard confirmation, and dismissing without saving drops the staged values cleanly. Choice's in-flight Other-field typing is included in the dirty check.
- Bulk save of staged custom-field edits is best-effort. If one field's save fails, the member row update and the remaining fields still go through; the failed field stays dirty so tapping Save again retries it. A toast names the failed field, or reports the count when several fail.
- If the member edit sheet's form validation fails (e.g. empty name) while custom-field edits are staged, a toast names that the staged edits are still pending and will commit on the next successful save.
- PluralKit-excluded members are now locked down at the repository layer: stale full-domain writes to an excluded member can't silently re-enable sync or overwrite its PluralKit identity columns. Four intent-explicit repository methods (applyPluralKitLink, recordPluralKitIdentity, excludePluralKitSync, resumePluralKitSync) cover the legitimate mutations. Failures route through a localized error toast instead of leaking raw English platform text.
- Custom field type picker in the create/edit sheet is registry-driven. Edit mode only shows the chips you can switch to (short text - long text) and locks the rest.
- Custom field updates emit per-field patches instead of full-row updates. The remaining repos that still re-emitted the full row on edit (across members, conversations, posts, polls, reminders, friends, sessions, habits, and more) now diff against the pre-write row and emit only the changed columns. The per-field CRDT in prism-sync gives each column its own clock, so emitting unchanged columns was clobbering peer edits on those columns.
- Member-groups updates no longer carry `is_deleted` in their sync emit, so a concurrent local edit cannot resurrect a group a peer just deleted. Member-group-entries follow the same rule: the PluralKit groups importer's reconcile no longer writes the delete flag on the revive branch.
- PluralKit settings reorganized: Import from PluralKit and Sync recent stay as primary buttons; Recover history from pk;export, Map new members, and Manage member links collapse into one section card of list rows.
- PluralKit card on the member edit sheet now sits at the bottom of the Settings section instead of above "About."
- In-sheet detail-view animations smoothed out — slide duration and curve tightened, and each transition is exactly one screen width regardless of which detail you're moving to or from.
- Inline "Custom fields" header dropped from the in-sheet custom-fields editor; the detail view's top bar already shows the section name.
- Inline action buttons in Manage PluralKit links (Exclude, Resume, Link, Change link) now render at compact density so paired rows match visually.
- Custom field rename-to-same-name and move-to-current-parent now short-circuit instead of emitting a sync update. Without this, a no-op write was stamping a fresh per-field clock and could overwrite a peer's concurrent edit to the same column.
- Unknown future custom-field config keys, including new keys inside Choice options, round-trip byte-equal in storage and on the wire. The codec emits unknown extras in canonical alphabetical order so re-encoding is deterministic across builds.
- Slider editor uses the real color picker for "Custom" gradient anchors, exposes the center anchor color even when no center label is set, and the scale editor exposes "Custom emoji" as a first-class button rather than an Advanced disclosure.
- Slider snap-to-positions defaults off for new labeled sliders, and the show-tick-marks toggle is now wired to actual divisions on both editor and display.
- Slider gradient preset library reworked: identity (renamed from gender expression, recolored to break the pink/blue stereotype), palette (new category, 6 presets), mood intensity (now includes the soft/hard pairing), temperature, and neutral. Total 17 presets across 5 categories.
- Standalone slider (outside a group) now uses the stacked group-style layout with a small bold header above the full-width track instead of being squeezed into the compact value column. Anchor labels sit directly under the visible track endpoints.
- Quick Front shows all current fronters, with a scroll chevron and edge fade when the list overflows.
- Period delete in fronting opens the same strategy dialog as session delete, so the choice between hide-only and hide-and-data is consistent.
- Ending an always-fronting session asks for confirmation.
- DM list tiles and chat search previews strip raw markdown markers so previews read as plain text.
- Empty avatar emoji slots show a member-color fallback.
- Member profile banner action labels are clearer.
- Theme palette surface colors are enriched so light and dark palette surfaces feel less flat.
- Reorderable lists in the four screens that already drew a custom drag handle (custom fields, groups, system management, navigation layout) no longer also draw the default desktop handle next to it.

### Fixed
- Custom field choice picker preview rendered raw JSON for "Members who filled this field" — it now resolves to human-readable labels. The compact widget Other chip is restored. Full a11y semantics on choice chips.
- Custom field Other chip opens its text field on the first tap. The empty-other round-trip was silently dropped before.
- Custom field group children render with consistent labels, side-by-side compact layout for short types, and quieter chrome (no double labels, no duplicate registry icons).
- Custom field detail screen icon and type label dispatch through the registry, so scale, slider, and group fields no longer fall back to a "Short text" label.
- Standalone slider rendering: a slider outside a group no longer shows its field name twice (once in the row's left column and once above the slider), and read-only numeric sliders now show their current value as a real Text widget instead of relying on the value-indicator popup that Flutter skips for read-only sliders.
- Custom field reset has no race window — IDs are captured inside the same transaction as the bulk tombstone update, and the Reset Data row stays disabled until the loaded provider has resolved.
- Chat reset captures the snapshot of `media_id` values inside the same transaction as the bulk-DELETE on `media_attachments`, so a sync-inbound row that lands between the snapshot and the delete can't leave its encrypted `.enc` file stranded on disk.
- Custom-field editor state is preserved across navigating into and out of the in-sheet detail view. A widget-tree shape change in the visibility toggle was previously destroying and rebuilding every editor descendant on every nav, taking staged in-flight edits with it.
- Change-author popup on a chat message auto-detects direction based on available space. Messages near the bottom of the chat used to collapse the popup to about one row tall; it now opens upward when there's more room above.
- Custom-field sync apply normalizes invalid `parent_field_id` values. A buggy or malicious peer can no longer plant grandchildren or self-cycles by writing an invalid parent reference through sync; depth-1 violations and self-cycles are silently normalized to null on apply.
- Unsaved-changes guard no longer leaves modal sheets stuck after a Discard confirmation. Cancelling a member edit no longer persists dirty in-flight text from custom field inputs.
- Auth no longer relocks Prism after a successful Face ID unlock.
- Changing the sync PIN no longer resets the app unlock PIN.
- PluralKit group entries that arrived before their parent group was materialized are now recovered on the next sync pass.
- Sync pairing separates the disconnect and replace flows so reconfiguring a paired device cannot accidentally orphan registry state.
- Simply Plural import tolerates more legacy export shapes: Firebase Timestamp values in date fields, ARGB and short-hex color encodings, pre-v3 custom field definitions, the legacy fronters collection, non-standard maps in `member.info`, extended fallback chain for note dates, and front rows missing `startTime`. SP mention tokens are rewritten into Prism chat mentions.
- Chat preserves send order for messages that share the same wall-clock second.
- Habit notifications use one-shot scheduling so iOS honors `notBefore` correctly.
- Member-reset and chat-reset cleanup is more thorough. Member reset now also clears `member_profile_preference_values`, nulls dangling member references, and clears every member-id column. Chat reset clears `media_attachments` and orphan media files.
- Records can clear emojis without leaving a stale value.
- Mobile bottom nav stays hidden on subroutes that have their own bottom UI.
- Dialog actions stay visible when the dialog body overflows.
- Stack view banner actions on the members list lay out without overlapping at large text sizes.
- Imports dedup polls, options, and votes against existing tombstones.
- Onboarding completion persists reliably through the new per-field settings update path, so finishing onboarding can't be undone by a later settings write.

## [0.9.4] - 2026-05-22

This patch release fixes Simply Plural import handling for current exports,
preserves export compatibility, and includes the post-0.9.3 chat, navigation,
database, theme, member color, and Windows packaging fixes.

### Added
- Windows release builds now include installer packaging with clearer artifact
  names.

### Changed
- Windows installer metadata now carries the correct app version.

### Fixed
- Prism exports preserve backup model fields needed for reliable restore
  compatibility.
- Navigation now passes explicit branch targets so shell-route jumps land in the
  intended tab.
- Database writes tolerate transient SQLite locks instead of failing immediately.
- Everyone chats allow Unknown where legacy all-member conversations need it.
- Chat setup no longer creates duplicate default conversations.
- Neutral theme palettes keep their accent colors monochrome.
- Member profiles honor manually chosen accent colors.
- Simply Plural chat imports no longer warn about encrypted chats when short
  plaintext messages such as "test" happen to look like base64 tokens.

## [0.9.3] - 2026-05-20

This patch release hardens Android secure-storage recovery after reports of Prism
databases surviving while secure-storage slots and Keystore aliases disappeared.
Build 9302 adds a follow-up fix for clean Android installs that import data
before the first app restart. Build 9303 adds sync database repair and pairing
registry fixes for imported or newly paired devices.

### Changed
- Android reset recovery now asks the OS to clear app data before clearing Prism's
  native secure-storage state. If the OS rejects the request, Prism falls back
  through the normal local wipe path so database files are removed before native
  keys.
- Database-key writes are now durable and read-back verified before Prism trusts
  them for encrypted database startup.
- Android fresh-install detection now treats native secure-storage residue as an
  anomaly, but leaves secure storage untouched on clean installs.
- Android secure-storage algorithm migration now fails closed instead of running
  backup migration when current encrypted data is missing its algorithm markers.
- The sync secure-store bridge and device-pairing fallback storage now route
  through Prism's classified secure-storage wrappers.
- The in-app crypto storage diagnostic screen is now read-only; destructive
  fault-injection controls were removed from app builds.
- Prism initializes the Rust sync layer before sync database probes so startup
  verifies `prism_sync.db` with the same encrypted store used in the app.
- Device pairing now advances signed registry snapshots with the relay registry
  so existing devices trust newly paired devices after epoch changes.

### Fixed
- Android secure-storage unwrap, migration, and null-cipher failures are
  classified into recovery paths instead of leaking as raw platform errors.
- Native reset key cleanup refuses to clear secure-storage keys while Prism
  database files still exist unless the caller explicitly forces it.
- Clean Android installs no longer clear Flutter Secure Storage configuration
  during onboarding, which could make the next launch delete imported database
  keys as failed legacy migration entries.
- Native key cleanup after a local wipe now waits for Flutter Secure Storage
  cleanup to succeed so a later boot can still detect secure-storage residue.
- Diagnostics now include native secure-storage and Keystore state to distinguish
  fully empty secure storage from per-slot key loss.
- Everyone conversations now treat active implicit members consistently for
  message actions, departed-member state, and broad mention recipient counts.
- Sync setup now discards stale unpaired `prism_sync.db` files instead of
  blocking setup with "Sync database needs repair" after import and restart.
- Restarting after sync setup no longer loses paired state when the sync
  database is healthy but older key slots or pairing state are stale.
- Pairing additional devices after revokes or epoch rotations no longer leaves
  existing devices rejecting outbound changes from the new device.
- Export sharing on iPad now opens from the tapped Share button, and Android
  share targets no longer mark an export complete until the file has been saved
  through the platform save picker.

## [0.9.2] - 2026-05-20

This patch release strengthens secure-storage recovery on Android and iOS, adds recovery diagnostics, and finishes the group customization work that missed the 0.9.1 patch.

### Added
- Groups can now have a photo / avatar (mirrors the member avatar pattern).
- Groups now use the same freeform color picker as member profiles.
- Group descriptions now open a full-screen markdown editor (matches member bio).
- Prism now probes database keys before opening encrypted databases, then injects a verified startup key into the database open path.
- Recovery UI now offers retry, re-pairing when available, reset, and diagnostic report export when secure storage is unreadable.
- Diagnostic reports capture secure-storage slot outcomes, database probe states, repair-pending transitions, runtime key state, and app build metadata.

### Notes
- Each group avatar is stored as a ~256KB JPEG locally. 50 groups with photos ≈ 13MB extra storage.

### Changed
- Android biometric secure storage now uses an isolated storage namespace, and biometric cleanup clears that namespace without touching Prism's normal secure storage.
- Full reset and fresh-install cleanup retry recoverable secure-storage repairs on each boot until write-back succeeds.
- Sync pairing state now survives offline restarts while pairing is pending.

### Fixed
- Secure-storage cipher failures are classified as recoverable instead of surfacing raw platform exceptions to user-facing widgets.
- App database and sync database startup can recover from readable fallback key slots, including older installs where app and sync keys had converged.
- Secure-storage writers refuse divergent key values while repair is pending, and staging key rotation stays blocked until the repair flag clears.
- Sync actions route through guarded recovery paths so unreadable stored keys fail into recovery instead of crashing the sync flow.

## [0.9.1] - 2026-05-18

This patch release fixes sync restore edge cases found after 0.9.0.

### Fixed
- Runtime data encryption key restore is more resilient when the platform key store reports transient failures, including Android device-lock and secure-element timing races.
- Sync startup preserves recoverable runtime key snapshots instead of discarding them after non-terminal unwrap failures, so Prism can retry cleanly on the next launch.
- Runtime key restore diagnostics now include platform retry metadata to make future sync recovery issues easier to identify.

## [0.9.0] - 2026-05-18

This release adds Linux and Windows desktop builds alongside macOS, a new palette appearance system with accessible font choices, manual group member ordering with a Groups navigation tab, safer group chat privacy controls, custom field detail pages, multi-member wake-up, native file import/export handoffs, faster Simply Plural imports, and stronger reset/sync recovery.

### Added
- Linux and Windows desktop builds. The macOS desktop build now has Linux x64 and Windows x64 companions, built and uploaded as release artifacts. Linux ARM64 is in progress.
- Desktop PIN entry now accepts physical keyboard input on all six PIN screens, sizes the numpad sensibly on wide windows, and the mnemonic recovery field accepts suggestion-chip clicks while focused.
- Palette appearance controls in Settings -> Appearance: pick a source color, choose how Material 3 generates the surrounding scheme, and persist the choice across devices. Surface tint and dynamic palette controls round it out.
- Two accessible font choices in Settings -> Appearance: Atkinson Hyperlegible and Lexend.
- Group member ordering. Each group has a Sort by menu with Manual, Name, Display order, and Date added options. Dragging a member switches the group to Manual automatically, and the ordering persists and converges across devices.
- Groups as an optional top-level navigation tab. Enable it in Navigation settings to promote Groups into your primary nav alongside Members.
- Owner transfer for group chats. Conversation info now has a Transfer ownership action that opens a member picker, and the action is gated to the current front so only a member who is fronting can hand the conversation off.
- Everyone group chats and admin moderation. Group chats can include all active members implicitly, and admins can view and moderate group chats without becoming participants.
- Broadcast mentions in chat. The mention picker now offers a broadcast option that mentions every participant in the conversation.
- Multi-member wake-up. Waking the body now lets you start multiple co-fronters in one action instead of having to wake one and then add the rest.
- Custom field detail pages. Settings now lets you open a custom field, see who has filled it in, edit the field, and delete it from one screen.
- A PluralKit Sleep sync behavior setting controls whether Prism's Sleep transitions are mirrored to PluralKit, kept local, or only push when starting sleep.
- Native import and export handoffs. Picking a file and saving exports now go through the platform document picker and Save to Files / Files app on iOS and Android.
- Member birthday and custom date pickers cover the full 0001-9999 range so historical and fictional members are not blocked by an arbitrary 1900 floor.

### Changed
- The members list scrolls to the top after a re-sort so the new first row is not hidden.
- Group sort menus are consolidated into a single overflow menu with consistent labels and ordering.
- Photo picker on iOS routes images through ImageIO before the cropper, so modern iPhone HEICs no longer break the crop screen.
- Wake-up fronter choices respect recent sleep history and do not suggest members who were already awake during the sleep window.
- Simply Plural member matching now appears only when it is useful for an existing Prism system. Onboarding imports skip that detour and go straight through.
- Sync setup gates the settings entry behind a fully persisted device identity, so a half-saved identity cannot lead to a confusing in-progress state.
- The Sync settings handle restores before device setup so the post-setup screen has the right context.
- Chat defaults the speaking member to the most recent fronter when that context is available.
- Desktop builds use Prism's app name, window title, and icon more consistently across Linux, Windows, and macOS.
- Accent-color warnings and group color rows are clearer about which color they are showing.

### Fixed
- Desktop runtime data encryption key is now wrapped at rest using the OS keychain, matching mobile behavior.
- PluralKit live current rows are adopted into existing sessions instead of creating duplicate ones.
- PluralKit proxy tag pushes no longer clear remote tags during unrelated edits; destructive tag changes route through the destructive-sync confirmation.
- PluralKit auto-poll gate state is logged to the sync activity log so unexpected pauses are visible.
- Sync setup recovers from keychain snapshot failures during pairing instead of leaving a partial setup state.
- Full app reset clears app files, secure storage, native keys, media cache, and stale restart state more reliably. If a reset or fresh-install cleanup needs recovery, Prism now opens a small recovery flow instead of booting into a half-cleared app.
- Chat mentions-only unread badges settle on the correct count instead of flickering during rebuilds.
- Chat link labels with three or more words no longer render duplicated trailing text.
- Chat ownership, actor, and Unknown-member checks are stricter across direct messages, group mutations, and transfer flows.
- Edit-only group chat controls stay hidden until you enter edit mode.
- Existing Simply Plural group chats imported before the new group privacy model stay visible after upgrade without turning DMs into public group chats.
- Habit completion edits no longer schedule or cancel notifications based on past-date logs.
- New notes default to a current fronter as the author when one is set, instead of an arbitrary first member.
- Fronting session detail banner no longer shows a stray surface border under the image, and the Quick Front label no longer clips on long member names.
- The export ready-to-save row drops a redundant close button.
- The Onboarding sync device step is readable in light mode.
- Settings color picker no longer overflows narrow widths, and Appearance updates the ignored-appearance preview live.
- Onboarding theme-aware colors apply consistently across light, dark, and system modes.
- Member bio markdown defaults are repaired.
- Encrypted Simply Plural chat exports surface a warning before import instead of failing silently.
- Member groups perform better at scale: group detail prunes per-entry focus nodes on membership changes instead of on every build, so very large groups no longer drop frames while scrolling or dragging.

## [0.8.4] - 2026-05-13

This release focuses on sync recovery, PluralKit setup and visibility, deeper group nesting, and privacy hardening for the next beta build.

### Added
- Device pairing now recovers when your wrapped device key is missing from the sync chain: Prism prompts you to re-confirm your PIN and recovery phrase before pairing instead of failing silently.
- Sync now surfaces quarantined batch warnings and includes a repair action for recoverable oversized batches.
- PluralKit imports now show per-member progress and post-apply status, with a warning before applying destructive remote changes.
- PluralKit setup is now direction-first: you confirm push/pull intent before member mapping, and reconnecting the same system preserves your previous direction.
- A Who's fronting? sheet surfaces PluralKit fronters and is fully localized.
- New members get a PluralKit push confirmation dialog at creation plus a local-only banner, so you can choose what to push and what to keep local.
- Settings now include a PluralKit sync debug log and a Screen Privacy toggle for hiding app contents in app switchers and screen capture surfaces.
- Group nesting now supports up to depth 6 in sections view with tighter indents, and any non-descendant group can be a parent. Breadcrumbs front-truncate gracefully on deep trees.
- Chat now shows unread badges on DM and group chat segments.
- Boards scroll-paginate across public, inbox, and member boards.
- Custom fields can be switched between short and long text in edit mode.
- Member bios default to markdown on, with a global settings toggle to override.

### Changed
- Simply Plural member imports now use an explicit mapping flow before applying imported members.
- Pull-only PluralKit sync now refreshes member fields while preserving the local-only sync boundary.
- Members list sorts by total fronting duration rather than session count.
- Time displays across the app honor your 12/24-hour preference consistently.

### Fixed
- Devices with a missing wrapped device key are marked as needing rewrap, and pairing is blocked until recovery has completed.
- iOS and Android screen privacy handling is more reliable, including stale Activity cases on Android.
- iOS Screen Privacy no longer crashes the app when iOS toggles system appearance (dark/light mode), including from Control Center.
- Deleted or tombstoned members are removed from groups and hidden from UI surfaces.
- Always-fronting sessions, PluralKit live-front notices, and PluralKit failure messages behave more predictably.
- PluralKit empty-state, one-shot push reuse, and SP-import handoff no longer silently block mapping pushes.
- Sync tolerates non-finite numeric fields during pairing apply instead of failing.
- Sleep no longer counts as untracked gap time in stats, and Fronting and Sleep history lists stay mounted across pagination.
- Chat keeps keyboard focus after sending, avoids avatar flicker during PluralKit sync, renders blockquotes consistently, and keeps the speaking picker menu above the bar when the keyboard rises.
- iOS keyboard handling: full-screen sheets shrink above the keyboard and PrismDialog shifts up instead of being covered.
- Onboarding PIN keypad and PluralKit Link members no longer break at large text scales.
- In-app image saves stop aliasing, theme stops leaking the Material 3 default surface color, and the members list scrolls to top after re-sort so the new first row isn't hidden.
- Custom-field display orders update in bulk on reorder, and Notes give the last card clearance past the nav bar gradient.

## [0.8.3] - 2026-05-10

This release focuses on PluralKit control, safer import/sync recovery paths, and a few beta rough edges that could leave the app in a confusing state.

### Added
- PluralKit sync now has a mode picker: Full Sync for regular profile/history sync, or Live Fronts Only for systems that only want Prism to record new PluralKit front changes while leaving older history, profiles, groups, and system data alone.

### Changed
- PluralKit setup now keeps sync mode, sync direction, auto-sync, manual sync, and member mapping controls together in the main setup screen.

### Fixed
- Sync setup no longer treats a partially-saved device identity as paired after an interrupted setup, so affected devices land back in a recoverable unpaired state.
- Android biometric app-lock prompts work again.
- Simply Plural imports no longer collide with Prism's Unknown placeholder member when re-importing or importing over existing local data.
- Add Front no longer shows Prism's persisted Unknown placeholder as a regular selectable member.
- PluralKit imports respect members you chose to skip during mapping.
- Export now only marks a backup complete after the share sheet reports success; dismissing or failing the share keeps the export ready so you can try again.
- Open sheets now follow system light/dark theme changes instead of keeping stale colors until reopened.
- Habit rows, chips, and related surfaces honor angular shape settings more consistently.

## [0.8.2] - 2026-05-09

This release smooths out fronting, chat, navigation, and sync flows after 0.8.1. It adds clearer current-session context, reduces noisy sync feedback, and fixes several edge cases around orphaned chat data, member cleanup, and markdown bios.

### Added
- Fronting history now shows a current-session chip for sessions that are still active.

### Changed
- Quick Front now labels hold actions more clearly and updates its hint when member changes affect who can be fronted.
- Sync setup now allows first-device registration when an attestation proof is not available.

### Fixed
- Retryable sync errors no longer show noisy user-facing toasts.
- Board posts, habit detail, member detail, and fronting history navigation preserve their detail back stacks more reliably.
- Chat restores the Unknown author option where it is needed, including orphaned imports and existing conversations.
- Orphaned direct messages stay visible but read-only instead of allowing edits that cannot be attributed safely.
- Markdown bios preserve indentation and nested formatting more accurately.
- Member deletion cleanup now removes stale references from fronting defaults and related member settings.
- PluralKit imports preserve the remote member name in Prism's local name field while storing PluralKit display names separately.
- Image avatars no longer draw the glass highlight overlay over the saved photo.

## [0.8.1] - 2026-05-09

### Added
- Chat now has separate Direct Messages and Group Chats tabs, and opens to Group Chats by default.
- Chat, Boards, fronting setup, Quick Front, wake-up, post author, and PluralKit mapping flows now use searchable member pickers in more places.
- Habits now let you edit or delete individual completion records from a long-press menu.
- Habit detail now has a Log Missed Completion action that opens the completion sheet on a past date by default.
- Simply Plural import can apply avatars from exported avatar ZIP files after JSON import.
- PluralKit sync can push local group membership additions and removals back to PluralKit when bidirectional group sync is enabled.
- Linked members now have a separate PluralKit Display Name field, so Prism's local Name and Full Name are not overloaded with PluralKit's `display_name`.

### Changed
- The Chat top bar now has a searchable member selector for choosing who is speaking.
- Boards member filtering and post author selection now use the shared member selector and can reach all visible members.
- Group detail actions now live in the overflow menu, leaving more room in the header.
- Chat category assignment now uses a compact dialog instead of a bottom sheet.
- More overflow and popup menus use the shared Prism popup behavior, including automatic dismissal on navigation.
- Light mode contrast, accent rendering, buttons, surfaces, and per-member profile accents have been tightened for readability.
- Sync setup now hides the relay registration token field until a custom relay URL is entered.
- Starting several co-fronters at once now applies the fronting changes in one batch.
- PluralKit co-fronter pushes now send the full active fronter set as a multi-member switch.
- PluralKit member creation now seeds the remote name from Full Name when available, while existing local Name and Full Name stay Prism-local.

### Fixed
- Chat no longer gets stuck behind stale DM overlays or a stale speaking-as selection.
- The speaking-as picker no longer reopens the keyboard when you change who is speaking.
- Chat search is faster and renders mention results as member chips.
- Member picker search is easier to reach from Chat, fronting, Boards, onboarding, wake-up, and PluralKit mapping flows.
- Fronting upgrade prompts no longer appear before Prism has loaded the current migration state.
- Zooming back out on the fronting timeline keeps the visible history in bounds.
- Fronting history periods no longer overlap after long deletions, and sleep gaps stay split in history.
- Add-front discard prompts now appear only when notes would be lost.
- Avatar crops keep their saved resolution instead of being degraded by later saves.
- Member profile accent colors now honor the per-member accent setting more consistently.
- Reminder rescheduling now cancels stale notification IDs when reminders change or disappear.
- Simply Plural chat import now preserves reply quotes from exported reply threads.
- Markdown bios preserve authored line breaks while still rendering links correctly.
- Habit completion edits update only the intended fields, keep past-date schedules and notifications consistent, and preserve all-time best-streak math.
- Dirty sheets now guard swipe dismissal more consistently across edit/create flows.
- Tapping outside inputs dismisses the keyboard in more places.
- Emoji picker search focus and filtering are stable again.
- Manage-groups checkboxes stay hidden until membership data has loaded, and the sheet uses Prism's spinner.
- PluralKit sync respects deleted/tombstoned current switches during polling.
- PluralKit group sync cleans up removed groups more reliably across buckets.
- PluralKit member import, export, local sync, and device sync preserve the new PluralKit Display Name field.

## [0.8.0] - 2026-05-07

### Added
- Expanded onboarding with appearance, terminology, navigation, and fronting-default setup.
- Navigation setup now adapts the default tab layout to the current device before saving.
- Simply Plural custom-front handling is available from onboarding import.
- Per-member fronting history from member detail screens.
- Member folder view settings for choosing how groups display.
- Optional member-list front buttons for adding or replacing current fronters directly from member rows.
- Optional member pronoun visibility in member lists.
- Deeper member group nesting, now up to five levels.
- Ancestor breadcrumbs in group detail headers for nested groups.

### Changed
- Redesigned onboarding welcome and completion screens with Prism branding and clearer finish-state copy.
- Split fronting behavior choices out of generic preferences into a dedicated onboarding step.
- Member reordering is faster on large systems.
- Member view settings copy is clearer and hides unavailable front-button details when the setting is off.
- Removed the internal feedback tracker service.

### Fixed
- Custom field edits on member profiles are saved reliably, including focused fields when saving.
- Reminder notifications no longer schedule duplicate or stale reminder alerts.
- Conversation emoji edits can be preserved and cleared correctly.
- DM participants can delete DMs they are part of.
- Member pickers in note editing respect custom terminology instead of falling back to default wording.
- Crowded fronting history rows adapt instead of overflowing.
- Quick-front names fit the available slot width.
- Per-member fronting history keeps the expected back stack after opening session detail.
- Lazy-loaded fronting history stays stable while older rows load.
- Imported Simply Plural chat features stay locked during onboarding unless explicitly enabled.
- Onboarding ignores third-party navigation config from imports and seeds safe local defaults.
- Onboarding appearance choices update the live preview correctly.
- Onboarding skip and Material You gating no longer leave release builds in the wrong state.
- Ending a fronting session uses the intended exit icon.

## [0.7.6] - 2026-05-06

### Added
- Log a past fronting session — new flow with inline start/end timing on the Fronting tab.
- Auto-promote always-present members as co-fronters on new sessions (Settings → Features → Fronting).

### Changed
- Poll and group-description editors now use the markdown editor (formatting markers dim while typing).
- Disabled feature routes (chat, polls, habits, notes, reminders) redirect to home, matching sleep/boards.
- Refined fronting delete dialog wording.

### Fixed
- @ mentions in group chats now list every active member, not just stored participants. DMs still filter to participants.
- Chat mention picker and rendering reliability.
- Dark-mode styling for markdown task-list checkboxes.
- PluralKit member-link and import identity edge cases.
- Simply Plural migration parity gaps in the API client, parser, and mapper.

### Security
- Markdown image URLs in chat no longer fetch remotely (was an IP-leak vector).
- Unsafe-scheme links in longform markdown render as plain text instead of looking tappable.

## [0.7.5] - 2026-05-05

### Changed
- Replaced the native image cropper with a Flutter-side cropper to fix crashes in the platform plugin (build 7502).

### Fixed
- Fronting migration no longer drops orphaned sessions from older imports — they route to the Unknown sentinel.
- Simply Plural chat import no longer overwrites earlier pages of long histories.
- Material You fallback normalized on non-Android devices with sync enabled.
- Sync preserves fronting replacement order across devices with slight clock drift.
- Sync reconnects trigger an immediate catch-up pass instead of waiting for a later local edit.

## [0.7.4] - 2026-05-04

### Added
- Markdown in custom fields, plus a new Long Text custom field type.

### Fixed
- Fresh-install pairing hang.
- Avatars no longer re-encode on every member save (caused gradual quality loss).
- Unread badges no longer show on DMs you aren't part of.

## [0.7.3] - 2026-05-03

### Added
- 0.5× playback speed for voice messages. Tap the speed button to cycle 1× → 1.5× → 2× → 0.5× → 1×.

### Fixed
- Fronting upgrade now completes for systems whose old multi-member fronting rows contain repeated or blank co-fronter IDs. This could happen after some older Simply Plural imports and caused the upgrade to fail with a duplicate fronting session ID.
- Blank or whitespace-only member IDs in old fronting rows are now treated as unresolved and routed to the Unknown sentinel instead of being preserved as invalid member references.
- Restoring PRISM1 backups with the same duplicate/blank co-fronter shape now imports cleanly through the rescue path.
- PluralKit full re-imports are idempotent again for histories with a currently-open row late in the timeline. A second full import no longer tries to close that current row against older switches.
- Sync no longer asks for your PIN and recovery phrase after a background wake on Android while the device was locked.
- Voice messages played at 1.5× or 2× no longer start at normal speed with the wrong pitch. The speed setting now takes effect on the first playback, including after replaying a finished voice message.

## [0.7.2] - 2026-05-03

### Added
- **Settings → Sync → Sync troubleshooting → Advanced diagnostics → Crypto storage** — new diagnostic screen for sign-in prompt issues. Lists which on-device credential slots are present (no values shown, only presence + size) and snapshots state on every cold start, so you can scroll back to the exact launch where something went missing. Most useful when sharing with support if you've hit unexpected PIN or recovery-phrase prompts.

### Fixed
- Sign-in prompts no longer come back after a transient device-credential hiccup on Android. Pre-fix, the on-device cached unlock key was being discarded any time the system briefly couldn't unwrap it (a lock-screen race after boot, a secure-element flake), forcing a fresh PIN + recovery-phrase entry on the next launch. The cache now retries once and stays put on transient errors, so a passing flake costs at most one re-auth in that session — the next launch reads the cache cleanly.

## [0.7.1] - 2026-05-03

### Fixed
- Fronting upgrade now completes for systems that did a PluralKit file import on an older build. The migration was tripping a database check at the end of the cleanup step on rows from old PK imports where the member couldn't be resolved at import time; those rows are now removed before the constraint is installed. Affected users complete the upgrade on retry after installing this build.
- Importing a PRISM1 backup that contains legacy orphan rows (no resolved member) now succeeds — the rescue importer routes those rows to the Unknown sentinel instead of failing partway through with a database error.

## [0.7.0] - 2026-05-02

### Added
- Per-member fronting sessions — fronting data model rewritten so each member who's up has their own session row instead of a primary-plus-co-fronters tuple. Co-fronters can end independently; analytics reports actual member-minutes; splitting and editing operate on the right members.
- One-time fronting migration on first launch — multi-step modal (PIN → backup builds → durable-save gate → atomic migration). Backup is the standard `.prism` format; migration either completes fully or rolls back to the old shape so it can be retried.
- PRISM1 rescue importer — backups taken before 0.7.0 are converted from the old single-entry shape to per-member sessions on import, automatically.
- Period Detail screen for multi-contributor periods — header with time range and members, brief summary, "always present" section, and range-scoped comments. Supports period-level delete and gracefully handles fully-stale periods (toast + pop).
- Member Message Boards (new feature, opt-in) — per-member boards with public + private posts, Public/Inbox sub-tabs on the Boards tab, compose sheet that pre-targets the member you started from, and a per-member detail screen. Settings → Features and Onboarding both have toggles; auto-enables for systems with previously-imported SP message-board-shaped DMs.
- Sleep tab (top-level) — last-night card (duration + quality), 7-day average card with vs-prior-week trend, paginated history, active sleep card. Long-pressing the Sleep Mode card jumps to the Sleep tab.
- Log past sleep session from the Sleep tab, with overlap warning against existing sessions.
- "Always present" pinned glass header on the Fronting tab — surfaces members flagged as always-fronting plus members whose current session has been open for at least a week.
- Session list view setting — Combined periods (default), Per-member rows, Timeline (Settings → Features → Fronting → Session list view).
- "When adding a new front" + "When using quick front" behavior settings — additive (co-fronter) vs replace.
- Member profile headers (banner image), custom color picker, name style controls, editable proxy tags for PluralKit-linked members.
- PluralKit fronting import from a file token without an API connection (paste a `pk;token` and a file together; file provides history, token drives ongoing sync).
- Image paste in chat via custom clipboard reader (handles platforms that previously dropped pasted images).
- Floating end-session button on the active session detail screen.
- Locale-aware weekday and month names + 12h/24h time on weekday picker (habit/reminder editors), timeline gutter, poll expiration dates, and habit completion timestamps.
- Spanish translations for end-session button, next-fronter dialog, fronting upgrade modal, Period Detail screen, analytics screen, PluralKit mapping flow, secret-key reveal, and biometric onboarding.
- Settings → About: real installed version + working external links (website, GitHub, Discord, Bluesky, Tumblr, privacy, encryption, feedback email).

### Changed
- Quick "front a member" actions on the home screen require a hold instead of a tap (with a progress ring) to prevent accidental sessions.
- Period entries in the fronting history use a long-press menu instead of swipe-to-delete (End / Edit / Delete; Wake Up / Edit / Delete on sleep entries).
- Member actions on the Members tab moved from swipe-to-delete to a long-press menu, with haptic feedback.
- Member archiving now requires a confirmation step.
- Statistics screen reports per-member fronting time correctly when members overlap (a co-fronter who was up for two of four hours is credited with two).
- Custom terminology ("Parts", "Headmates", "Alters", etc.) applied in dialog copy and fronting flow surfaces that were still falling back to "Members".
- Member profile edit sheet polish — fields easier to reach with one hand, save behavior consistent across name, color, avatar, and proxy fields.
- Sleep moved out of the Fronting tab into its own top-level tab (where enabled).
- "Zero-knowledge" terminology replaced with accurate "end-to-end encryption" in the app and on the site (no on-wire change).
- "Third-party audit" line on the encryption page softened until the audit is done and citable.
- Apple App Attest verification migrated from the legacy CBOR library to a maintained one (ciborium); now fails closed if attestation roots are missing.
- First-device sync bootstraps from a snapshot first (faster setup; removes a class of partial-state bugs from interrupted bootstraps).

### Fixed
- Display font toggle — turning off the bundled display font in Settings now actually disables it (previous build silently kept it active).
- Popup menus opened from a text field while the keyboard is up no longer hide behind the keyboard.
- Notification permission status checks no longer prompt for the permission on iOS and macOS (now uses `checkPermissions` instead of `requestPermissions`).
- SP-imported group channels are visible again — they were getting filed as direct messages with empty participant lists when the SP export omitted `members`, and the DM privacy filter then hid them.
- Habit reminders no longer fire for periods that are already completed (notably for already-logged sleep sessions).
- PluralKit push to PluralKit is now source-aware — changes that came from PluralKit don't get pushed back as if they were local edits.
- PluralKit corrective re-import preserves user-side tombstones — members deleted in Prism stay deleted instead of being resurrected by a re-pull. Upgrade sheet reports how many tombstones were kept.
- PluralKit incremental-sync cursor and pagination are stable — long histories no longer occasionally re-fetch the same page or skip a window.
- PluralKit corrective re-imports are idempotent.
- PluralKit re-import from the migration sheet stays in the sheet instead of dropping the user out mid-flow.
- Joiner devices recover from epoch rotations during pairing instead of getting stuck.

### Security
- Encrypted op batches are padded so batch size doesn't leak how much was written.
- Wrapped key material is bound to a versioned context, blocking cross-context replay of wrapped keys.
- Runtime DEK cache is bound to the device — a leaked cache file can't be unwrapped on another machine.
- Pairing SAS hardened; signature floors added so a stale signature can't be replayed.
- Change-PIN flow hardened so a partway failure can't leave PINs out of sync across material.
- Sync error messages and logs no longer leak internal field values — sensitive content redacted before it can reach a clipboard.
- Sync supply-chain check added to CI to catch malicious dependency updates in the sync layer.

## [0.6.2] - 2026-04-25

### Added
- Statistics screen redesign with a single member-ranking chart at the top, tap-to-toggle time/percentage labels, and system-wide median session length
- Remove-photo button on the member avatar editor

### Fixed
- Sunday weekly reminders no longer freeze the app
- Notes detail view updates immediately when a note is edited
- Member name, emoji, color, and avatar edits propagate immediately across chat, fronting timeline/history, and reaction bars
- Importing a Prism backup no longer aborts on tombstone PluralKit-link collisions
- Splitting a PluralKit-linked fronting session no longer fails with a unique-constraint error
- PluralKit sync absorbs duplicate-switch unique-constraint errors instead of surfacing "Sync failed" (the 0.6.1 catch never actually fired)
- Members tab uses custom terminology (Parts, Headmates, etc.) even when the navigation overflow menu is visible
- Export password hint matches the actual 12-character minimum
- Conversation info sheet lets you unarchive a conversation
- Members under a parent group stay visible when the last child subgroup is collapsed

## [0.6.1] - 2026-04-25

### Added
- PluralKit member banner URL is now stored locally (UI to follow in a future release)

### Fixed
- PluralKit groups were silently dropped during file import when no API token was linked — they now always import from the file
- PluralKit concurrent sync (auto-poll firing alongside a manual sync) could crash with a SQLite unique constraint error; fixed with an `isSyncing` guard and a defensive catch at the insert site
- PluralKit member display name (PK alias) is now shown as a subtitle in Prism rather than replacing the member's name
- Android: removed deprecated bar color attributes in the avatar crop screen on SDK 35+
- Android: dropped remaining custom theme attributes on the avatar crop screen for SDK 35+ — the previous strip-down still left `windowBackground` and `colorAccent` on `PrismUCropTheme`, which kept triggering crashes when opening the cropper on Android 16 stable. The activity now inherits a bare `Theme.AppCompat[.Light].NoActionBar` (matching the upstream uCrop sample) and brand colors are applied at call time via `AndroidUiSettings`, including the new `statusBarLight` / `navBarLight` properties for proper edge-to-edge contrast.

## [0.6.0] - 2026-04-24

### Added
- Spoiler support in chat with `||spoiler||` syntax and consistent redaction across previews, replies, search, and Semantics
- Shared member search sheet across the app with `None` / `Unknown` rows where appropriate
- Sync epoch key auto-recovery
- Snapshot bootstrap for faster first sync on new devices
- Graceful handling of ambiguous management-relay failures
- Pairing and registration flow hardening
- Custom relay URL support during onboarding pairing
- Native in-app avatar cropping (image_cropper + TOCropViewController on iOS)
- Voice-note pitch preservation at 1.5× and 2× playback
- Linux desktop runtime and packaging (`.deb`, AUR, Flatpak) with desktop metadata, icons, and emoji/font support
- Accessibility audit pass — chart screen-reader summaries, clearer Semantics on onboarding and note flows, broader screen-reader polish
- PluralKit group sync repair flow with localized surfaces, QR review, and a debug group tester
- Site updates feed and release notes pages

### Changed
- Direct-message privacy tightened — non-participants no longer see DMs in lists or by ID; admins can inspect but not participate; backup/export preserves DM semantics
- Search snippets built from redacted content so spoiler text doesn't leak through results
- Search matching now Unicode-normalized for decorative and fullwidth text
- Adaptive mobile nav-bar layout for narrow screens and large text
- PluralKit group sync identity anchored on stable PK UUIDs (was positional matching)
- PluralKit group sync hardening — alias-delete cascade closed, defers on PK-UUID miss, canonicalization bulk-loaded with composite index, Phase 1 migrations consolidated into v3→v4, emits gated on complete PK-UUID pair
- PluralKit cooldown timer disposal coverage; `dart format` applied across pluralkit/
- Fronting home session row durations no longer show seconds
- Site brand polish — PRISM3 → PRISM1 rename, post-quantum safety flag, outlined social icons, PRISM1 format reference

### Fixed
- Hidden chat spoiler rendering
- Spoiler redaction in reply banner preview, reply-quote Semantics, and search-tile Semantics
- Animated spoiler fade via `InheritedNotifier`
- Member group chip scroll jump
- Quick-front hold controller reset after completed hold
- Fronting timeline sanitization scanning
- Onboarding features list scrollable on small screens / large text
- PluralKit group sync Drift `DateTime` encoding in three raw-SQL sites
- Audit findings closed across batches one through four plus a nit-cleanup pass

### Removed
- Onboarding debug skip shortcut

## [0.5.1] - 2026-04-20

### Added
- Fastlane macOS internal TestFlight lane for distributing macOS builds alongside iOS/Android

### Fixed
- Full device reset now purges all keychain items, including orphaned bare-named keys left over from older app versions that prevented re-onboarding from syncing correctly after an in-app reset
- Sync: fix pairing failure when epoch rotates during initial sync setup and re-setup after reset
- Export: backup file format magic corrected from `PRISM3` to `PRISM1`
- macOS: `LSApplicationCategoryType` (Healthcare & Fitness) now present in all build configurations for correct App Store category display
- Fastlane: resolve build artifact path issues for iOS and macOS lanes; auto-detect App Store Connect API key path; fix Ruby gem environment conflicts with CocoaPods in macOS lane

## [0.3.12] - 2026-04-18

### Added
- PluralKit sync now supports linking existing members via a new mapping screen, two-way field sync for `displayName` and `birthday`, proxy tag pull, and switch history push to PluralKit
- PluralKit onboarding and settings now offer a dual-source picker: connect with an API token for ongoing sync, or import from a `pk;export` JSON file for large systems — mirroring Simply Plural's import pattern
- Standalone `PkFileImportScreen` reuses the shared file-import state machine from both onboarding and PluralKit settings
- Accent color picker is now shared between onboarding and settings, with a legibility warning when low-contrast accents would be hard to read against surface backgrounds

### Changed
- Token-based PK sync now adopts UUIDs in-place for sessions that were previously imported from a `pk;export` file, matching by (timestamp, sorted member IDs) so switches aren't duplicated when the same system is connected via both paths

## [0.3.10] - 2026-04-17

### Added
- Voice note Opus backends: split recording and playback into dedicated chat voice services with shared format detection and focused tests

### Changed
- Voice notes now use a mobile-first Ogg Opus path: Android records Ogg directly, iOS finalizes CAF Opus into Ogg before upload, and playback runs from decrypted bytes in memory through SoLoud
- Voice-note uploads now validate and persist `audio/ogg` metadata instead of carrying the old AAC/M4A assumptions
- Chat compose now shows a preparing state before send when a recorded note is still being finalized
- `FrontingNotifier` migrated from `Notifier<void>` to `AsyncNotifier<void>` so mutation errors surface instead of disappearing
- GIF and image bubbles now pass DPR-aware `cacheWidth`/`cacheHeight` to the Flutter image cache, reducing overdraw on high-density screens
- Chat conversation screen uses `.select()` on the author map provider to avoid unnecessary rebuilds
- Relay WebSocket reconnection now adds random jitter (0–500 ms) to prevent thundering-herd reconnects after a relay restart
- Relay signal handler installation errors are now recoverable (log + pending future) instead of panicking
- Relay `eprintln!` calls replaced with structured `tracing::error!` events
- Relay router now limits concurrent in-flight requests to 512 to prevent connection exhaustion
- Provisioning script prompts operator to save `METRICS_TOKEN` before the session closes

### Fixed
- Importing a backup from a different PluralKit system no longer silently overwrites the current system's connection state — the PK sync state is skipped when the backup's system ID conflicts with the existing one
- Quick-front press now shows an error toast instead of silently dropping failures
- Member detail "Set as Fronter" action now shows an error toast on failure instead of swallowing it
- Chat auto-front on member switch now logs errors instead of discarding them silently
- Post-edit fronting rescan wrapped in explicit `unawaited()` to satisfy the Dart linter

## [0.3.8] - 2026-04-14

### Changed
- Promote `timezone`, `local_auth_platform_interface`, and `plugin_platform_interface` to direct dependencies (were transitive)
- Remove redundant imports: `dart:typed_data` in `database_encryption.dart`, `prism_sync_providers.dart`, and biometric test; `flutter/foundation.dart` in `database_encryption_test.dart`
- `_NavBarItem` in `app_shell.dart`: remove never-used `icon`/`activeIcon`/`label` optional parameters, make `tab` required
- Fix double-underscore wildcard params (`(_, __) → (_, _)`) in `notification_providers.dart`
- Replace closure with tearoff in `permissions_step.dart` (`() => openAppSettings()`)
- Clean up `locale_test.dart`: remove unused helper function, fix unnecessary `?.` on non-nullable receiver, remove unused variable
- Convert `setUp`/`tearDown` closures to tearoffs in `database_encryption_test.dart`
- Fix dangling library doc comment in `migration_step_by_step_test.dart` (`///` → `//`)
- Remove unused local variable in `unread_count_providers_test.dart`
- Promote `local_auth_platform_interface` and `plugin_platform_interface` to dev dependencies

## [0.3.7] - 2026-04-14

### Added
- Stock Material guard test: CI test that fails when agents use stock Material widgets that have Prism replacements, and warns on components without replacements yet

### Changed
- Replaced all stock Material components with Prism design system equivalents across ~35 files:
  - CircularProgressIndicator → PrismSpinner / PrismLoadingState
  - Card → PrismSurface / PrismSectionCard
  - SnackBar / ScaffoldMessenger → PrismToast
  - ListTile → PrismListRow
  - showDialog → PrismDialog.show
  - showModalBottomSheet → PrismSheet.show
  - ExpansionTile → PrismExpandableSection
  - TextButton / FilledButton → PrismButton
  - AppBar → PrismTopBar (allowlisted for image viewer)

## [0.3.6] - 2026-04-14

### Fixed
- Biometric unlock: Face ID / Touch ID button no longer appears on PIN screen when biometric unlock is disabled in settings
- Launch flash: app theme preference now cached in SharedPreferences so the first Flutter frame renders with the correct background color instead of white
- iOS launch screen: added light/dark mode color variants (was hardcoded white for all users)

### Changed
- Secret key reveal: tighter word chip layout, updated copy

## [0.3.4] - 2026-04-13

### Added
- Voice notes settings toggle: disable mic button in chat compose independently of chat feature
- In-app language switcher: override device locale from Appearance settings (English, Spanish, system default)
- Permissions onboarding step: request notification + microphone permissions with rationale during setup
- iOS backup exclusion: sync database and media cache now excluded from iCloud backup

### Fixed
- SystemSettingsMapper missing voiceNotesEnabled and localeOverride fields (silent fallback to defaults on read)
- Migration test expected schema version updated to match v41
- Sync group deletion now cleans up sharing tables, media files, and admin tooling

## [0.3.3] - 2026-04-13

### Improved
- Sync: SyncRelay trait split into 5 focused sub-traits (SyncTransport, DeviceRegistry, EpochManagement, SnapshotExchange, MediaRelay)
- Sync: typed StorageError and CryptoError variants replace stringly-typed error propagation
- Sync: tracing::instrument on sync engine hot paths + conditional JSON log format for relay
- FFI: all Mutex .unwrap() replaced with lock_or_recover() for FFI safety (recovers from poisoned mutex instead of aborting)
- Accessibility: semanticLabel on all MemberAvatar and 6 Image.memory sites; Semantics wrapper on 15 GestureDetectors
- Providers: 12 Notifier<void> migrated to AsyncNotifier<void> with AsyncValue.guard error propagation
- Code dedup: inline duration/datetime formatters replaced with shared extension methods
- l10n: removed 74 unused ARB keys (password-to-PIN leftovers, notes stubs, duplicates)

### Added
- Duration extensions: toVoiceFormat() for M:SS audio display, day support in toRoundedString()
- 24 new tests for duration extensions and AsyncNotifier error paths

## [0.3.2] - 2026-04-12

### Fixed
- Media error feedback: image and voice upload failures now surface a toast instead of silently succeeding
- Download retry: tapping a failed image bubble now invalidates and retries the download (previously showed infinite spinner)
- Media error detection: `mediaFileProvider` throws `StateError` on null bytes so Riverpod correctly surfaces `hasError` (was always `AsyncData(null)`)
- Upload signals: `uploadPreparedOrThrow` / `uploadVoiceOrThrow` use Completer-based callbacks to propagate `UploadQueue` failures to callers
- Reset gaps: biometric DEK (`biometric_dek` keychain entry) now cleared during sync reset alongside main key material
- Reset gaps: `deregisterDevice` 403 (last device) now falls through to `deleteSyncGroup` so relay purges all blobs instead of orphaning them
- Reset gaps: `downloadManager.clearCache()` called during full reset to delete encrypted `.enc` cache files from disk
- Spanish i18n: added translations for `chatImageError`, `chatImageUploadFailed`, `chatVoiceNoteUploadFailed`

## [0.3.1] - 2026-04-12

### Fixed
- Performance: departed member avatars use paint-level opacity instead of compositing ColorFiltered layer
- Performance: archived conversation tiles use simple Opacity instead of ColorFiltered greyscale matrix
- Performance: message highlight animation uses TweenAnimationBuilder child parameter to avoid per-frame widget recreation
- Performance: data import batch-fetches poll options and habit completions instead of N+1 per-entity queries
- Performance: friend detail fingerprint row caches future in state instead of recreating on every build; reacts to key changes via didUpdateWidget
- Accessibility: PrismInlineIconButton default size increased from 32dp to 44dp (iOS HIG minimum)
- Accessibility: PrismCheckboxRow and PrismSwitchRow wrapped in MergeSemantics for single accessible node
- Accessibility: GIF images include contentDescription as semanticLabel for screen readers
- Accessibility: image bubble loading states wrapped in Semantics label
- Security: PIN text field disables keyboard suggestions and autocorrect to prevent cache leaks
- Debug: sync event print() calls replaced with debugPrint() (stripped from release builds)

## [0.3.0] - 2026-04-12

### Added
- PQ local storage encryption: DB encryption keys now derived from DEK+DeviceSecret
  via HKDF (prism_local_storage_v2) — stolen keychain no longer decrypts data without PIN
- PIN auth system: 6-digit PIN replaces freeform password for all Argon2id derivation
- Biometric unlock: iOS Face ID/Touch ID via Secure Enclave-enforced
  `biometry_current_set` keychain items; Android via `AndroidOptions.biometric(enforceBiometrics: true)`
- Recovery phrase onboarding: blurred 12-word BIP39 display with tap-to-reveal,
  copy button, 3-word confirmation step
- `SyncStorage::rekey` trait + `RusqliteSyncStorage` PRAGMA rekey implementation
- `derive_local_storage_key` HKDF function in prism-sync-crypto crate
- FFI: `localStorageKey()` and `rekeyDb()` Dart bindings
- `BiometricService` with real platform biometric binding (not just auth-before-write)
- `AuthPolicyService`: 30-day periodic PIN verification + recovery phrase reminder
- `ChangePinSheet`: full PIN change flow with current PIN verify → warning → new PIN
- `SyncPinSheet`: 6-digit numpad sheet replaces password prompt for sync re-auth
- Media caching: `DownloadManager` caches ciphertext (.enc files) — no plaintext ever written to disk
- In-memory image cache at provider level to avoid re-decryption on widget rebuild
- Self-hosting guide with Docker and Kubernetes deployment configs
- CLA for app/ and sync/ public repo extraction

### Fixed
- Android biometric: `AndroidOptions()` was hardware-backed but not biometric-bound;
  fixed to `AndroidOptions.biometric(enforceBiometrics: true)` so reads require biometric prompt
- Staging key crash recovery: startup now verifies DB opens with staging key before promoting
  (crash before PRAGMA rekey left staging slot stale — blind promotion made DB unopenable)
- Two-DB rotation order: Rust sync DB now rekeyed before Drift DB so crash during rotation
  is safely recoverable on next launch
- PIN length validation: 6-digit guard added to sync setup and change PIN flows before
  submitting to Argon2id path
- SyncPinSheet brute-force lockout: `_failedAttempts` and `_lockedUntil` persisted to
  SharedPreferences so lockout survives sheet dismissal and app restarts
- AuthPolicyService: future timestamp treated as missing (prevents clock-rollback bypass
  of periodic PIN check)
- ChangePinSheet: 5-attempt / 60-second lockout on current PIN verification step
- Relay: default RUST_LOG to info; fix self-hosting documentation

### Changed
- Onboarding flow: welcome → PIN setup → recovery phrase → confirm phrase → biometric setup → …
- Sync setup: PIN from onboarding used for `createSyncGroup`; password entry step removed
- Device pairing: uses PIN via `PinInputScreen` instead of text field password entry
- AppShell: `SyncPinSheet` shown for `needsPassword` state instead of `SyncPasswordSheet`
- `PrismDialog` actions: `Row` → `Wrap` to prevent overflow in narrow viewports
- `PrismButton` loading state: `CircularProgressIndicator` → `PrismSpinner`
- GIF picker error state: "Retry" → "Try Again" (l10n key `tryAgain`)

## [0.2.14] - 2026-04-11

### Added
- Habits: Today container redesign with compact HabitChip widget, split Due/Complete sections, collapsed all-done state with mauve accent wash
- Habits detail: floating glass Complete button with backdrop blur, clamping scroll physics, tighter section header spacing
- Password change UI in sync settings
- Internationalization infrastructure (gen_l10n, AppLocalizations wiring, en/es string extraction)

### Fixed
- Sync: retry loop was dead code — SyncEngine converted network errors into Ok(result) so retries never fired. Now inspects result.error_kind and retries transient errors (3×2s)
- Sync: epoch keys never persisted across app restart — Dart seed allow-list excluded dynamic epoch_key_* entries. Now scans keychain via readAll() and restores all epoch keys on startup
- Sync: push used stored op epoch instead of current group epoch, causing relay rejection after rekey. Now reads sync_metadata.current_epoch at push time
- Sync: drain-after-revoke credential resurrection — defense-in-depth with monotonic generation token, per-write shouldAbort checks, and post-revoke re-cleanup timer
- Sync: device_revoked metadata lost when engine wrapped relay errors — error_code and remote_wipe now propagated through SyncResult end-to-end
- Sync: local engine/storage errors misclassified as retryable Network — now classified as Protocol (non-retryable)
- Chat: missing foundation.dart import for kReleaseMode in GIF picker
- iOS: export compliance declaration, exclude DB from iCloud backup
- Android: explicit minSdk declaration
- Accessibility: habits midnight invalidation on resume, blur popup semantics, popup menu tooltip defaults
- Performance: cached parsed markdown spans in MarkdownEditingController for notes

### Changed
- Sync: reqwest client now uses connect_timeout(10s), pool_idle_timeout(90s), tcp_keepalive(60s)
- Sync: triggerSync() wired to app onResume lifecycle (was defined but never called)
- Sync: event-driven drain on SyncCompleted/EpochRotated events with 500ms trailing debounce
- Sync: SecureStore trait extended with snapshot() method for dynamic key enumeration
- App store submission audit and remediation (privacy manifests, security config)

## [0.2.13] - 2026-04-09

### Added
- GIF search and sharing in chat via Klipy API (ex-Tenor team, free REST API)
- GIF picker sheet with masonry grid, debounced search, trending GIFs, and Klipy attribution
- GIF preview overlay with confirm-before-send to prevent mistaps
- GIF bubble in message bubbles using hardware-decoded MP4 playback (video_player)
- Reduced motion support: static preview with play button overlay for GIF bubbles
- Privacy toggle: disable GIF search in Settings → Chat (syncs via CRDT)
- URL validation allowlist for Klipy/Tenor CDN domains on synced GIF URLs
- Visibility-based lifecycle management: off-screen GIF videos pause automatically
- Schema v38 migration adding `gif_search_enabled` column to system_settings
- 50 new tests covering Klipy service, providers, picker widget, bubble, migration, and settings

### Fixed
- GIF search enabled setting now syncs between devices (was missing from sync adapter)

## [0.2.12] - 2026-04-09

### Added
- Voice note recording and playback in chat — tap mic button to record, send encrypted OGG audio
- Voice recorder widget with live waveform visualization and elapsed time display
- Voice playback with play/pause, seek, and speed cycling (1x/1.5x/2x) in message bubbles
- Microphone permissions for iOS, Android, and macOS (sandbox entitlements included)
- `prepareVoiceNote` and `uploadVoice` methods on MediaService for encrypted voice upload
- 59 new tests covering waveform normalization, recording/playback state machines, and voice bubble widget

### Fixed
- Voice bubbles no longer rebuild all visible bubbles on every playback position tick (uses Riverpod `.select()`)
- Voice playback AudioPlayer and stream subscriptions now clean up via `ref.onDispose`
- Amplitude sample collection during recording no longer creates O(n²) list copies
- Voice note send reorders attachment prep before message creation to prevent orphaned empty bubbles on failure

## [0.2.11] - 2026-04-03

### Changed
- Snapshot encryption now uses AAD binding (sync_id, device_id, epoch, server_seq_at) and Ed25519 signatures, preventing metadata forgery on bootstrap
- Sync database (prism_sync.db) encrypted at rest via SQLCipher with automatic plaintext-to-encrypted migration
- Push, snapshot upload, and ack relay routes now require Ed25519 signed requests (previously bearer token only)
- SignedBatchEnvelope byte fields serialize as base64 strings instead of integer arrays (3x size reduction for snapshots)
- Device ID validation rejects pipe characters to prevent AAD field confusion

### Added
- Secure display protection (FLAG_SECURE on Android, secure text field on iOS) for mnemonic, pairing QR, and approval QR screens
- ScreenSecurityService with ref-counted enable/disable for platform secure display
- SecureScope widget combining secure display + post-capture screenshot warnings
- Snapshot bootstrap verifies sender signature and checks relay-reported epoch matches signed epoch
- Migration backup safety: plaintext DB preserved as .bak until encrypted copy verified

## [0.2.10] - 2026-04-03

### Changed
- Warm parchment/charcoal color palette replacing cool neutral grays across all theme variants (standard light, dark, OLED, Material You unchanged)
- Brand accent shifted from saturated purple (#AF8EE9) to warm desaturated mauve (#B498C2 dark, #A384B0 light)
- Fronting status colors now brightness-aware using muted accent spectrum (purple, rose, sage)
- All ~660 Material Icons replaced with Phosphor Icons via centralized AppIcons mapping
- EmptyState, PrismSection, and onboarding headers now use Unbounded display font
- EmptyState widget accepts Widget icon parameter (was IconData) for duotone icon support

### Added
- Unbounded display font (weights 700, 800) bundled as app assets
- phosphor_flutter package with duotone variant support for feature/display icons
- AppIcons centralized icon mapping with three tiers: navigation (regular), action (regular), feature (duotone)
- Full feature accent spectrum constants (purple, rose, sage, blue, amber, lavender) with dark/light variants
- Semantic warm color constants (warmWhite, warmBlack, warmOffWhite, parchment, charcoal families)
- OLED warm-tinted surface constants (oledSurface1-4)
- Named muted text color constants matching design guide alpha values

### Removed
- cupertino_icons dependency (zero references found)
- All Material Icons references

## [0.2.9] - 2026-04-02

### Changed
- Consolidated animation timing constants into `Anim` with t-shirt sizing (`xs`/`sm`/`md`/`lg`), removed duplicates from `PrismTokens`
- Migrated 11 settings screens from full `systemSettingsProvider` watch to narrow providers, reducing unnecessary widget rebuilds
- Narrowed nav bar tab providers to only watch feature flags and nav item lists
- Refactored `AppShellTab.isEnabled` to accept a feature flags record instead of full `SystemSettings`

### Fixed
- Poll export no longer includes options/votes from soft-deleted polls (was creating orphaned rows on restore)
- PIN lock settings screen shows loading state until settings resolve, preventing false-off toggle on cold start
- SharedPreferences flag ordering preserved so one-time enum migration retries on transient failure

### Added
- 16 narrow Riverpod settings providers for granular rebuild control
- `featureFlagsProvider` grouped record for feature toggle screens and nav bar filtering
- Batch `getAllVotes()` and `getAllVotesGroupedByOption()` poll repository methods
- `getAllOptionsGroupedByPoll()` poll repository method for efficient export

## [0.2.7] - 2026-03-28

### Added
- Prism export import during onboarding — pick a `.json` or encrypted `.prism` file, preview data counts, and restore directly into a fresh install
- Shared `OnboardingDataReadyView` widget used by both device pairing and Prism export import flows
- `completeImportedBootstrap()` fast-path that marks onboarding complete without re-running full setup
- Error handling on import completion with toast feedback

### Changed
- Refactored `_WelcomeBackView` (sync device step) into reusable `OnboardingDataReadyView`

## [0.2.6] - 2026-03-28

### Fixed
- `endSleep()` now validates the session is actually a sleep session before ending it (consistency with `deleteSleep()`)
- Fake repository `getActiveSessions()` now correctly filters by session type to match real DAO behavior
- Data export crash from broken variable reference after sleep session unification
- Member index `idx_sessions_member_deleted_start` updated to include `session_type` for efficient filtered queries
- Export service now uses targeted queries instead of fetching all sessions and filtering in-memory

### Added
- Session type boundary tests: cross-type overlap ignored, trimOverlap no-op across types, mergeAdjacent skip for sleep
- Sleep mutation tests: startSleep ends prior sleep, endSleep/updateSleepQuality/deleteSleep happy + error paths, splitSession preserves sleep fields

## [0.2.5] - 2026-03-27

### Added
- **Documentation site:** Full docs site with Eleventy — getting started, members, fronting, communication, tracking, sync & devices, FAQ, troubleshooting, philosophy, and self-hosting stub pages
- **PIN security upgrade:** PIN hashing migrated from SHA-256 to Argon2id with automatic legacy migration on first unlock
- **Conversation CRDT precision:** Targeted field-level update methods for conversations — archive, mute, participants, and read timestamps now emit single-field CRDT ops instead of full-row writes
- **Chat mutation serialization:** Pool(1) serializes toggleReaction, editMessage, and deleteMessage to prevent read-modify-write race conditions

### Changed
- **Sync performance:** Remote changes now applied in chunked transactions (batches of 20) instead of individual sequential writes, reducing WAL commits
- **Timeline rendering:** Grid lines, alternating columns, now-line, and session bars are viewport-culled — only visible elements are painted
- **Export performance:** Custom field values exported via single batch query instead of O(n*m) individual lookups
- **Router performance:** Onboarding redirect uses COUNT query instead of loading all member objects
- **Migration warnings:** Failed avatar downloads are now surfaced in import result warnings instead of silently skipped
- **Relay deployment:** Migrated from DigitalOcean to Hetzner CAX31 ARM64
- **Site design:** Warmer tone, 3D phone mockup hero, glassmorphic download badges, cursor-tracking specular highlights, responsive navigation

### Fixed
- Habits stuck as completed on day change — date-dependent providers now invalidate at midnight
- Chat edit dialog closing chat screen behind it + double-submit on save
- Poll vote-as defaulting to first member instead of current fronter
- Poll results visible before any system member has voted
- Delete session dialog missing cancel button + 9 raw dialogs migrated to PrismDialog
- Tooltip instant-open on desktop + pill-shaped borders on multi-line text fields
- Notification screen layout + about screen missing back button
- SharedPreferences flag ordering in one-time sync migration
- SP API token not cleared on dispose
- Removed fragile microtask yield before sync auto-configure
- Always-on database encryption at rest (Signal model)

## [0.2.4] - 2026-03-25

### Changed
- **Relay metadata minimization:** Removed device permissions, enrollment invitations table, epoch numbers from URLs, and X-Epoch headers from the relay protocol. The relay no longer stores device permission levels and leaks less metadata about key rotation timing.
- **Wipe status embedded in auth response:** Removed the unauthenticated `/wipe-status` endpoint. Wipe status is now returned in the 401 response body when a revoked device authenticates, eliminating a public information disclosure vector.
- **WebSocket auth hardened:** WebSocket authentication now checks device active status, preventing revoked devices from maintaining connections and receiving notification metadata.
- **Rekey artifact lookup:** Epoch passed as query parameter instead of URL path segment, preserving correctness during concurrent epoch rotations while keeping epoch out of the URL.

### Removed
- Unauthenticated `/wipe-status` endpoint (replaced by 401 response body)
- `Permission` enum and server-side permission enforcement from relay
- `enrollment_invitations` table and related dead code
- `X-Epoch` request/response headers from push, pull, and snapshot endpoints

## [0.2.3] - 2026-03-24

### Changed
- **Features list polish:** Removed subtitle text from feature rows in Settings > Features. Enabled features now show an accent-colored status dot instead. Cleaner, less visual clutter.
- **Feature detail descriptions:** Upgraded description text from `bodyMedium` to `bodyLarge` with more breathing room, so feature descriptions feel intentional rather than cramped.

## [0.2.2] - 2026-03-24

### Changed
- **Features settings rework:** All features now navigate to their own settings subview instead of mixing inline toggles with tappable rows. Removed the "Features with settings" / "Other features" labels — the list is now a single flat view with consistent Enabled/Disabled status on each row.
- **Sleep and Reminders moved to Features:** Sleep settings and Reminders moved from the main Settings > App section into Settings > Features, giving each its own subview with toggle and options.
- **Sleep toggle bug fixed:** The sleep tracking toggle now persists correctly across app restarts (was previously using an ephemeral in-memory provider that reset on every launch).
- **PrismSection empty title:** Section headers no longer render invisible whitespace when given an empty title.

### Added
- **Polls feature settings screen:** Dedicated subview with enable/disable toggle and description.
- **Notes feature settings screen:** Dedicated subview with enable/disable toggle and description.
- **Sleep feature settings screen:** Rebuilt with proper Material pattern — toggle plus radio picker for default quality (matching the Fronting quick switch pattern).
- **Reminders feature settings screen:** Toggle plus "Manage Reminders" link to the existing reminders CRUD screen.

## [0.2.1] - 2026-03-23

### Added
- **Simply Plural API import:** Import data directly from your SP account by pasting an API token — no file export needed. Two-path choice on import screen: API (recommended) or file.
- **Reset & re-import:** "Start Fresh" option for users who imported SP data earlier but kept using SP. Clears existing data atomically within the import transaction, so a failed import rolls back everything.
- **Chat channel import via API:** API import now fetches chat channels and messages (previously only available via file export).

### Fixed
- **SP file import parser bugs:** Fixed key-name mismatches with real SP exports — custom fronts (`frontStatuses`), chat messages (`chatMessages` flat list), automated reminders, and repeated reminders were all silently dropped. Now handles both old and new export formats.
- **Start Fresh transaction safety:** Data clearing now runs inside the same database transaction as the import. If import fails, no data is lost.

## [0.2.0] - 2026-03-23

### Added
- **Epoch key in device pairing (MLS Welcome pattern):** New devices joining after epoch rotation now receive the current epoch key in the invite payload. Follows MLS RFC 9420 Welcome semantics — inviting device wraps the current epoch secret for the joining device. Previously, new devices paired after a key rotation could not sync.
- **Remote wipe request:** When revoking a device, toggle "Request remote data wipe" in the confirmation dialog. If the revoked device is online, it erases its sync data. Explicitly messaged as a request, not a guarantee (matching Apple's Remove vs Erase UX).
- **Epoch state management:** Single `advance_epoch()` helper keeps runtime epoch, storage, secure store, and OpEmitter in sync. Eliminates epoch drift that caused mismatch errors.
- **Epoch key drain through FFI:** Rotated/recovered epoch keys are now exported via `drain_secure_store()` so mobile keychains persist them across restarts.

### Fixed
- **Snapshot targeting for device pairing:** Pre-generate a device ID for the joining device in the invite, so the pairing snapshot is targeted to the correct device. Prevents other devices from consuming the snapshot before the intended device can download it.
- **Atomic epoch rotation (MLS-style):** Epoch only advances during `post_rekey` (with wrapped key distribution), not during `revoke_device`. Fixes double-increment bug causing "Rekey epoch must be current_epoch + 1" errors.
- **Stale epoch fallback removed:** Invite creation fails closed if the sync engine isn't configured, instead of silently using a stale epoch cache.
- **Stale invitation rejection:** Relay now rejects invitations whose signed epoch doesn't match the current group epoch, preventing lagging devices from creating invalid invites.
- **Revoked device background sync:** Revoked devices now properly stop background sync and clear credentials instead of repeatedly hitting the relay with 401 errors.
- **Pairing data race:** Sync event stream listener activated before snapshot bootstrap, ensuring all 123+ bootstrapped entities are written to Drift before the count check runs.

### Changed
- **Compact invite format v0x04:** Adds `current_epoch` (4 bytes) and `epoch_key` (0 or 32 bytes) to the QR/URL payload. Backward-compatible with v0x02/v0x03 invites (parsed as epoch 0).
- **Invitation signing data:** Now includes `current_epoch` and `epoch_key`, preventing epoch tampering in invites.

## [0.1.8] - 2026-03-22

### Added
- **Chat tab badge:** Unread conversation count badge on the Chat nav tab (both mobile floating bar and desktop sidebar), with accessibility label.
- **Per-conversation unread count:** Conversation tiles now show a numbered badge instead of a simple dot for unread messages.
- **@mention system:** Type `@` in the message input to trigger a glassmorphism autocomplete overlay showing conversation participants, filterable by name. Supports keyboard navigation (arrow keys + Enter/Tab) on desktop and tap on mobile.
- **Mention rendering:** `@[uuid]` tokens in messages render as `@Name` with the mentioned member's custom color and bold weight. Conversation tile previews also resolve mentions to names.
- **Badge preference:** Per-member badge preference toggle in the Chat screen header — choose between "all messages" (default) and "mentions only" to reduce notification noise.
- **`chatBadgePreferences`:** New synced field on system_settings (schema v29) storing per-member badge mode as a JSON map.

### Changed
- **Batch unread queries:** All conversation unread counts use a single UNION ALL SQL query instead of one stream per tile, avoiding N re-queries on every message write.
- **Mention trigger detection:** Extracted as a pure `detectMentionTrigger()` function for testability.
- **Shared member name map:** `memberNameMapProvider` computes the member ID → name map once, shared across all conversation tile previews.

## [0.1.7] - 2026-03-21

### Added
- **Inline note editor:** Redesigned the note creation/edit sheet from a form-style layout to an Apple Notes-style inline editor with borderless title and body fields, automatic date, and a save checkmark in the top bar.
- **Inline markdown styling:** Body field renders `**bold**`, `*italic*`, `__underline__`, `# heading`, `## subheading`, and `---` with live syntax highlighting while typing via custom `MarkdownEditingController`.
- **Headmate selector in notes:** Optional member chip in the bottom toolbar lets users associate any note with a headmate, even from the global notes list.
- **Member selection sheet:** New `MemberSelectSheet` widget for compact member selection in bottom sheets.

### Changed
- **Note validation relaxed:** Notes now require title OR body (was: both required), allowing quick body-only notes.
- **Empty-title fallback:** Note cards and detail screen show the first line of the body (italic) when no title is set, or "Untitled" if both are empty.
- **Discard protection:** Swiping down on a dirty note editor now shows a confirmation dialog instead of silently discarding changes.

## [0.1.6] - 2026-03-21

### Added
- **Configurable nav bar:** Users can choose which features appear as top-level tabs via Settings > Navigation. Supports adding Members, Reminders, Notes, and Statistics as first-class tabs.
- **"More" overflow on mobile:** When more than 5 tabs are configured, a compact vertical-dots trigger on the trailing edge expands the pill upward to reveal overflow tabs with staggered entrance animation.
- **System Information screen:** Extracted system name/description/avatar editing from settings home into its own dedicated screen (`/settings/system-info`).
- **Navigation Settings screen:** UI to add, remove, and reorder nav bar items. Home and Settings are locked in position.
- **Notes list screen:** New standalone notes list view so Notes can be promoted to a top-level tab.
- **New router branches:** Members, Reminders, Notes, and Statistics registered as `StatefulShellBranch` entries (indices 5-8) for top-level tab use.

### Changed
- **Settings home screen:** System identity card is now read-only (tappable to navigate to System Information for editing). Navigation link added to App section.
- **`navBarItems` field:** Device-local setting (not synced) — different devices can have different nav configurations.

## [0.1.5] - 2026-03-21

### Added
- **Custom fields in member editor:** `CustomFieldsEditor` widget now integrated into `AddEditMemberSheet` for both create and edit flows. Text, color, and date custom fields are editable inline when creating or editing a member.
- **`deleteValuesForMember` API:** New method through DAO → repository → provider stack for batch-deleting custom field values by member ID.

### Fixed
- **Orphaned custom field values on cancel:** When creating a new member, custom field values are saved on blur. If the user cancels without saving, orphaned values are now cleaned up in `dispose()`.

## [0.1.4] - 2026-03-21

### Added
- **PrismButton `outlined` tone:** Transparent background with visible border, for secondary actions alongside `filled` buttons.
- **PrismButton `expanded` mode:** Full-width buttons without `SizedBox(width: double.infinity)` wrappers.
- **PrismSectionCard `onTap`/`onLongPress`:** Card-level tap handling, enabling full-card highlight including banners.
- 43 new widget tests: PrismButton (all tones, expanded, density, loading, disabled), PrismSurface (ClipRRect, taps, tones), PrismSectionCard (tap forwarding), PrismDialog (custom actions).

### Changed
- **Habit cards:** Tap highlight now covers the entire card including the Task Due banner. Banner uses `TintedGlassSurface` for glass treatment. Tap target moved from inner row to outer card.
- **PrismSurface child clipping:** Children are now clipped to the border radius via `ClipRRect`, fixing overflow on banners and full-bleed content.
- **Material button migration:** Replaced `FilledButton`, `OutlinedButton`, `ElevatedButton`, and `TextButton` with `PrismButton` across 19 screens (migration, data management, PluralKit, settings, onboarding, fronting, chat, polls, sharing). Debug screens intentionally excluded.
- **Chat category picker:** Replaced `DropdownButtonFormField` with `PrismListRow` + `PrismSheet` selection pattern in conversation create and info sheets.
- **Delete dialogs:** Replaced `AlertDialog` with `PrismDialog.confirm` for conversation and message deletion.

## [0.1.3] - 2026-03-20

### Added
- **PIN/biometric lock:** SHA-256 PIN hashing with device-local salt and constant-time comparison. 4-digit numpad with shake animation and haptic feedback. Biometric unlock via local_auth. Auto-lock on app background with configurable delay (0/15/60/300/900s). Brute-force throttling (5-attempt lockout with 30s exponential backoff). Full-screen lock overlay in AppShell above all content. Privacy & Security settings screen.
- **Markdown rendering:** `MarkdownText` widget using flutter_markdown with safe link handling (http/https only), disabled images, and themed code blocks. Integrated in member bios (gated by per-member `markdownEnabled` toggle), notes (always on), group descriptions, and poll descriptions.
- **Font scaling + Open Dyslexic:** System and Open Dyslexic font family selection. Font scale slider 0.8x–1.5x (min 1.0x when Open Dyslexic active). Applied via MediaQuery textScaler and ThemeData fontFamily. Live preview in Appearance settings.
- **Reminders:** Scheduled (repeating interval + time) and front-change triggered reminders. Full data layer (table, DAO, model, mapper, repository). Reminders screen with swipe-to-delete and undo. Create/edit sheet with trigger type segmented button. Reminder scheduler service using flutter_local_notifications. Front-change listener watches active sessions and fires pending reminders. Sync rescheduler watches reminder table for remote changes. SP import mapping (automatedTimers → onFrontChange, repeatedTimers → scheduled). Feature toggle in settings.
- **PluralKit bidirectional sync:** Write endpoints on PK client (POST/PATCH member, POST switch). Rate-limited request queue (2 req/s with exponential backoff on 429). Push service for members and switches. Bidirectional orchestrator with per-member field direction config (pullOnly/pushOnly/bidirectional/disabled). Auto-push provider watching fronting sessions (30s debounce). Sync direction picker and summary card UI. Field sync config persisted in pluralkit_sync_state.fieldSyncConfig JSON column.
- **Conversation categories:** New table with full data layer. Category management sheet (reorderable, inline create/edit/delete). Chat list grouped by category with sticky headers. Category picker in conversation create/edit.
- **Poll enhancements:** Optional description field on polls rendered with markdown. Per-option color picker with 9-color palette popover.
- **System identity:** System description and avatar picker in settings screen.
- **DB schema v24:** 2 new tables (conversation_categories, reminders), 12 new columns on existing tables (polls.description, poll_options.color_hex, conversations.description/category_id/display_order, members.markdown_enabled, system_settings: systemDescription/systemAvatarData/remindersEnabled/fontScale/fontFamily/pinLockEnabled/biometricLockEnabled/autoLockDelaySeconds), pluralkit_sync_state.fieldSyncConfig, 3 new indexes.
- **Sync schema updates:** Dart sync_schema.dart and Rust sync/schema.json updated for all new synced entities and fields. Drift sync adapter handlers for conversation_categories and reminders.
- 130 new tests: PIN lock service crypto, PK request queue rate limiting, PK push service, PK bidirectional service, PK sync config models, reminder scheduler service, SP timer parsing/mapping, drift reminders repository, drift conversation categories repository, migration v24 column verification.

### Fixed
- PK rate-limit detection: replaced fragile `toString().contains('429')` with typed `error is PluralKitRateLimitError`
- N+1 query in PK auto-push and sync: batch-fetch all members instead of per-session getMemberById loop

## [0.1.2] - 2026-03-18

### Added
- Weekly progress pill on habit rows showing days completed vs required for weekly-frequency habits
- "Task Due" banner on due habit cards with inline complete button and loading state
- Weekly completions date-range provider and DAO method for tracking completions across the current week
- Accessibility labels on habit completion circles, star ratings, color picker, and weekly pills
- Empty state widget for habit detail screen when no completions exist
- Startup catch-up sync pull on cold boot to retrieve batches missed while offline
- One-time migration to re-emit enum settings fields as integers (fixes legacy string-encoded sync values)
- Sync error propagation: sync status now tracks and displays errors from completed sync cycles

### Changed
- Migrated habits views to Prism design system: PrismSurface, PrismSectionHeader, PrismButton, PrismIconButton, PrismListRow, PrismGlassIconButton replace bare Material widgets
- Habit detail stat cards use PrismSurface with accent color tinting
- Completion tiles use PrismListRow instead of ListTile
- Section headers across habits list, detail, add/edit, and complete sheets use PrismSectionHeader
- Color picker circles enlarged from 32dp to 44dp for better touch targets
- Interval +/- buttons use PrismIconButton with tooltips
- Complete habit sheet Done button uses PrismGlassIconButton matching add/edit sheet pattern
- Sync status now preserves last successful sync time on error instead of overwriting
- Sync reset reads credentials from keychain directly instead of FFI status queries
- Settings screen gradient fade refined to stay solid through status bar area

### Fixed
- Sync handle published before auto-configure to prevent race where remote changes arrive before event-stream subscription
- Message bubble highlight overlay now uses Positioned.fill to avoid layout interference
- Reply quote bar uses IntrinsicHeight to properly stretch the colored accent bar
- Emoji picker opens with isScrollControlled and keyboard inset handling for search field
