# Changelog

## 1.11.2

Kit

- Uses Retro Nim UI 0.99.63. Getting the GPU back after Android took it away is now part of the kit, so the code for it in
  Qaws is gone.
- Less memory with Vulkan while nothing is drawn. The buffers that grew for a heavy frame shrink again.
- Lists that are thrown move more evenly.

Typing

- Fixed: with a keyboard at a tablet, an arrow, Home or Backspace inside a word moved the word with the cursor.
- TalkBack reads what you type letter by letter.

CI

- The run of main no longer waits for the run of the tag, and only one run at a time can publish a version.
- `tools/build-apk.sh` builds `retroapk` again when the kit is newer. It packed the Java part of the older kit before.

## 1.11.1

Private space

- Fixed: a Peek or quick window from the private space stayed on the screen after the space was locked. It closes now, like
  the cards that show something of a private page.
- Fixed: the media notification, which Android also shows on the lock screen, named the site of a private page. It only says
  *Private page* now. The same for notifications from private pages.
- Fixed: a page in such a window was not treated as private everywhere. Its zoom level, its icon and its search engine could
  be saved.

Peek and quick window

- Shortcuts work on the page you see. Reload, back, forward, zoom, print and copy link went to the page behind it.
- Commands that need a tab, for example find, pin, reader and split view, turn the window into a tab first.
- A tab, a space or a panel that you open comes to the front. It stayed hidden behind the window.

Back button

- Back closes the downloads list. It went back in the page or left the app.
- With two windows open, Back always closes the one in front.

Graphics

- Fixed: when Android took the GPU away for a moment, for example because its driver restarted, the UI stayed slow until the
  app was closed. Qaws gets the GPU back by itself now.

Kit

- Uses Retro Nim UI 0.99.62. The page behind a dialog is dimmed, and bold text in the system font uses the real bold letters.

Tests

- New test that opens every window, card, menu and question and closes each with Back and with a tap beside it.
- Random input now also changes the window size, sends the app to the background and reports low memory.

## 1.11.0

Private space

- New: the private space is always beside your other spaces, one tap away. It is the last one in the row, also when not
  all spaces fit. It uses no memory until you open a tab in it. Turn it off in Settings, Spaces, *Always Show the Private
  Space*.
- An empty private space needs no unlock.
- The last normal space can no longer be deleted while a private space is open.

Fewer reloads

- Fixed: after one low memory signal from Android, Qaws put all hidden tabs to sleep, even with most of the memory free. Now
  it gives memory back in steps: first the images of hidden pages, then the oldest tab, one at a time.
- A tab with a half-written message or form does not go to sleep by itself. Awake Tabs shows it as *Has text you typed*.
- A sleeping tab starts to load while your finger is still on it, and the last used tab when the tab list opens.

Lighter pages

- The script that runs in every page is 40% smaller. The reader, area screenshot, Markdown copy and similar tools are loaded
  when you use them.

Fixed

- With more spaces than fit in the row, a tab dragged onto a space icon could land in another space.
- The reader, area screenshot and page outline waited forever on error pages, PDF files and pages that hang. They now say
  that they do not work there.
- Link Letters closed by themselves on pages with a banner that scrolls all the time.
- Link Letters gives the keys back after four seconds if a page does not answer.
- Dropping files from an app that does not answer no longer blocks later drops.
- A tap beside Peek or the quick window did not close it.

Tests

- Ran the app with AddressSanitizer and UndefinedBehaviorSanitizer and random input. No memory errors.

## 1.10.0

Link Letters

- New: press `Alt+F` and every link, button and field on the page gets one to three letters. Type them to open it. Hold
  Shift with the last letter to open a link in the background. Esc or Back closes the letters.

Files from other apps

- New: drag files from a file manager in split screen onto the upload area of a page. Up to 50 files and 200 MB at once.
- Text dragged from another app can be dropped into a field of a page.

Fixed

- The on-screen keyboard stayed open when a tab or the quick window was closed while one of its fields was active.
- On a slow device the keyboard could cover the field you tapped. The page now scrolls to it.
- App shortcuts did not work in the quick window until the page was tapped.
- The sidebar's bottom buttons covered the favorites while the keyboard was open. The favorites are hidden there now.
- Error pages shorten a very long address, so the button stays in view.
- Android 11 and older: the page could stay at its old position when split screen started.

