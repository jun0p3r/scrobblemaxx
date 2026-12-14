# Quality-of-life roadmap

Ideas for making Scrobblemaxx nicer to use day to day, ranked from highest to lowest priority.
Priority weighs how many people it helps and how much it prevents lost or wrong scrobbles
against the effort. Effort is rough: **S** is an afternoon, **M** a day or two, **L** longer.

Already built and waiting for review on `qol-improvements`: iPhone listen actions, clearer
"ListenBrainz unavailable" errors, tappable stats, collage sharing, remembering the last Mac
page, and retrying missing artwork.

## High priority

These keep scrobbles from going missing or wrong, or remove friction you hit every day.

- [ ] **Offline banner** (S, both): show "Offline: 3 scrobbles waiting" on the Scan and History
  tabs and in the menu-bar panel, so queued scrobbles are visible.
- [ ] **Undo and delete a listen** (M, both): a short "Undo" after a manual or automatic submit,
  and Delete in the listen's menu with a confirmation. ListenBrainz supports deleting listens.
- [ ] **Pause scrobbling** (S, both): pause for an hour, until tomorrow, or until turned back on,
  from the menu-bar panel and the iPhone Settings tab. For when someone else is playing music.
- [ ] **Failure notifications** (S, both): notify when scrobbles keep failing or Last.fm reports
  that Pro is required, instead of leaving the problem visible only in History.
- [ ] **Skip rules** (M, both): never scrobble chosen artists, albums, or genres, or tracks shorter
  or longer than a set length. Podcasts and white-noise tracks are the usual culprits.
- [ ] **Love from the menu bar** (S, Mac): a heart button in the panel for the song playing now.
- [ ] **"Send now" and retry timing** (S, both): show when queued scrobbles will be retried, with
  a button to retry immediately.

## Medium priority

Useful improvements to browsing and staying on top of scrobbling.

- [ ] **Fix-up suggestions** (M, both): when a scrobble isn't matched to MusicBrainz, offer to save
  a correction rule so future plays are tagged correctly.
- [ ] **Scan reminders** (S, iPhone): a notification after a few days without a scan, since iOS
  background refresh is unreliable.
- [ ] **Group listens by day** (S, both): "Today", "Yesterday", "Monday, Dec 7" section headers.
- [ ] **Jump to date** (S, both): pick a day and scroll the listens there, using server paging.
- [ ] **Widgets** (M, iPhone): Now Playing, plays waiting for review, and today's listen count.
- [ ] **Shortcuts actions** (M, iPhone): "Scan library", "Love current song", "Scrobble pending
  plays" for Siri and Shortcuts.
- [ ] **Play in Apple Music** (M, both): play a listen's track directly rather than searching. On
  the Mac this only works while Music is running (Music must never be launched implicitly).
- [ ] **Dock badge** (S, Mac): number of scrobbles waiting while the browser window is open.
- [ ] **Export history** (S, both): save local scrobble history as CSV or JSON.

## Low priority

Nice to have; less impact or more effort for what they give.

- [ ] **Global keyboard shortcut** (M, Mac): open the browser or love the current song from anywhere.
- [ ] **Multi-select actions** (M, Mac): love, hate, or delete several listens in the table at once.
- [ ] **Compare with a friend** (M, both): artists you share with someone you follow.
- [ ] **Fresh releases from your artists** (M, both): filter Fresh Releases to your top artists.
- [ ] **Streaks and milestones** (S, both): "12-day streak", "Next milestone: 5,000 listens".
- [ ] **Huesound from current artwork** (S, both): set the color from the playing song's cover.
- [ ] **Haptics** (S, iPhone): a light tap on love, hate, and submit.
- [ ] **Live Activity** (L, iPhone): Now Playing and pending plays on the Lock Screen.
