# Qaws قوس

A browser for Android tablets, phones and folding phones, in the manner of Arc: your tabs down a calm
sidebar, a space for each part of your day, pages side by side, a bar that finds everything. Its pages
are drawn by **Firefox's engine** (GeckoView), its window by [Retro Nim UI](https://github.com/foxoman/retroui),
both on the graphics card. English and Arabic.

![Qaws on a tablet](docs/qaws.png)

## What it does

**The sidebar.** Favorites as tiles, pinned tabs in folders, today's tabs under a line. Drag to
order, to pin, to favorite. Swipe it to go to the next space. Today's tabs go to the archive after
12 hours (you choose). `Ctrl+S` puts it away: a strip of small icons stays. It takes its color from the
space, the page or the wallpaper.

**In a pocket.** On a phone the page fills the screen, with one bar at the thumb: tabs, back, the address,
a new tab, the page's card. It goes down as you read and comes back. Draw the address sideways for the tab
beside this one, up for all of them. The command bar stands on the keyboard, the likeliest answer nearest
to it. Sites send a phone's pages there, a computer's on a tablet.

![Qaws on a phone: a page, the tabs, the bar gone as one reads](docs/qaws-phone.png)

**A phone that folds.** Shut, it is a phone; open, the sidebar is back, and the page is where you left it.
Half open as a book: the page in one half, the sidebar or your notes in the other, a split parted at the
hinge. Standing on the table: the page or the film above, the tabs or the film's buttons below.

**Spaces.** Each with a name, an icon and a color, and, if you want, its own sign-ins: two accounts
of one site, one in each space. A private space keeps nothing.

**Two, three, four pages at once.** Drag a tab to the page's edge, or hold a link and press Open Side
by Side. Peek opens a link over the page. Links from other apps open in a quick window you can keep
as a tab.

**The command bar.** `Ctrl+T`: tabs, history, commands, sums and searches in one place.

**Notes beside the page.** `Ctrl+Shift+S`. Things to do with boxes to tick, headings, lists. Choose words
in a page and press Add to Note. Each note knows the page it is about. Easels are for drawing, on a
blank sheet or on a picture of the page.

**Later, and live.** Read Later keeps an article on the device. A live folder has a site's newest pages.

**Firefox's add-ons.** Those made for Android, from Mozilla's own site: uBlock Origin, Dark Reader,
SingleFile, and the rest. Qaws says what each one asks for before it is put in.

**Quiet and private.** Ads and trackers are kept out before they load, connections are secure, and
passwords are encrypted with a key that stays on the device. Qaws has no account, and sends nothing
to its maker.

**And** a reader, translation on the device itself, a style of your own for any site (dark, a tint,
another font, parts hidden, CSS and scripts), downloads, PDF, print, a picture of a whole
page, an article read aloud, sound that goes on with the screen off, bookmarks and Arc's sidebar
brought in. A video that plays follows you: leave its tab and it goes on in a small window, leave
Qaws and it is Android's own.

## Shortcuts

| | |
|---|---|
| `Ctrl+T`, `Ctrl+L` | the command bar; this page's address |
| `Ctrl+W`, `Ctrl+Shift+T` | close; bring back |
| `Ctrl+Tab`, `Alt+1` … `9` | next tab; that tab |
| `Ctrl+1` … `9`, `Ctrl+Alt+←` `→` | that space; the one beside |
| `Ctrl+D` | pin |
| `Ctrl+\`, `Ctrl+Shift+\` | a page beside this one; one under it |
| `Ctrl+S` or `F9` | the sidebar |
| `Ctrl+Shift+S`, `Ctrl+Alt+N` | the notes beside the page; a new one |
| `Ctrl+Shift+A` | every space at once |
| `Ctrl+Shift+L`, `Ctrl+Shift+K` | read later; ask about this page |
| `Ctrl+O` | keep a peek as a tab |
| `Ctrl+F`, `Ctrl+Alt+R` | find on page; the reader |
| `Ctrl+Shift+N`, `Ctrl+J`, `Ctrl+H`, `Ctrl+,` | private; downloads; history; settings |

## What it does not have

Firefox Sync and accounts, Chrome's extensions, and Firefox's desktop-only add-ons. The engine
Mozilla gives to other apps has none of these. Netflix plays in its own app: it sends films only to the
browsers on its list, and no browser on an Android tablet or phone is on it.

## Build it

`nimble apk`: [docs/BUILDING.md](docs/BUILDING.md). What it is made with, and the licences:
[THIRD-PARTY.md](THIRD-PARTY.md).

Developed by Sultan Al Isaiee @foxoman, www.foxoman.net. MIT licence. Not made by, or with, Mozilla
or The Browser Company.
