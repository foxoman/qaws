# Changelog

## 1.1.1

Built on Retro Nim UI 0.99.51, which mends six things Qaws had to work round.

- Away from the screen Qaws rests: next to no processor time, and with a sound playing only the sound's own.
- Away with nothing playing, the engine gives its spare memory back after 8 seconds (60 when Speed is set to Fastest).
- The keyboard opened by itself on coming back to a page. It does not now.
- Opened by a link from another app, Qaws loads that page alone, not the last tab too.
- Opened again from the recent apps, it no longer opens an old link once more.
- The window is ready for pages from its first picture, so it is not made again as the first page shows.
- The bow stands in the status bar and on the notification, where there was a white square.
- The first Chinese, Japanese or Korean title takes a tenth of the time and memory it did.
- In a tab's menu the row that opens another looks like the rows beside it.

## 1.1.0

Mended

- The app stopped (`QawsPage cannot be cast to ViewParent`) on a tablet with any accessibility service
  on, not only a screen reader.
- The page behind was drawn over a peek on some tablets. Pages now have a set order.
- Links from other apps could wait until the window was touched. They open at once.
- "Kept out of this page" never counted anything.
- A new page could be black for a moment before its first picture.

The window

- The sidebar's button puts it away and brings it back, one press each. Put away, it is a strip of
  small icons (or hidden). It can stand at the right.
- Settings has a button, in the sidebar and on the strip.
- Colors: each space's own (one, two or three colors, or a ready set), the page's, the wallpaper's, none.
- Buttons at hand: the page's tools you choose, in the sidebar and on the page's bar.
- A site's card with its tools as tiles, and how fast the page came.
- Every space at once (`Ctrl+Shift+A`). A tab's or a folder's own icon.
- Files are opened and saved with Android's own picker.

Notes, made again

- Beside the page, or large, with their list (`Ctrl+Shift+S`). Kept as you write.
- Things to do with boxes to tick, headings, lists, quotes, links. `[] `, `- `, `# ` and `> ` begin them.
- Add to Note on words chosen in a page, a picture of the page, its link, every open tab.
- A note knows the page it is about, and comes first when you are there again. Pin, find, share, save.

More to do with a page

- Read Later: articles kept whole on the tablet. Easels: a sheet, or a page's picture, to draw on.
- Live folders: a site's newest pages, twice an hour. Tidy: today's tabs put by their sites.
- Ask About This Page: opens the assistant you choose beside the page, with its address.
- Your own words in the command bar. Cookie notices hidden, if you want. Page source.
- Add-ons for speed, for work and for video to pick from, and the fast set in one press.
- Each site can be shown as a tablet or a computer. Netflix begins as a tablet, and when it refuses
  the browser Qaws says so and offers Netflix's app.

Speed

- Ads are stopped by the engine itself: no request waits for a script.
- Sites share processes unless you sign in to them, and new ones start from a ready copy.
- The engine's page tree for accessibility is made only for a real screen reader.
- The screen's fastest rate, touches read as they come, no wait for a second tap.
- Least Memory, Balanced or Fastest: how the engine spends memory.
- The APK is 96 MB, from 116.

## 1.0.0

The first one: a browser for Android tablets in the manner of Arc, on GeckoView 162.

- The sidebar: favorites, pinned tabs, folders, today's tabs, drag to order, a swipe to the next space.
- Spaces with a name, an icon, a color and, if you want, sign-ins of their own; private spaces.
- Up to four pages side by side; a peek at a link; a quick window for links from other apps.
- The command bar: tabs, history, commands, a calculator and searches found together.
- Firefox's add-ons: put in from Mozilla's site, what they ask said first, their buttons and popups.
- Ads and trackers kept out; secure connections; passwords encrypted on the device.
- Reader, translation on the device, dark pages, a style of its own for a site, parts of a page hidden.
- Downloads, notes, archive, PDF, print, a picture of a whole page.
- A video that plays goes on in a small window as you leave its tab, one in a frame of the page too;
  sound goes on with the app away, with Android's own controls.
- An article read aloud.
- Quick starts: the connection to a site is opened while its address is typed, and Android's slow
  extra DNS question is not asked.
- English and Arabic, light and dark.
