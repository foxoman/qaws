## Every setting by its name, with the words one may look for it by: what the settings' own search and the
## command bar find, and where each is. (tests/test_setlist.nim: each is on its page still.)
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import retroui
import model, omni, state

type Setting* = tuple[tab: int; title, also: string]

const SetTabs* = ["General", "Speed", "Privacy", "Tabs", "Spaces", "About"]

const AllSettings*: seq[Setting] = @[
  (0, "Colors", "theme dark light night mode"), (0, "Pages", "dark websites night"), (0, "Window's Color", "wallpaper palette accent"),
  (0, "Language", "arabic english"), (0, "When Hidden, Show", "sidebar hide icons compact"), (0, "Side of the Window", "sidebar left right"),
  (0, "Pull Down to Reload", "pull refresh reload"),
  (0, "Sites You Visit on the Start Page", "new tab home favorites"), (0, "Tips", "help hints"),
  (0, "Sites as on a Computer", "desktop mobile user agent"), (0, "Bar Over the Page", "address toolbar"),
  (0, "Hide the Bar as You Scroll", "phone toolbar hide"), (0, "Turn the Screen for a Video", "rotate landscape full screen"),
  (0, "Suggestions as You Type", "search engine google duckduckgo"), (0, "Make Qaws the Default Browser", "links open"),
  (0, "Links From Other Apps", "quick window"), (0, "Back Up Everything...", "backup export save transfer move device"),
  (0, "Restore a Backup...", "import bring back"), (0, "Go Back to an Earlier Day...", "undo recover lost tabs history copy yesterday"), (0, "Import Bookmarks or Arc's Sidebar...", "chrome firefox html"), (2, "Bring Passwords...", "import csv chrome firefox edge logins"),
  (0, "Export Pinned Tabs as Bookmarks...", "html"),
  (0, "Qaws Opens On", "start last tab new tab startup"), (0, "Closer Rows", "compact density sidebar"), (0, "Dark for Every Site", "adaptive night mode force"),
  (0, "Learn the Sites You Visit", "site search opensearch"), (0, "Rules for Links", "air traffic control routing"), (0, "Tabs on Your Other Devices", "sync phone tablet"),
  (0, "Open Links From the Clipboard", "import list urls"), (0, "This Space as a File...", "export share space"),
  (1, "Battery Saver", "power low battery"), (1, "What Is Awake", "task manager tabs memory"),
  (2, "Your Own Lists and Rules...", "blocklist filter adguard"), (2, "Skip AMP Copies", "google amp"), (2, "Without Shorts", "youtube"), (2, "Without Suggested Videos", "youtube recommendations"),
  (2, "Without Comments", "youtube"), (2, "Open With the Device's Lock", "private fingerprint biometric face lock"), (2, "History of the Last Hour", "clear delete recent"), (2, "History of Today", "clear delete recent"),
  (3, "Ctrl+Tab Goes Through", "recent switcher keyboard"), (3, "Unread Counts on Favorites", "badge number"), (3, "Reading Progress Under Tabs", "scroll line"), (3, "Readable Names for Downloads", "rename tidy file"),
  (5, "For Developers", "scripts terminal qaws command mcp"),
  (0, "Sites Are Told This Is", "user agent useragent chrome edge safari identity browser unsupported"), (1, "Speed Test", "benchmark fast slow memory frames"), (1, "Draw With", "vulkan opengl graphics gpu"), (1, "Fastest Screen Rate", "120 hz smooth battery"),
  (1, "Smoother Pages", "fast frames resolution sharpness scrolling lag"),
  (1, "Instant Taps", "double tap zoom delay"), (1, "Screen Readers", "talkback accessibility"), (1, "Direct Touch", "scroll finger"),
  (1, "Smooth Scrolling and Motion", "animation"), (1, "Look Up Links Ahead", "preload preconnect"), (1, "Preload Sites You Visit Often", "preload prerender"),
  (1, "Keep Ads and Trackers Out", "adblock block"), (1, "Load Pictures", "images data"), (1, "Load Sites' Own Fonts", "web fonts"),
  (1, "Run JavaScript", "js scripts"), (1, "The Engine", "memory balanced fastest"), (1, "Show a Tab's Last Picture While It Loads", "snapshot picture thumbnail"),
  (1, "Put Unused Tabs to Sleep After", "suspend memory"), (1, "Most Tabs Awake at Once", "tabs memory"), (1, "Free Memory Now", "sleep ram"),
  (2, "Trackers", "tracking protection strict"), (2, "Ads", "adblock blocker"), (2, "Update the Ad List", "blocklist hosts"),
  (2, "HTTPS Only", "secure connections http"), (2, "Secure DNS", "doh dns over https"), (2, "Warn of Dangerous Sites", "safe browsing phishing"), (2, "Locked Page Processes", "isolated sandbox security safe"),
  (2, "Trust Certificates Added to This Device", "certificate ca root company homelab"),
  (2, "Ask Sites Not to Sell Your Data", "gpc do not track"), (2, "Take Tracking Codes Off Links", "utm parameters"),
  (2, "Hide Cookie Notices", "banner consent gdpr"), (2, "Videos That Play Automatically", "autoplay sound"), (2, "Protected Video (DRM)", "netflix widevine"),
  (2, "Offer to Keep Passwords", "login save"), (2, "See Passwords", "login"), (2, "Keep Addresses and Fill Them In", "autofill form name phone card"), (2, "See Addresses", "autofill"),
  (2, "Video on This Device", "drm hdcp widevine codec check"), (2, "Cookies and Sign-ins", "clear delete log out"),
  (2, "Pictures and Pages Kept for Speed", "cache clear"), (2, "Site Permissions", "permissions camera location"), (2, "History", "clear delete"),
  (3, "Archived After", "close old tabs"), (3, "Videos Follow You", "picture in picture small window"),
  (3, "Open Links to Other Sites in a Peek", "pinned"), (4, "Names Under the Spaces", "sidebar labels"), (4, "Each Space Keeps to Itself", "separate own history closed tabs archive recent workspace"), (4, "New Space", "add"),
  (5, "Look for New Versions", "update upgrade"), (5, "Copy the Diagnostics", "bug report problem"), (5, "Tips and Gestures", "help"),
  (5, "Every Setting of the Engine", "about:config"), (5, "Privacy Policy", "data")]

var
  setTab* = 0
  setTo* = ""                       ## the setting to bring into sight and mark
  setToAt* = 0

proc openSetting*(i: int) =
  ## The settings' page with setting `i` on it, brought into sight and marked for a moment.
  let s = AllSettings[i]
  onTop = pnSettings
  setTab = s.tab
  setTo = s.title
  setToAt = ui.now

proc settingFits*(q: Sought; s: Setting): float =
  ## How well setting `s` answers `q`, in the interface's language or in English.
  max(fits(q, tr(s.title)), max(fits(q, s.title), fits(q, s.also) * 0.75))
