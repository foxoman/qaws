# What Qaws is made with

| What | Where | Licence |
|---|---|---|
| **GeckoView** (Mozilla), Firefox's engine | in the APK, fetched from maven.mozilla.org as it is built; with a few of its Java classes and scripts changed, and what Qaws does not use left out: `tools/engine.py` and `src/qaws/android/engine` have every change, in words and in code | MPL 2.0, the changes as well. Its source: https://github.com/mozilla-firefox/firefox. The full list of its own parts: `about:license` in the app |
| **Retro Nim UI** (Sultan Al Isaiee), the interface | the program | MIT |
| **Lucide** icons, some 155 of them, redrawn as lines (`src/qaws/icondata.nim`) | the program | ISC, © Lucide contributors; parts from Feather, MIT, © Cole Bemis |
| **AdAway's default blocklist** | `src/qaws/blocklist.txt` | CC BY 3.0, https://adaway.org |
| **Anudeep's blacklist** | `src/qaws/blocklist.txt` | MIT, © Anudeep ND, https://github.com/anudeepND/blacklist |
| **StevenBlack/hosts** | only when "Update the Ad List" is pressed: fetched to the device | MIT |
| **AdGuard DNS filter**, **OISD**, **URLhaus** (abuse.ch, by way of malware-filter) | only when you add them: fetched to the device | GPL 3.0, OISD's own terms, CC0 |
| **currency-api** (Fawaz Ahmed) | the day's rates, fetched when an amount is typed | CC0 |

The two block lists were put together by **Cra** and **Pi for Mac** (MIT, © Victor Kildahl and
contributors, https://github.com/ChrisCoder9000/pi-for-mac). Pi was also the reference for how
Qaws looks and behaves. None of its code is here.

**Ark Browser** (© visiuun, https://github.com/visiuun/ark-browser, PolyForm Noncommercial with
credit) was read for what its author found out about GeckoView on Android, such as the slow DNS
question that Qaws no longer asks either. None of its code is here.

**OpenArc** (MIT, © Lev Poznyakov, https://github.com/levochkaa/OpenArc) was read for what a browser of this
kind can do: the buttons one chooses, a key that keeps a peek. None of its code is here.

**Bay** (Apache 2.0, https://baybrowser.in) was read for what a browser of this kind can do: rules for links, search inside
a site, the tabs used last, a command for the terminal. None of its code is here.

**gecko-performance-fix** (https://github.com/AnnieTheEagle/gecko-performance-fix) found that shadows drawn on
a canvas are slow in this engine. The switch for it in a site's own style is Qaws's own code.

Qaws is not made by, or with, Mozilla or The Browser Company. Firefox and Arc are their names.

## Lucide's licence (ISC)

Permission to use, copy, modify, and/or distribute this software for any purpose with or without
fee is hereby granted, provided that the above copyright notice and this permission notice appear
in all copies.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES WITH REGARD TO THIS
SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE
AUTHOR BE LIABLE FOR ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN ACTION OF CONTRACT,
NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE
OF THIS SOFTWARE.