Privacy

- New: Settings, Privacy, Qaws Connections lists every server Qaws and its engine contact, what is sent, if it is on, and how
  many requests were made since the start. A test fails if the code contacts a server that is not in the list.
- The engine no longer asks Mozilla for the country of the device (location.services.mozilla.com). I found this request
  while checking the list on a test device. Checks of downloaded files at Google are turned off too.
- Rewrote PRIVACY.md in plain words.

Report a Problem

- New: Settings, About, Report a Problem prepares a GitHub issue with your description and the diagnostics. You check it
  there before you send it. It can also be sent by e-mail or copied.
- The diagnostics no longer contain a site name when a custom style has an error, and addresses in error messages are
  removed.

Texts

- Rewrote the first steps and the keyboard list in the README, and the description for the app stores.

## 1.9.3

Keyboard

- Fixed: the keyboard could stay closed when the address bar was opened again. Qaws told Android to show, hide and show it
  within three frames. Now it is requested once.
- A page that loses the focus can no longer close the keyboard of the address bar.
- The keyboard stays open when one text box follows another, for example from the command bar to a new note.
- If Android does not show the keyboard, Qaws asks again, up to three times.

Notes

- Fixed: the link dialog had no margin on a phone.

Screen readers

- TalkBack reads the letters you type or delete in the app, not the whole box each time.

Stability

- Fixed a crash when the device has no graphics memory left.
- Fixed a crash when a notification was removed or a sound played while the app was closing.
- Starting background work no longer blocks the app on a busy device.

Under the hood

- Updated to Retro Nim UI 0.99.61. Images and zip files unpack faster.

## 1.9.2

Clearer names

- Renamed about 400 buttons, settings and messages to the words other browsers use. Some examples: *Copy Diagnostics*,
  *Link Rules*, *Awake Tabs*, *Developer Tools*, *Import Passwords*, *Block Ads and Trackers*.
- Rewrote about 500 Arabic texts so they say the same as the English ones.
- Shorter descriptions in the settings, so they are not cut off.

Command bar

- Fixed: the list could move under your finger when search suggestions arrived, so the wrong row opened.
- Fixed: a row chosen with the arrow keys was lost when suggestions arrived, and ignored when editing an address.
- Fixed: tabs that were just archived or closed stayed in the list, and tapping them did nothing.
- On a phone, and when editing an address, no row is selected before you type.

Phone

- The number on the tabs button also counts open pinned tabs.
- A tip waits while a menu, the downloads or the tab list is open.

Pages

- Fixed: the toolbar kept the old color when a page switched between light and dark without a reload.

Sync, backup and updates

- Fixed: after restoring a backup from another device, both devices used the same sync id and hid each other's tabs. A
  restored backup now keeps the sync, update and `qaws` command settings of this device.
- Fixed: duplicate devices when a sync app like Syncthing keeps a second copy of a file after a conflict.
- Fixed: settings out of range in a backup could crash the app.
- Adding a backup is now all or nothing. If the storage is full, nothing is added.
- A backup no longer contains the key of the `qaws` command.
- The sync page shows the time of the last sync, says when the server rejects the password, and warns about a WebDAV
  address without https.

Network

- Favicons are only loaded by the engine, with the user's DNS and privacy settings. Before, the app loaded missing ones
  itself. Addresses in the local network are not loaded for other sites.
- A new block list is checked before it replaces the old one.
- Size limits for favicons, sync files, feeds, suggestions, updates and `qaws` command requests.

Under the hood

- Updated to Retro Nim UI 0.99.60, with smoother scaled images.

## 1.9.1

Stability

- Fuzz tested the engine events (over 2 million messages with missing, wrong or huge values) and all file imports:
  backups, passwords, bookmarks, feeds, spaces and synced tabs. The fixes below come from that.
- Fixed a crash in the date, time and color pickers with invalid values.
- Fixed a freeze with very long `data:` URLs.
- Invalid parts in events and saved files are skipped, the rest still loads.
- Pages that keep opening dialogs: after the third one there is a *Stop This Page's Messages* button. Reload the page to
  allow them again. Long messages scroll and the buttons stay visible.

Large text

- Rows overlapped and names were cut with a system text size of 130% or more. The whole UI now scales with the text, as
  far as the screen allows.

