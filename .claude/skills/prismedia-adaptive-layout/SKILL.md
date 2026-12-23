---
name: prismedia-adaptive-layout
description: Prismedia's rules for iOS screens that adapt across sizes, including iPhone Duo's outer and inner displays and the fold. Branch on size class, let system containers (NavigationSplitView, ArrangementView via PrismediaArrangedPanes, adaptive grids) place things, and keep controls off the fold. Use when adding or changing any iOS screen, sheet, toolbar, floating bar or two-pane layout, or when checking a layout on the iPhone Duo simulator. Read with the iphone-duo-* skills, which cover the platform itself.
---

# Adaptive layout in Prismedia

The `iphone-duo-*` skills explain the platform. This one records what the
user asked for and what we learned adapting Prismedia, building on the same
work in Crest and Kairos. `AGENTS.md` › iPhone Duo has the short version.

## The rules

- **Branch on `horizontalSizeClass`.** The outer display is compact
  width (like any iPhone); the inner display is regular × regular in any
  orientation and ignores the app's portrait-only mask. No idiom or
  orientation checks to pick a layout. The one measured switch is
  `PrismediaWidePanes`, which splits a page only when its space is wider than
  tall and at least `PrismediaLayout.paneSplitMinimumWidth` (800 pt).
- **Let containers size things.** A screen fills the space it gets: a
  split-view column, half of an arrangement, or the display less the side bar.
  Don't add new content-width caps or breakpoints; shared thresholds live in
  `PrismediaLayout`.
- **Nothing tappable on the fold.** Media may cross the middle of the open
  display. Buttons, text fields, sliders and grabbers stay on one side, or a
  container places them.
- **Bars come from the system.** Toolbar and tab items from `NavigationStack`
  or `NavigationSplitView` move to the side bar on the iOS 27.1 SDK. Every item
  needs a title and a symbol (`Label`, `Button(_:systemImage:)`,
  `PrismediaToolbarActionButton`). Hand-drawn bars and custom-view items stay
  where they are. Symbol-only menus and buttons use
  `Label("Sort", systemImage: …).labelStyle(.iconOnly)`, never a bare
  `Image`, so the side bar's overflow menu can name them; the same menus also
  render inline in grid headers.
- **State survives the fold.** Opening and closing swaps the tab shell for the
  sidebar shell. Navigation lives in `PrismediaAppRouter`, playback in its
  controllers and hosts above the shell, so neither resets. Anything else a
  page must keep (a map position, a review visit, an open sheet) has to live
  above the shell as well: Photos uses `PhotosContinuity` and
  `.photosPresentations()`.

## What the user asked for

- **One floating bar, not two capsules.** The regular-width mini player is a
  single glass bar; only its contents are arranged around the fold.
- **A way to get the bar out of the way.** Minimize collapses it to floating
  artwork in a bottom corner (like the web player), draggable between the
  two corners. The bar's artwork flies into the tile with matched geometry
  and back again; state changes that move artwork between places animate as
  one piece, never a fade between two copies.
- **A visible grabber where a swipe dismisses.** Regular-width Now Playing
  keeps a grabber at the top of the player pane, plus Close in the side bar.
- **Window controls in the side bar.** The sidebar toggle sits in the
  right-edge bar, not beside the brand.
- **Floating chrome never covers active input.** The mini player hides while
  a search field shares its spot.
- **Only what reaches the camera clears it.** On the closed Duo the camera,
  clock and status take the top of the trailing edge. In Now Playing the
  artwork and queue keep clear of them; the title row and controls sit lower
  and run the full width (`.ignoresSafeArea(.container, edges: .horizontal)`).
- **Tabletop playback like Netflix.** Half closed on a table, the video takes
  the raised half and the overlay chrome becomes a persistent panel of large
  tiles on the flat half.
- **Use the space on the open display.** A phone layout stretched across it
  looks poor. Review shows the photo large on one side and everything to
  decide on the other, with the next photos below, and the sidebar steps
  aside (`PrismediaPage.needsWholeDisplay`). Photo grids let short days share
  a line.
- **Readers read like a book.** Open in landscape, every reader shows a left
  and a right page; in portrait, one page. Folded like a book, the gutter
  between the pages covers the fold, so no text or art lies across it.

## Pick the container by the content

