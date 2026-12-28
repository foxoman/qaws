# Qaws قوس

A browser for Android tablets, phones and folding phones, in the manner of Arc: your tabs down a calm
sidebar, a space for each part of your day, pages side by side, a bar that finds everything. Its pages
are drawn by **Firefox's engine** (GeckoView), its window by [Retro Nim UI](https://github.com/foxoman/retroui),
both on the graphics card. English and Arabic.

![Qaws on a tablet](docs/qaws.png)

**[Get it](https://github.com/foxoman/qaws/releases/latest)**: the file that ends in `arm64.apk`, for Android 8 or newer.
Open it on the device and let Android install it. From 1.3.0 on Qaws finds its next version by itself, says what is new
and installs it over this one, with everything as you left it.

## What it does

**The sidebar.** Favorites as tiles, pinned tabs in folders, today's tabs under a line. Drag to
order, to pin, to favorite. Swipe it to go to the next space. Today's tabs go to the archive after
12 hours (you choose). `Ctrl+S` puts it away: a strip of small icons stays. It takes its color from the
space, the page or the wallpaper: with the page's, the whole window is one with what you read.

**In a pocket.** On a phone the page fills the screen, with one bar at the thumb: tabs, back, the address,
a new tab, the page's card. It goes down as you read and comes back. Draw the address sideways for the tab
beside this one, up for all of them. The command bar stands on the keyboard, the likeliest answer nearest
to it. Sites send a phone's pages there, a computer's on a tablet.

![Qaws on a phone: a page, the tabs, two pages at once, and in Arabic](docs/qaws-phone.png)

**A phone that folds.** Shut, it is a phone; open, the sidebar is back, and the page is where you left it.
Half open as a book: the page in one half, the sidebar or your notes in the other, a split parted at the
hinge. Standing on the table: the page or the film above, the tabs or the film's buttons below.

**Spaces.** Each with a name, a color and an icon or a photo of yours, and, if you want, its own sign-ins: two accounts
of one site, one in each space. A private space keeps nothing.

**Two, three, four pages at once.** Drag a tab to the page's edge, or hold a link and press Open Side
by Side. Peek opens a link over the page. Links from other apps open in a quick window you can keep
as a tab. The page in use has a ring, and a button in the address bar swaps the two or turns the split.

![Two pages side by side, and notes beside a page](docs/qaws-split.png)

**The command bar.** `Ctrl+T`: tabs, history, commands, settings, sums and searches in one place. The page you most
likely mean begins before you press Enter. Type a site and press Tab to search inside it. `100 usd`, `5 km`, `:fire`
are answered there, and `!yt cats` goes where it says.

**The tabs you used last.** `Ctrl+Tab` shows them with their pictures. Choose several to move, share or close together,
and undo what you did to the sidebar. What Is Awake says which tabs hold memory, and why.

**On your other devices.** The tabs open on your phone, here, where you left off reading; or a tab sent over. Through a
folder of your own, locked with your words: no account, no server of mine.

**Links with rules.** Your team's repositories in Work, the news in the quick window: links from other apps go where you
say.

**At once.** A tab that slept, or the page you left yesterday, is there as you last saw it while the real one comes.
Settings, Speed Test says how long things take on your device, and what would help.

**Downloads.** Several connections for one file, pause, and on again after a cut or a closed app. A button by the
settings shows them; a file and its folder are a press away.

**Notes beside the page.** `Ctrl+Shift+S`. Things to do with boxes to tick, headings, lists. Choose words
in a page and press Copy or Add to Note. Each note knows the page it is about. Easels are for drawing, on a
blank sheet or on a picture of the page.

**Later, and live.** Read Later keeps an article on the device. A live folder has a site's newest pages, or a GitHub
project's pull requests and how each stands.

**Sites that take only some browsers.** Tell one that Qaws is Chrome, Edge, Safari or Firefox on a computer, or any
name of your own: Open as Another Browser, on the site's card. A page that says no to your browser is noticed, and Qaws
offers it.

**Dark, everywhere.** Light sites turn dark while Qaws is dark, if you like. Pages have a list of their contents, a part of
one can be a picture, and Markdown and JSON are shown as what they are.

**Firefox's add-ons.** Those made for Android, from Mozilla's own site: uBlock Origin, Dark Reader,
SingleFile, and the rest. Qaws says what each one asks for before it is put in.

**Quiet and private.** Ads and trackers are kept out before they load, connections are secure, and
passwords are encrypted with a key that stays on the device: they wait in a small bar over the keyboard and never
stand in the way of typing. Qaws has no account, and sends nothing to me: [PRIVACY.md](PRIVACY.md) lists every
connection it makes.

**And** a reader, translation on the device itself, a style of your own for any site (dark, a tint,
another font, parts hidden, CSS and scripts), downloads, PDF, print, a picture of a whole
page, an article read aloud, sound that goes on with the screen off, bookmarks and Arc's sidebar
brought in, and everything of yours backed up in one file. A video that plays follows you: leave its tab and it goes on in a small window, leave
Qaws and it is Android's own.

## Shortcuts

| | |
|---|---|
| `Ctrl+T`, `Ctrl+L` | the command bar; this page's address |
| `Ctrl+W`, `Ctrl+Shift+T` | close; bring back |
| `Ctrl+Tab`, `Alt+1` … `9` | the tabs used last; that tab |
| `Ctrl+Alt+↑` `↓` | the tab you were in before; after |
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

## From a terminal

Settings, About, For Developers has the `qaws` command for Termux:

```sh
qaws tabs
qaws open nim-lang.org
qaws text > page.md
qaws shot page.jpg
qaws mcp            # for a program that speaks MCP
```

It is off until you turn it on. Only programs on the same device are answered, only with the key in the command, and
never about a private space.

## What it does not have

Firefox Sync and accounts, Chrome's extensions, and Firefox's desktop-only add-ons. The engine
Mozilla gives to other apps has none of these. Netflix plays in its own app: it sends films only to the
browsers on its list, and no browser on an Android tablet or phone is on it.

## Build it

`nimble apk`: [docs/BUILDING.md](docs/BUILDING.md). A tag on a version builds and releases it at GitHub, signed.
For the app stores: [docs/STORES.md](docs/STORES.md). What it is made with, and the licences:
[THIRD-PARTY.md](THIRD-PARTY.md).

Developed by Sultan Al Isaiee @foxoman, www.foxoman.net. MIT licence. Not made by, or with, Mozilla
or The Browser Company.
