## List of all settings with search words, for the settings search and the command bar. tests/test_setlist.nim checks
## that every entry still exists on its page.
##
## Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net

import retroui
import model, omni, state

type Setting* = tuple[tab: int; title, also: string]

const SetTabs* = ["General", "Speed", "Privacy", "Tabs", "Spaces", "About"]

const AllSettings*: seq[Setting] = @[
  (0, "Colors", "theme dark light night mode"), (0, "Pages", "dark websites night"), (0, "Window Color", "wallpaper palette accent"),
  (0, "Language", "arabic english"), (0, "When Hidden", "sidebar hide icons compact"), (0, "Sidebar Position", "sidebar left right"),
  (0, "Pull Down to Reload", "pull refresh reload"),
  (0, "Frequent Sites on the Start Page", "new tab home favorites"), (0, "Tips", "help hints"),
  (0, "Desktop Sites", "desktop mobile user agent"), (0, "Show Page Toolbar", "address toolbar"),
  (0, "Hide the Bar While Scrolling", "phone toolbar hide"), (0, "Rotate for Fullscreen Video", "rotate landscape full screen"),
  (0, "Search Suggestions", "search engine google duckduckgo"), (0, "Make Qaws the Default Browser", "links open"),
  (0, "Links From Other Apps", "quick window"), (0, "Back Up Everything...", "backup export save transfer move device"),
  (0, "Restore a Backup...", "import bring back"), (0, "Restore an Earlier Day...", "undo recover lost tabs history copy yesterday"), (0, "Import Bookmarks or Arc Sidebar...", "chrome firefox html"), (2, "Import Passwords...", "import csv chrome firefox edge logins"),
  (0, "Export Pinned Tabs as Bookmarks...", "html"),
  (0, "On Start, Open", "start last tab new tab startup"), (0, "Compact Rows", "compact density sidebar"), (0, "Dark Mode for All Sites", "adaptive night mode force"),
  (0, "Add Sites Automatically", "site search opensearch"), (0, "Link Rules", "air traffic control routing"), (0, "Tabs on Your Other Devices", "sync phone tablet"),
  (0, "Open Links From the Clipboard", "import list urls"), (0, "Export This Space...", "export share space"),
  (1, "Battery Saver", "power low battery"), (1, "Awake Tabs", "task manager tabs memory"),
  (2, "Custom Lists and Rules...", "blocklist filter adguard"), (2, "Skip AMP Pages", "google amp"), (2, "Hide Shorts", "youtube"), (2, "Hide Suggested Videos", "youtube recommendations"),
  (2, "Hide Comments", "youtube"), (2, "Unlock With the Device Lock", "private fingerprint biometric face lock"), (2, "History of the Last Hour", "clear delete recent"), (2, "History of Today", "clear delete recent"),
  (3, "Ctrl+Tab Order", "recent switcher keyboard"), (3, "Unread Counts on Favorites", "badge number"), (3, "Reading Progress Under Tabs", "scroll line"), (3, "Clean Up Download Names", "rename tidy file"),
  (5, "Developer Tools", "scripts terminal qaws command mcp"),
  (0, "Identify As", "user agent useragent chrome edge safari identity browser unsupported"), (1, "Speed Test", "benchmark fast slow memory frames"), (1, "Renderer", "vulkan opengl graphics gpu"), (1, "Highest Refresh Rate", "120 hz smooth battery"),
  (1, "Smoother Pages", "fast frames resolution sharpness scrolling lag"),
  (1, "Instant Taps", "double tap zoom delay"), (1, "Screen Readers", "talkback accessibility"), (1, "Direct Touch", "scroll finger"),
  (1, "Smooth Scrolling and Motion", "animation"), (1, "Preconnect to Links", "preload preconnect"), (1, "Preload Sites You Visit Often", "preload prerender"),
  (1, "Block Ads and Trackers", "adblock block"), (1, "Load Images", "images data"), (1, "Load Web Fonts", "web fonts"),
  (1, "Run JavaScript", "js scripts"), (1, "Memory Mode", "memory balanced fastest"), (1, "Show a Tab's Last Snapshot While It Loads", "snapshot picture thumbnail"),
  (1, "Put Unused Tabs to Sleep After", "suspend memory"), (1, "Maximum Awake Tabs", "tabs memory"), (1, "Free Memory Now", "sleep ram"),
  (2, "Trackers", "tracking protection strict"), (2, "Ads", "adblock blocker"), (2, "Update Block List", "blocklist hosts"),
  (2, "HTTPS Only", "secure connections http"), (2, "Secure DNS", "doh dns over https"), (2, "Warn About Dangerous Sites", "safe browsing phishing"), (2, "Isolated Page Processes", "isolated sandbox security safe"),
  (2, "Trust User Certificates", "certificate ca root company homelab"),
  (2, "Ask Sites Not to Sell Your Data", "gpc do not track"), (2, "Remove Tracking Codes From Links", "utm parameters"),
  (2, "Hide Cookie Notices", "banner consent gdpr"), (2, "Autoplay", "autoplay sound"), (2, "DRM Video", "netflix widevine"),
  (2, "Offer to Save Passwords", "login save"), (2, "Show Passwords", "login"), (2, "Save and Fill Addresses", "autofill form name phone card"), (2, "Show Addresses", "autofill"),
  (2, "Video on This Device", "drm hdcp widevine codec check"), (2, "Cookies and Sign-ins", "clear delete log out"),
  (2, "Cached Images and Pages", "cache clear"), (2, "Site Permissions", "permissions camera location"), (2, "History", "clear delete"),
  (3, "Archive After", "close old tabs"), (3, "Automatic Picture in Picture", "picture in picture small window"),
  (3, "Open Links to Other Sites in a Peek", "pinned"), (4, "Always Show the Private Space", "incognito private hidden beside spaces"), (4, "Show Space Names", "sidebar labels"), (4, "Separate Data per Space", "separate own history closed tabs archive recent workspace"), (4, "New Space", "add"),
  (5, "Check for Updates", "update upgrade"), (2, "Qaws Connections", "servers contacts network who privacy"), (5, "Report a Problem...", "bug issue github feedback crash"), (5, "Copy Diagnostics", "bug report problem"), (5, "Tips and Gestures", "help"),
  (5, "Engine Settings (about:config)", "about:config"), (5, "Privacy Policy", "data")]

var
  setTab* = 0
  setTo* = ""                       ## setting to scroll to and highlight
  setToAt* = 0

proc openSetting*(i: int) =
  ## Opens the settings page at setting `i` and highlights it.
  let s = AllSettings[i]
  onTop = pnSettings
  setTab = s.tab
  setTo = s.title
  setToAt = ui.now

proc openSetting*(title: string) =
  for i, s in AllSettings:
    if s.title == title:
      openSetting(i)
      return

proc settingFits*(q: Sought; s: Setting): float =
  ## Match score of setting `s` for `q`, in the UI language or English.
  max(fits(q, tr(s.title)), max(fits(q, s.title), fits(q, s.also) * 0.75))