Site permissions

- The site card shows the permissions for location, notifications and third-party cookies, and they can be changed there.

Crash info

- *Copy the Diagnostics* (Settings, About) includes the reason from Android if Qaws crashed, and the number of crashes in
  the last week. Needs Android 11. Nothing is sent, the text is only copied to the clipboard.

Other changes

- A setting opened from the search is always scrolled into view, also on slow devices.
- A tip no longer overlaps a message at the bottom.
- Memory of the UI process stays flat in a test with 540 tabs: 145 MB at the start, 147 MB at the end.

## 1.9.0

Data safety

- Fixed data loss on a full device: files are written to a temporary file first and then renamed. Qaws shows a message if
  the storage is full.
- Daily copies of spaces, tabs and notes for the last seven days. Restore one in Settings, General, *Go Back to an Earlier
  Day*, with undo. If the current file is damaged, the newest valid copy is loaded automatically.
- An older save can no longer overwrite a newer one. Drawings are saved when leaving the app.

Crash recovery

- After two failed starts the last page is not opened, after three Qaws uses OpenGL for one start.
- A page that Android closed in the background reloads by itself. A crashed page in the foreground reloads once, then asks.
- Fixed: after a page crash on a phone, the bottom bar did not react to touch.
- Fixed: fullscreen video stayed open after a page crash.
- A page with a script that hangs shows *This page is busy* with a stop button.

New

- Hold Back to see the history of the tab. On a phone, Back on the first page of a tab shows the forward pages.
- The command bar offers the copied link. On Android 12 and newer it is read only when you tap it.
- Zoom is saved per site and used in all tabs. Existing zoom levels are kept. Not saved in private spaces.
- Messages at the bottom of a phone wrap to several lines and move to the top while the keyboard is open.

Under the hood

- Tested with random system errors (20% of file, network and thread calls) and random touches in four window sizes.
- Updated to Retro Nim UI 0.99.59, which includes the Vulkan and keyboard fixes. The patched copy of the kit from 1.8.1
  is removed.

## 1.8.2

Text input on a phone

- Fixed: the hint of a search field stayed visible while typing, because the keyboard keeps the current word until it is
  finished.
- Search in the settings, library, notes, tabs and find on page updates with every letter.
- Fixed: cleared text came back with the next letters.
- The fix for the kit is in the patched copy (tools/kit.py).

## 1.8.1

