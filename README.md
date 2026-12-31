# Qaws قوس

**A calm browser for Android tablets, phones and folding phones.** Inspired by Arc and built on the Firefox engine: tabs in a
sidebar, spaces for the different parts of your day, split view, and one command bar for everything.

Free and open source. No account, no ads and no tracking. In English and Arabic.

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

## Features

**Tabs and spaces**

- Favorites as tiles, pinned tabs in folders, and today's tabs. Sort them with drag and drop.
- Today's tabs move to the archive after 12 hours, or a time you choose.
- Spaces for home, work or travel, each with its own color and icon.
- Every space has its own history, open tabs, closed tabs and reading list.
- A space can have its own logins, for two accounts on the same site. A private space saves nothing.
- Tab switcher with previews, multi-select and undo.
- Links from other apps open in a quick window, or in the space you set for that site.

**Pages**

- Split view with up to four pages. Peek at a link without leaving the page.
- Reader, read aloud, offline reading list and on-device translation.
- Forced dark mode, and custom styles per site: tint, font, hidden elements, CSS.
- Screenshots of the full page or an area, PDF, printing and a page outline.
- Firefox add-ons for Android, such as uBlock Origin and Dark Reader.
- Change the user agent per site to Chrome, Edge, Safari or desktop Firefox.

![Two pages side by side, and notes beside a page](docs/qaws-split.png)

**Notes**

- Checklists, headings and images. Add selected text from a page together with its source.
- Draw on a blank sheet or on a screenshot of the page.

**Command bar**

- Tabs, history, commands, settings and search in one place.
- Type a site and press Tab to search inside it. `100 usd`, `5 km` and `:fire` give instant answers.
- Voice search and QR scanner.

**Forms, sites and other devices**

- Autofill for passwords and addresses, encrypted on the device. Payment cards are never saved.
- Import passwords from Chrome, Edge, Firefox or a password manager (CSV).
- Add a site to the home screen with its own icon.
- Share a page as a QR code.
- Tabs from your other devices, through an encrypted file in your own synced folder. No server, no account.

**Video and downloads**

- Picture in picture when you leave a tab or the app.
- DRM video (Widevine L3). Settings, Privacy, Video on This Device shows what your device supports.
- Fast downloads over several connections, with pause and resume.

**Phones and foldables**

- One bar at the bottom that hides while you scroll.
- Layouts for a half open foldable, like a book or standing on a table.

![Qaws on a phone: a page, the tabs, two pages at once, and in Arabic](docs/qaws-phone.png)

**Accessibility**

- Works with screen readers, for the UI and the page content, in both languages.
- The whole UI scales with the system text size.

**Performance**

- The UI ([Retro Nim UI](https://github.com/foxoman/retroui)) and the pages are rendered on the GPU.
- A tab shows its last snapshot right away while the page loads.
- Hidden tabs go to sleep. Settings, Speed Test shows start times and memory use on your device.

**Data safety**

- Tabs, notes and settings are saved safely, also when the storage is full.
- Daily copies for the last seven days. Settings, General, Go Back to an Earlier Day.
- A crashed page reloads by itself, and a page that crashes Qaws at start is not opened again.
- One button stops a page that keeps opening dialogs.

**Security**

- Pages run in Android's isolated processes, without access to your files or other apps.
- Engine updates from Mozilla are checked every night on GitHub and released soon after.
- Every release is built on GitHub from this code. `gh attestation verify FILE -R foxoman/qaws` shows from which commit.
- [SECURITY.md](SECURITY.md) has the details and the contact for security reports.

## Limits

- **No HD for DRM video.** The Firefox engine supports only Widevine L3 on Android. Many services limit the quality, and some
  do not play at all. Netflix does not work, use its app.
- **No Firefox Sync.** It is not available to other apps.
- **No Chrome extensions**, and no Firefox add-ons that support only desktop.
- **Android only.** No version for iPhone, iPad or computers.

## Privacy

No account, no advertising, no analytics and no crash reports. Ads and trackers are blocked before they load.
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
qaws mcp            # for MCP clients
```

Off by default. It accepts only local connections with the key in the command, and has no access to private spaces.

## Questions

**Is this Arc?** No. It is an independent browser with a similar layout and has no relation to The Browser Company.

**Is this Firefox?** No. Qaws uses GeckoView, the engine that Mozilla provides for other apps. Mozilla is not involved in
this project.

**Why 82 MB?** Nearly all of it is the engine.

**A site does not work.** Open the button beside the address and press Repair This Site. If that does not help,
[tell me](https://github.com/foxoman/qaws/issues): the site, your device, and the text from Settings, About, Copy the
Diagnostics.

**Can I help?** Yes. Reports from real devices help most, then better Arabic, then code: [docs/BUILDING.md](docs/BUILDING.md).

## Build it

`nimble apk` builds the APK, `nimble desktop` runs the UI on a computer. Qaws is written in Nim, with Java where Android
needs it. See [docs/BUILDING.md](docs/BUILDING.md) for the build steps and the source files, and
[docs/STORES.md](docs/STORES.md) for the app stores.

## Thanks, and the licence

Developed by Sultan Al Isaiee [@foxoman](https://github.com/foxoman), www.foxoman.net, in Sohar, Oman. MIT licence.

Thanks to the projects Qaws uses: Mozilla's GeckoView, Lucide icons and the maintainers of the block lists. All of them are
listed with their licences in [THIRD-PARTY.md](THIRD-PARTY.md).