| Content | Container | Prismedia screens |
|---|---|---|
| Destinations and a page | `NavigationSplitView`, `.balanced` (the wide shell) | App shell |
| Two related groups that both stay visible | `PrismediaArrangedPanes` (`ArrangementView`, split style) | Now Playing (player · queue), mini player (track · transport), release calendar (month · day), sign-in (mark · form) |
| A list and its selection, or two halves of one long page, when the page has room | `PrismediaWidePanes`: panes when wider than tall and ≥ 800 pt, otherwise the one-column view | Favorites (sections · grid), Stats (metrics · lists), entity detail (overview · sections) |
| Rows of a list | `EntityThumbnailGrid` list mode: as many columns of ≥ 280 pt as fit; folded, one on each side of the fold | Library grids in list mode |
| A feed of cards | adaptive `LazyVGrid` | Library grids |
| Media and its controls, half closed on a table | `onTabletopFoldChange`: media above the fold, a persistent panel below | Full-screen video (`VideoTabletopControlPanel`) |
| Pages of a book | Two pages when wider than tall, one when taller; `onBookFoldChange` widens the gutter to the fold; a Page Layout setting forces one or two | EPUB (`EPUBReaderColumnLayout`), PDF (`PDFReaderSpread`, `PDFReaderPageLayout`), comics (`ComicPageMode.automatic`) |

- `PrismediaArrangedPanes` is the one `ArrangementView` wrapper. Use it on
  regular width only. It falls back to two equal columns on the 27.0 SDK and
  on macOS and tvOS.
- Don't put an arrangement inside a `ScrollView` or `List`, or a split view
  inside an arrangement.
- Inside the shell's detail column a page is roughly phone-width beside the
  sidebar, so most pages stay one column there. Beside the open sidebar the
  column is about 630 pt, which split into two ~300 pt panes looks cramped;
  that is why `PrismediaWidePanes` waits for 800 pt, so its pages split only
  with the sidebar hidden. An arrangement in a column
  that is taller than wide stacks its panes vertically.
- **Folded like a book, the sidebar docks to the fold.** `NavigationSplitView`
  doesn't rebalance on its own; the shell reads `onBookFoldChange` and gives
  the sidebar the fold's `midX` as its width, so every detail-column page sits
  on the right-hand side. Unfolding restores the preferred sidebar width.
- **Let sidebar width scale with Dynamic Type.** Start at 240 pt at the
  default text size. Let native title-and-icon labels grow vertically if
  space is limited. Check longer names like Collections near the bottom
  of the list at the largest text size, including with the sidebar docked.
- **Regular-width detail headers put the poster beside the title**, and fall
  back to the stacked header through `ViewThatFits` when the column can't fit
  the title column (the five-star row) beside the poster, as on one side of a
  folded Duo. The album header works the same way.
- **`ViewThatFits` measures ideal widths, and a title's ideal width is one
  line.** Give a text column `minWidth`/`idealWidth` from what it really needs
  (a rating row, a pair of buttons) or long titles always lose the wide
  candidate. Never use `ViewThatFits` to choose a whole page; size class does
  that (the album page once flipped at 680 pt as the open Duo turned).
- **Size paired Book actions within their pane.** A regular-width window
  can hold a narrow chapter list. Use `ViewThatFits` to try icons and titles,
  then titles alone, then stacked rows. Test by unfolding with the book
  already open as well as by launching directly on the inner display.
- **Phone-width fill buttons hug on regular width.** `MusicPlaybackButtons`
  sizes Play and Shuffle to their labels there instead of stretching them.
- **Custom-view toolbar items switch to a symbol where bars run down the
  side.** `PrismediaVerticalBarReader` reports the preference; the dashboard's
  account menu then shows a titled symbol on the shared glass instead of the
  initials avatar, so it joins the side bar.
- **Keep scrolling controls clear of the vertical toolbar.** A horizontal
  scroll view can draw beyond its safe width. Clip the filmstrip at its
  frame and match its hit area to that rectangle. In book posture, apply
  the fold clearance outside the clipped strip. Verify the selected item
  survives both opening the device and returning to the outer display.
- **Shared files must not end in a top-level `#if os(...)` block.**
  `ModernArchitectureGuardTests` treats that as a single-platform file; put a
  platform-only private helper above the shared type.
- **Attach `.searchable` inside the `NavigationStack`.** Attached outside it,
  the field showed as a tab's search but not in the split view's detail
  column, which is why regular-width Search once carried a second, hand-made
  field. iOS Search now uses the system field above the Browse grid at every
  width; only the Mac keeps a search landing.
