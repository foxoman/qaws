# Qaws قوس

**A calm browser for Android tablets, phones and folding phones.** Your tabs stand in a sidebar, each part of your day has
a space of its own, pages open side by side, and one bar finds everything. It is made in the manner of Arc, and its pages
are drawn by Firefox's engine.

Free and open source. No account, no ads, and nothing is sent to me. In English and Arabic.

![Qaws on a tablet](docs/qaws.png)

**[Download the latest version](https://github.com/foxoman/qaws/releases/latest)** ·
[What is new](CHANGELOG.md) · [Privacy](PRIVACY.md) · [Report a problem](https://github.com/foxoman/qaws/issues)

## Install it

1. On your tablet or phone open the [latest release](https://github.com/foxoman/qaws/releases/latest) and download the file
   that ends in `arm64.apk` (about 82 MB).
2. Open it. Android asks once whether your browser or file manager may install apps. Say yes, then press Install.
3. Bring your bookmarks and passwords from another browser if you like: the first page has both, and the bar finds them later:
   *bookmarks*, *bring passwords*.

It needs Android 8 or newer and a 64-bit ARM device, which is nearly every tablet and phone of the last years.

**Updates.** Once a day Qaws looks here for a newer version, says what is new, and installs it when you say so. Your tabs
and settings stay as they are. You can turn this off in Settings, About.

**Is it the real one?** Every version is signed with the same key, and Android refuses an update signed with another.
The SHA-256 of its certificate:

```
73:07:72:10:4C:30:44:86:C8:3D:25:3A:E7:29:35:D2:02:00:69:5A:04:14:EF:11:09:BD:67:77:19:9F:CE:D5
```

## First steps

| To | Do this |
|---|---|
| open a page, or find anything | press New Tab, or `Ctrl+T`, and type |
| keep a tab | hold it and press Pin, or drag it above the line |
| see two pages at once | drag a tab to the edge of the page, or hold a link |
| go to another space | swipe the sidebar, or press its icon below |
| go back several pages at once | hold Back |
| get more room | press the first button: the sidebar goes, and comes back the same way |
| do something with the page | press the button beside the address: zoom, notes, reader, picture, QR code and more |
| find a setting | type its name in the bar |

Everything Qaws can do is also a command in the bar: type *qr*, *dark*, *pdf*, *split*.

## What it does

**Tabs and spaces**

- Favorites as tiles, pinned tabs in folders, today's tabs under a line. Drag to order them.
- Today's tabs move to the archive after 12 hours, or when you choose.
- A space for home, work or travel, each with its color and its icon, or a photo of yours.
- Each space keeps to itself: its own history, open pages, closed pages and reading list. The Library shows this space,
  or all of them at a press.
- A space can have its own sign-ins: two accounts of one site, one in each. A private space keeps nothing.
- The tabs you used last, with their pictures. Choose several to move, share or close together. Undo.
- Links from other apps open in a quick window, or in the space you choose for that site.

**Pages**

- Two, three or four at once. A peek opens a link over the page without leaving it.
- A reader, articles read aloud, a reading list kept on the device, translation on the device itself.
- Every site dark while Qaws is dark. For any site a style of your own: a tint, another font, parts hidden, CSS.
- A picture of a whole page or a part of it, PDF, print, a list of the page's contents.
- Firefox's add-ons made for Android, such as uBlock Origin and Dark Reader.
- A site that takes only some browsers can be told that Qaws is Chrome, Edge, Safari or Firefox on a computer.

![Two pages side by side, and notes beside a page](docs/qaws-split.png)

**Notes beside the page**

- Lists with boxes to tick, headings, pictures. Choose words in a page and add them, with where they came from.
- Draw on a blank sheet, or on a picture of the page.

**One bar for everything**

- Tabs, history, commands, settings and searches in one place.
- Type a site and press Tab to search inside it. `100 usd`, `5 km` and `:fire` are answered there.
- Speak, or scan a QR code with the camera.

**Forms, sites and other devices**

- Passwords and addresses are filled in from a small bar over the keyboard. They are encrypted on the device. Payment
  cards are never kept.
- Your passwords from Chrome, Edge, Firefox or a password app, from the file they export.
- A site on your home screen, with its own icon and name.
- A page as a QR code, for a phone beside you.
- Your phone's tabs on your tablet, through a folder of your own that is locked with your words. No server of mine.

**Video and downloads**

- A video goes on in a small window as you leave its tab, or Qaws.
- Protected video (Widevine). Settings, Privacy, Video on This Device shows what your device can play.
- Downloads over several connections, with pause, and on again after a cut.

**On a phone, and on one that folds**

- One bar at the thumb that goes away as you read.
- Half open as a book or standing on the table, everything keeps off the hinge.

![Qaws on a phone: a page, the tabs, two pages at once, and in Arabic](docs/qaws-phone.png)

**With large text, or a screen reader**

- The sidebar, the bar and the page itself are read out, in both languages.
- Everything grows with the device's text size, not the letters alone.

**Fast, and light on memory**

- Everything is drawn by the graphics card, by [Retro Nim UI](https://github.com/foxoman/retroui) and Firefox's engine.
- A tab you left is there at once as you last saw it, while the real page comes.
- Tabs out of sight sleep. Settings, Speed Test says where time and memory go on your device.

**Nothing lost**

- Tabs, notes and settings are written whole or not at all, also on a device that is full.
- A copy of each of the last seven days. Settings, General, Go Back to an Earlier Day.
- A page that stops is loaded again, and one that keeps Qaws from opening is left closed.
- A page that never stops asking is hushed with one press.

**Safe**

- Each page runs in an isolated process of Android's: a page that breaks out of the engine still reaches nothing.
- The engine is renewed with every version of Mozilla's: GitHub looks for one each night.
- Every release is built at GitHub from this code. `gh attestation verify FILE -R foxoman/qaws` shows from which commit.
- [SECURITY.md](SECURITY.md) has the rest, and where to write if you find a hole.

## What it does not do

- **Protected films in HD.** Firefox's engine has Widevine's software level (L3) on Android. Many services send that a
  smaller picture, and some send nothing. Netflix sends nothing: use its app.
- **Firefox Sync and Firefox accounts.** Mozilla does not give them to other apps.
- **Chrome's extensions**, and Firefox's add-ons made only for computers.
- **iPhone, iPad and computers.** It is for Android.

## Privacy

There is no account, no advertising, no analytics and no crash report. Ads and trackers are kept out before they load.
[PRIVACY.md](PRIVACY.md) lists every connection Qaws makes by itself, what is sent, and how to turn it off.

## Keyboard

| | |
|---|---|
| `Ctrl+T`, `Ctrl+L` | the bar; this page's address |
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

## Questions

**Is this Arc?** No. It is a browser of my own that works in a similar way. It has nothing to do with The Browser Company.

**Is this Firefox?** No. The pages are drawn by GeckoView, the engine Mozilla gives to other apps. Everything around the
page is mine. Mozilla has no part in it.

**Why 82 MB?** Nearly all of it is the engine.

**A site does not work.** Open the button beside the address and press Repair This Site. If that does not help,
[tell me](https://github.com/foxoman/qaws/issues): the site, your device, and the text from Settings, About, Copy the
Diagnostics.

**Can I help?** Yes. Reports from real devices help most, then better Arabic, then code: [docs/BUILDING.md](docs/BUILDING.md).

## Build it

`nimble apk` makes the APK, `nimble desktop` a window on a computer to try the interface in. Qaws is written in Nim, with
Java where Android needs it. [docs/BUILDING.md](docs/BUILDING.md) has the steps and what each file does,
[docs/STORES.md](docs/STORES.md) what app stores ask.

## Thanks, and the licence

Developed by Sultan Al Isaiee [@foxoman](https://github.com/foxoman), www.foxoman.net, in Sohar, Oman. MIT licence.

Qaws stands on the work of others: Mozilla's GeckoView, Lucide's icons, the people who keep the ad lists.
[THIRD-PARTY.md](THIRD-PARTY.md) names them all, with their licences.