Flickering on phones with Vulkan (#1)

- Fixed the flicker while scrolling in the settings. Android's Vulkan passes the changed area with a flipped y axis, so the
  wrong part of the screen was refreshed. Qaws no longer sends the changed area. The fix in 1.7.2 was for a different
  problem.
- Fixed black or white blocks with upside down text on a OnePlus 15. The shader that scrolls lists used uninitialized
  values. The bug is in Retro Nim UI 0.99.58, so this version uses a patched copy (tools/kit.py) until the next release.
- Fixed: the last sections of the settings were not reachable on a phone in landscape.

## 1.8.0

Separate data per space

- Each space has its own history, start page, closed tabs, reading list, recent tabs and command bar results.
- The library can show *This Space* or *All Spaces*. Clear removes only the visible items.
- Existing data is assigned to the space it most likely belongs to.
- Can be turned off in Settings, Spaces, *Each Space Keeps to Itself*.
- When the history or archive is full, the oldest entries of the largest space are removed first.
- Merging a backup also imports the history of its spaces.

Private spaces

- Fixed: favorites of a private space and visits to them were saved. Old ones are removed.
- The command bar no longer learns from input in a private space.

Security

- Long host names are cut at the start, so accounts.bank.com.other.net shows as "...com.other.net".
- The URL uses the full width of the bar on a phone.

Fixes

- Leaving with Back and opening Qaws again right away could crash. Back now moves the app to the background.
- Undo restores the right tabs in their space.
- Reopening a closed tab from the command bar always opens the selected one.
- With 2000 tabs in the archive, archived tabs kept running in the background.
- Reading list items saved from a private space go to the previous space.

Phone layout

- Long button rows wrap, and long choices are shown as a list.
- Fixed cut names in the library, start page, prompts, add-ons, settings and speed test.
- Messages are shown above the bottom bar.
- Screen reader labels for lists, sliders and the URL field.

## 1.7.2

Scrolling on phones (#1)

- List rows show the pressed state after a short delay, so they no longer flash when a scroll starts.
- Smoother slow scrolling on high density screens.
- Long names in the settings no longer overlap the switches.

URL input on a phone

- Uses the URL keyboard without autocorrect and automatic spaces.
- Results update while the keyboard is still composing a word.
- Site search by keyword works without Tab: "yt cats".

Fixes

- Android 16 with three-button navigation: one press of Back was handled twice.

Build

- Updated to Retro Nim UI 0.99.58 and its own Android toolchain files. The NDK is no longer needed, also on GitHub.

## 1.7.1

WebGL

- Fixed: WebGL and accelerated canvas were off since 1.2.0, unless Speed was set to Fastest.
- Changed engine settings are used from the first start after an update.

Smaller download

- Removed the unwind tables from the engine library: 15 MB less installed, 4.5 MB less to download.
- 28 MB of constants in the engine are no longer mapped as executable.

## 1.7.0

Page isolation

- Pages run in Android's isolated processes, without access to files, camera or other device features. Video and DRM still
  work, which needed a change in the engine. Can be turned off in Settings, Privacy, *Locked Page Processes*, and is turned
  off automatically on devices that do not support it.

Password import

- *Bring Passwords* imports CSV files from Chrome, Edge, Firefox and password managers, shows a summary first, and can
  delete the file afterwards.

Security

- Fixed: with an intent link, a page could give another app access to files of Qaws, if the user confirmed opening that
  app. Found in my own review, I know of no case where it was used.
- Saved passwords and addresses are locked when you leave them and hidden in screenshots. A copied password is cleared from
  the clipboard after a minute.
- Protection against overlays of other apps during permission prompts. Allow is enabled after half a second.
- Downloaded APKs show their source before the installation, and file names cannot hide the real type.
- Excluded from Android's cloud backup. Use *Back Up Everything* instead.
- No downgrades through the in-app update, and no scripts in PDF files.

Engine updates

- A nightly GitHub workflow checks for a new engine version, builds and tests it, and opens a pull request.

Smaller download

- Removed unused engine parts: 97 languages, devtools server, remote control and machine learning. 5 MB less to download.
  Remote debugging from a computer is no longer available.

Fixes

- Muted autoplay videos sometimes did not start on fast pages.
- Smooth scrolling in long password lists.

## 1.6.0

DRM video

- Sites get the real HDCP level of the device.
- If a protected video does not start, Qaws explains why and shows options, once per site.
- *Video on This Device* in Settings, Privacy tests playback and DRM and lists the supported formats.

Accessibility

- Screen readers can read the page content: headings, links, fields and buttons.

New

- Add a site to the home screen with its own icon.
- Address autofill, encrypted on the device. Payment cards are never saved.
- QR codes: scan with the camera or from an image, and share a page as a QR code. Wi-Fi codes show the network and the
  password.

Fixes

- A saved password was not always filled in after a tap.

Documentation

- New README with features, installation and limits.

## 1.5.1

Video

- Fixed DRM video (Widevine L3), which did not work on any device. Sites that need L1 or allow only certain browsers still
  refuse.
- Fixed MP4 (H.264) videos that failed with "the file is corrupt".
- Hardware decoding where the device supports it.

GitHub

- Fixed the APK build: GeckoView is downloaded from Mozilla's own Maven repository.

## 1.5.0

User agent

- *Open as Another Browser*: Chrome, Edge, Safari, Firefox or a custom user agent, per site or for all sites.
- Detects pages that reject the browser and offers to open them as Chrome.
- Open a page in another app from the site card.

Memory

- Fixed a leak in the engine of about 400 KB for each closed or sleeping tab. Putting 24 tabs to sleep now adds 1 MB
  instead of 10 MB.
- The accessibility tree is only created while a screen reader is on.

GitHub

- The release build needs only one secret, the signing key, and checks it first.
- A version pushed together with its tag is built once.

## 1.4.2

Performance

- Two thirds of the UI frame time was the check for the system dark mode. It is now cached and updated by an event, same
  for the language.
- Updated to Retro Nim UI 0.99.54, 20% less time per frame on a normal page.
- Page snapshots are taken once when leaving a tab instead of after every scroll. Can be turned off in Settings, Speed.
- Fewer white areas when scrolling fast on large screens.
- Speculation rules: pages can mark the next page for prefetching.
- The engine's memory error sampling is off.

New

- *Smoother Pages* in Settings, Speed renders pages with 25% fewer pixels. Off by default.

Smaller download

- Removed the engine's crash reporter: 4 MB less to download, 10 MB less installed.

## 1.4.1

Performance

- Faster start: the block list with 20,000 sites is no longer loaded and parsed before the first page.
- Switching to an awake tab takes a few frames instead of a quarter of a second.
- Tabs stay awake longer on devices with more memory: one hour with 12 GB, 30 minutes with 8 GB.
- Only the last tabs keep their surface, about 50 MB each on a tablet.
- Links from other apps load before the add-ons start.

Speed report

- Shows server response and first paint of the first page, the last ten starts, scroll smoothness, free memory and
  processes without a memory value.
- Fixed wrong times for switching to an awake tab.

## 1.4.0

Command bar

- Site search with a keyword and Tab, for built-in sites and for sites you visit. Bangs like `!yt cats` work too.
- Currency, unit conversion and emoji search in English and Arabic: `100 usd`, `5 كم بالميل`, `:fire`.
- Shortcuts for new documents (Google Docs, Word, Gist and more) and voice search.
- Text that looks like a password, email, card or phone number is never sent for suggestions.
- On a results page the bar shows the search words instead of the URL.

Tabs

- Tab switcher with previews (`Ctrl+Tab`), and `Ctrl+Alt+↑` / `↓` to go through recent tabs.
- Select several tabs to move, share, group or close them.
- Undo for sidebar changes.
- *What Is Awake* lists awake and sleeping tabs with the reason.
- Archive time and login profile per space.
- Compact rows, unread counts and reading progress.

Link rules

- Open links in a certain space, the last used space, the quick window or a new tab, by site or URL pattern.

Sync

- Tabs from your other devices, and send a tab to a device. Uses an encrypted file in your own synced folder or on a WebDAV
  server, without an account.
- Export and import a space as a file. Import links from any text.

Pages

- Forced dark mode for light sites.
- Area screenshots, and selected text as an image.
- Page outline, copy as Markdown, viewer for Markdown and JSON files.
- *Repair This Site* with fixes to try.

Media

- One list for all playing tabs. Picture in picture with speed, seek and subtitles.
- Options to hide Shorts, suggestions and comments on YouTube.

Privacy

- Private spaces are locked with fingerprint, face or PIN and hidden in the recent apps.
- More block lists, custom rules and a choice of secure DNS providers.
- Delete the last hour or today from the history. Skip AMP pages.
- Detects public Wi-Fi login pages, and reloads failed pages when the network is back.

For developers

- Live folders for GitHub and GitLab pull requests and issues.
- User scripts, and remote debugging from Firefox.
- `qaws` command for Termux with MCP support. Off by default, local only, needs a key.

Other changes

- Cleaner download file names, and a notice if the file already exists.
- Padding in phone dialogs.

## 1.3.0

Fixes

- Copy, Search, Add to Note, Ask and Share did not work on selected text.
- The login card kept coming back while typing. It is now a small bar above the keyboard.
- Favicons work in all formats: SVG, ICO, data URLs and icons that load late.
- Black page after the start.
- Split view: all panes are restored after a start.
- A tap outside a card no longer reaches the page.
- A failed page keeps the tab title.

Downloads

- Several connections per file, pause and resume, also after a restart.
- Downloads button with progress. Open the file or its folder.
- Images, PDF, text and HEIC photos open in Qaws.

Performance

- The last snapshot of a tab is shown while it loads.
- The most likely page is preloaded while typing.
- Command bar search is six times faster.
- Speed test in the settings.

New

- The window uses the measured color of the page top.
- Split view: marked active pane, swap, rotate and equal sizes. `F6` switches panes.
- Start page with frequent sites, recent tabs and the reading list.
- Space names below the icons. Photos as icons for spaces and tabs.
- Drag tabs with a finger into folders and spaces.
- Pull to refresh, search in the settings, tips.
- Password editing, and *Never for This Site*.
- Paste button in the notes.
- *Back Up Everything* and restore.
- In-app updates from GitHub, off in store builds.
- Option to trust user certificates.
- Target SDK 36.

## 1.2.0

Phones

- Full width page with a bottom bar for tabs, back, URL, new tab and page menu. It hides while scrolling.
- Swipe the URL sideways to change the tab, or up for all tabs. Long press to copy, share or paste.
- Command bar above the keyboard, and all panels adapted to small screens and landscape.
- Mobile sites by default. Fullscreen video rotates the screen.

Foldables

- Switches between phone and tablet layout without reloading the page.
- Half open: page on one half, sidebar, notes or video controls on the other.
- Dialogs avoid the hinge.

Tablets

- Icon rail next to the page on small tablets and in portrait.

Memory

- 288 MB instead of 368 MB with one page, 366 MB instead of 442 MB with four tabs, measured on the test device.
- No crash reporter process, and an add-on process only if an add-on is installed.
- The GPU process is optional.
- In the background only two extra tabs stay awake.

Performance

- The engine starts with the app process, so the first page starts loading about 20% earlier.
- The keyboard of the command bar no longer resizes the page.

Fixes

- The status bar stayed visible over fullscreen video.
- Gray overlay on the page after a key press on a hardware keyboard.
- Crash while closing the app.
- The number of blocked requests now includes the engine's tracking protection.

## 1.1.1

Update to Retro Nim UI 0.99.51

- Almost no CPU use in the background.
- The engine frees memory after 8 seconds in the background without media (60 seconds with Speed set to Fastest).
- The keyboard no longer opens when coming back to a page.
- A link from another app loads only that page, not the last tab too.
- Opening Qaws from the recent apps no longer repeats an old link.
- Correct icon in the status bar and the notification.
- Faster loading of Chinese, Japanese and Korean fonts.

## 1.1.0

Fixes

- Crash (`QawsPage cannot be cast to ViewParent`) with an accessibility service turned on.
- The page behind was drawn above a peek on some tablets.
- Links from other apps opened only after touching the window.
- The counter for blocked requests did not work.
- New pages could be black before the first paint.

Window

- Sidebar can collapse to icons, hide completely or move to the right.
- Settings button in the sidebar.
- Colors per space (one to three colors), from the page, from the wallpaper or none.
- Page action buttons of your choice in the sidebar and the toolbar.
- Site card with page actions and load times.
- Overview of all spaces (`Ctrl+Shift+A`), and custom icons for tabs and folders.
- System file picker for open and save.

Notes

- Docked or full page (`Ctrl+Shift+S`), saved while typing.
- Checklists, headings, lists, quotes and links with Markdown shortcuts.
- Add selected text, a page screenshot, a link or all open tabs.
- Notes for the current page are listed first. Pin, search, share and export.

Pages

- Reading list with offline articles, and drawings on a sheet or a screenshot.
- Live folders for feeds, and grouping of today's tabs by site.
- *Ask About This Page* opens the assistant of your choice next to the page.
- Custom shortcuts in the command bar, page source, and hidden cookie notices.
- Recommended add-ons, with a one-tap fast set.
- Tablet or desktop mode per site. Netflix opens in tablet mode, with a link to its app if it refuses the browser.

Performance

- Blocking runs inside the engine without a script.
- Sites without a login share processes.
- Accessibility tree only for real screen readers.
- Highest refresh rate, direct touch input and no double-tap delay.
- Memory setting: Least Memory, Balanced or Fastest.
- APK size reduced from 116 MB to 96 MB.

## 1.0.0

First release: an Arc style browser for Android tablets with GeckoView 162.

- Sidebar with favorites, pinned tabs, folders and today's tabs, drag and drop, and swipe between spaces.
- Spaces with name, icon, color and optional own logins. Private spaces.
- Split view with up to four pages, peek, and a quick window for links from other apps.
- Command bar for tabs, history, commands, calculator and search.
- Firefox add-ons with permission prompts, toolbar buttons and popups.
- Ad and tracker blocking, HTTPS-only mode, encrypted passwords.
- Reader, on-device translation, dark pages, custom styles per site and hiding of page elements.
- Downloads, notes, archive, PDF, printing and full page screenshots.
- Picture in picture and background playback with the system media controls.
- Read aloud.
- Preconnect while typing, and no slow HTTPS record lookups.
- English and Arabic, light and dark theme.