- **Browse is an ordinary tab, not `role: .search`.** Its search field is on the
  page. With the role, the side bar could turn the tab into a field of its own,
  and opening a group from Browse left that field stuck over the page.
- **Dock the regular-width player on the page, not around the split view.**
  `musicMiniPlayerDock()` sits on the detail column, so the bar stays beside
  the sidebar and pages gain its height as bottom safe area.
- **Let chip rows use their whole column.** Size utility buttons such as Pin
  to their content and align them at the top of a wrapping group. Use
  `EntityTagsFlowLayout` to fit the actual labels and icons, including at
  larger text sizes. Avoid fixed column counts, maximum content widths and
  truncated labels. Check with the sidebar visible and hidden.
- **The mock server serves `/api/entities/shelf`**, so the dashboard has
  Continue and Recent rails to look at. The iOS dashboard has no hero
  (`showsHero` is off).

## Gotchas we hit

- **`ArrangementView` has no ideal height.** In a `safeAreaInset` or with
  `fixedSize` it collapsed to a sliver and its contents overflowed off the
  bottom of the screen. Size the bar from a hidden copy of its tallest group
  and lay the arrangement over it with `.overlay`
  (`IPadMusicMiniPlayerView`).
- **The sidebar toggle belongs in the detail column.** Only the detail
  column's items join the side bar. The sidebar removes the system toggle with
  `.toolbar(removing: .sidebarToggle)` next to its
  `navigationSplitViewColumnWidth`, and the shell adds a Show/Hide Sidebar
  item to the detail. Applied outside the sidebar view, the removal let the
  column grow to its maximum width.
- **A floating bar shares the bottom with search.** iPhone Duo is a phone, so
  even on regular width the system puts `.searchable` at the bottom, where the
  mini player floats. `EntityGridSearchModifier` (also used by the music
  library) places library search in the navigation bar drawer on regular
  width, and `.suppressesMusicMiniPlayerWhileSearching()` hides the bar during
  any search that still lands at the bottom.
- **Stacked panes need their own content split.** Open in portrait, an
  arrangement stacks its panes, so a pane that holds media plus controls gets
  cramped. Now Playing splits looking (artwork, title) from touching (queue,
  transport, controls) so both orientations and tabletop work.
- **Gestures on media block swipe-to-dismiss.** A tap or drag on Now
  Playing's artwork stopped the cover's swipe down. Leave big media surfaces
  without gestures and put actions in buttons.
- **Tabletop is a fold that runs across the view.** `onTabletopFoldChange`
  reports the division region while it is active and wider than tall, in the
  view's own space with its clearance included; lay media out above
  `fold.minY` and controls below `fold.maxY`. Book-fold and flat report nil,
  so the overlay layout stays. The overlay arrangement style's `axes` option
  exists but has no published docs, so the player reads the fold directly.
- **Chrome stays while it's being used.** The player's auto-hide restarts
  from `isScrubbing`; any new control that the person holds (a slider, a
  drag) must suspend auto-hide the same way.
- **Release the cover display's landscape request when unfolding.**
  Only wide video on a compact phone window requests landscape. When the
  window becomes regular in both dimensions, restore the previous scene
  geometry and orientation mask so the player can enter tabletop mode.
  Test by starting on the cover, opening the Duo and turning it with the
  hinge partially folded. Launching directly into tabletop misses this case.
- **A pane may be half a folded column.** Docked beside the sidebar on a
  book-folded Duo, the detail column is about 390 × 670 pt and an
  arrangement stacks its panes, so each gets roughly 300 pt. Size repeating
  rows from the pane's measured height between a compact and a comfortable
  row (the release calendar's weeks run 32–52 pt) and scroll only below
  that.
- **Readium ignores the column setting below 960 px.** ReadiumCSS applies
  `--USER__colCount` only from 60em, so on the 951 pt open Duo two columns
  never appeared. `EPUBReaderColumnLayout` sets the reading system properties
  (`colWidth` as a floor, `colCount` as a maximum) instead; Readium fixes them
  when the navigator is created, so a Columns change applies on reopen. Each
  column carries the page gutter on both sides, which puts the gap on the
  fold without measuring it.
- **PDFKit page margins are in page points.** A fold-wide gap shrinks with
  the fitted scale, so `PDFKitDocumentView` recomputes `pageBreakMargins` on
  every `PDFViewScaleChanged`. Setting `scaleFactor` turns `autoScales` off,
  and a new display mode leaves `scaleFactorForSizeToFit` stale until
  `layoutDocumentView()`: lay out, scale, then turn auto scaling on.
  `displaysAsBook` centres a lone cover across the fold, so the reader adds
  blank sides to the open document instead (`PDFDocument.applyBlankSides`,
  canvas-coloured `PDFReaderBlankPage`s). Address pages with `contentIndex`,
  `contentPage` and `contentPageCount`, never PDFKit's own indexes.
  `displaysRTL` mirrors both spreads and the single-page swipe.
- **A lone page keeps to its side of the gutter.** In a two-page comic
  layout the cover sits on the right and a last odd page on the left
  (`ComicReaderNavigation.spreadSlots`); only double-page art spans both.
  Reading right to left mirrors the spread, so a manga's cover sits on the
  left, and the toolbar arrows point the way the pages turn.
- **Comic reading direction is a per-series choice.** Automatic follows the
  direction the library recorded; Left to Right / Right to Left override it
  and persist under the manifest's `seriesID` (the ordered sequence's root)
  in `ReaderPreferencesStore`, so every chapter of a manga reads the same way.
- **A page-layout change rebuilds the EPUB navigator.** Readium's
  reading-system column properties are fixed per navigator, so
  `ReadiumEPUBReaderSession.apply` swaps in a new one at the accepted
  location instead of waiting for a reopen. The two columns are the two
  pages; no drawn spine (one was tried and removed as a fake seam).
- **Reader chrome overlays the pages.** It auto-hides after 2.8 s, but stays
  up under `-prismedia-ui-testing`, so captures show the side bar over the
  right page.
- **`containerRelativeFrame` resolves against the scroll view, not the
  grid column.** List rows size their artwork as a fraction of the container,
  so in two columns the artwork came out twice as big. The list grid passes
  its column count down as `entityListColumnCount` and the card divides by it.
- **An animated column change makes a lazy grid open part way down.** While
  the sidebar slides to the fold the list's width changes frame by frame; the
  switch from two columns to one landed mid-slide and the scroll view
  followed a reflowed row down the list. `ScrollPosition(edge: .top)`,
  `defaultScrollAnchor` and re-pinning the top all failed (re-sending the same
  edge is a no-op, and a new one is ignored mid-reflow). Giving the grid a new
  `.id` per column count and setting the width inside
  `withTransaction(\.disablesAnimations, true)` fixed it.
- **`ScrollGeometry.containerSize` already leaves out the bars.** It is the
  scroll view's size without its `contentInsets`, so subtracting them again
  made the photo timeline think the screen was 199 pt shorter than it is.
  `visibleRect` does include what the bars cover.
- **No lazy stack nested in a scrolling page.** The book page's chapter list
  was a `LazyVStack` inside the page's `ScrollView`; its height was an
  estimate that changed by a thousand points as rows loaded and unloaded
  whenever it scrolled into view, and every change snapped the page to the
  top, so a 105-chapter book could never be scrolled past it. Lists inside a
  page are plain `VStack`s (`BookChapterListSection`), and so are the page's
  own columns (`EntityDetailView+StandardContent`), which hold two or three
  views and gained nothing from laziness. Grids of uniform cells
  (`EntityThumbnailGrid`) estimate consistently and may stay lazy.
- **Page state belongs to views that exist, not to who appeared last.** With
  the keyboard up in a sheet, the fold brings the old shell's page back for a
  moment after the new one has taken over, so `onAppear`/`onDisappear` arrive
  in any order, and a page under a pushed one counts as disappeared.
  `PhotosContinuity` counts living views through an object each page holds in
  `@State` and drops the state a second after the last one is gone. The
  router works out from its path whether the sidebar steps aside.
- **Don't store a choice made from a passing width.** Widths change several
  times during a fold. Keep what the person chose and derive the rest.
- **Fit playback actions to the detail pane.** In `MusicDetailHeader`,
  `ViewThatFits` moves both buttons below the artwork when the sidebar
  leaves too little room. Give the text column an ideal width and let it
  grow. Check the title and the longer Resume label on the outer display
  and with the sidebar docked at the hinge.
- **Measure the background in its own pane.** On a book-folded Duo the
  enlarged album cover can bleed past the contrast gradient. Keep the
  artwork and gradients in one measured, clipped background so the fold
  never leaves a vertical seam across text or controls.
- **Sheets and covers of a page close with its shell.** Present them above the
  shell, inside both playback hosts, so a photo opened there can still play.
- **An empty section never runs its `.task`.** Attach loading to a view that is
  always there.
- **Gate 27.1 APIs twice.** Both Xcodes ship the same Swift compiler, so use
  `#if os(iOS) && canImport(SwiftUICore, _version: 8.0.85)` plus
  `if #available(iOS 27.1, *)`, and keep the 27.0 build compiling.

## Checking on the iPhone Duo simulator

1. Build with the 27.1 SDK:
   `DEVELOPER_DIR="/Applications/Xcode 27.1.app/Contents/Developer" xcodebuild -project Prismedia.xcodeproj -scheme PrismediaiOS -destination 'id=<duo udid>' CODE_SIGNING_ALLOWED=NO build`,
   then `xcrun simctl install` the app. A 27.0 build runs letterboxed with
   horizontal bars.
2. Run `python3 Scripts/mock-server.py` (port 8899) and launch with
   `xcrun simctl launch <udid> com.pauljoda.Prismedia -prismedia-ui-testing -prismedia-reset-session`,
   passing `SIMCTL_CHILD_`-prefixed environment:
   - `PRISMEDIA_UI_TEST_SESSION_SERVER=http://localhost:8899` and
     `PRISMEDIA_UI_TEST_SESSION_TOKEN=mock-session-token` sign in.
   - `PRISMEDIA_UI_TEST_MODE_ID` / `PRISMEDIA_UI_TEST_DESTINATION_ID` open a
     destination (`video`/`movies`); `PRISMEDIA_UI_TEST_ENTITY_ID` /
     `PRISMEDIA_UI_TEST_ENTITY_KIND` open a detail page.
   - `PRISMEDIA_UI_TEST_MODE_ID=manage` with
     `PRISMEDIA_UI_TEST_DESTINATION_ID=release-calendar` opens the calendar;
     the mock serves releases across the month, two of them today.
   - `PRISMEDIA_UI_TEST_OPEN_READER=1` opens a book's reader from its detail
     page. With `PRISMEDIA_UI_TEST_ENTITY_KIND=book` the mock serves an EPUB
     (`edededed-…`), a two-page PDF (`dfdfdfdf-…`) and a seven-page comic
     (`cacacaca-…`); `PRISMEDIA_MOCK_COMIC_NO_COVER=1` on the mock opens the
     comic on a two-page spread instead of its cover, and
     `PRISMEDIA_MOCK_COMIC_RTL=1` records it as reading right to left.
     `PRISMEDIA_MOCK_PDF_PAGES=6` gives the PDF numbered pages for checking
     spreads, and `PRISMEDIA_MOCK_PDF_RTL=1` marks it right to left.
   - `PRISMEDIA_UI_TEST_HIDE_SIDEBAR=1` starts the wide shell with the
     sidebar hidden, for checking the full-width layouts.
   - The mock serves favorites (movies, a series, an EPUB and a comic), Stats
     top entities and recent events, and `POST /api/entities/thumbnails` for
     their artwork. Favorites asks for kinds comma-joined (`kind=a,b`).
   - `PRISMEDIA_UI_TEST_MUSIC_TRACK_ID` and `…_TITLE` start a track;
     `PRISMEDIA_UI_TEST_SHOW_NOW_PLAYING=1` opens Now Playing and
     `PRISMEDIA_UI_TEST_COLLAPSE_MINI_PLAYER=1` collapses the mini player.
3. Capture each display with `xcrun simctl io <udid> screenshot --display=<uuid>`.
   The display UUIDs change on every `simctl io <udid> enumerate`, so look
   them up each time: the 2007 × 2853 port is the inner display and
   1398 × 2034 the outer. A tiny all-black capture means that display is off.
4. In Device Hub, select the test Duo and use Computer Use to click the
   buttons below the device by their visible positions. The right-hand group
   has Rotate, Closed, Partially Open and Open. Capture a fresh screenshot
   after each change. The accessibility action can succeed without moving
   the hinge. Click the visible control on the simulator screen if a tap on
   an accessibility target misses the inner display.
5. Check that playback stays visible above the synopsis on the open display.
   Rotate a partially open Duo to check tabletop contrast with the system in
   light mode. The separate fullscreen host needs the app's dark appearance.
   Compare the time shown before exiting with the bookmark on return.

Check every changed screen closed, open flat, open in portrait and
book-folded.
