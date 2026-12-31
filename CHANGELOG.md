# Changelog

## 1.9.1

What pages and files may do to Qaws

I wrote two programs that try to break it: one tells Qaws nonsense in the engine's name, more than two million messages with
their fields missing, huge, below zero, of another kind; the other changes bytes in every file it reads, backups, passwords
of other browsers, feeds, bookmarks, a space somebody sent, the tabs of another device, its own. They found this:

- **A date, a time or a color in a form** that is written in a way no calendar has ended Qaws as its picker opened.
- **An address that is a picture written out** could stand the window still for seconds, or for good: each of its letters
  was measured, in each frame.
- **A page that never stops asking.** After the third message in a row there is *Stop This Page's Messages*. Till now each
  OK brought the next one, and the only way out was to end Qaws. Load the page again, and it may speak again. A very long message scrolls, its buttons stay in sight.
- A list where the engine should have told a table, a number no sum has room for, a file of Qaws's own with a part that is
  hurt: left out, the rest goes on.
- Whatever else is wrong in what a page or the engine says, Qaws notes it and goes on. It does not fall for it any more.

**Large text.** With the device's text at 130 % or more, rows ran into each other and names were cut. Everything grows with
the text now, icons, buttons and rows, as far as the screen has room; a phone keeps enough for its lists.

**What a site may**, on its card: location, notifications, the cookies of another site. One allowed or refused in haste is
turned round there. It was all sites or none, in the settings.

**Why it stopped.** If Qaws falls all the same, Android writes down why. *Copy the Diagnostics*, in Settings, About, has it
now, and says how often it was in the last week. Nothing is sent: it is on the clipboard, for you to paste where you report it.
It needs Android 11.

**Small things.** A setting looked for in the bar comes into sight on a slow device too. A tip waits for a message that is
said in its place, it was half under it.

Its own memory, the engine's aside, does not grow with use: 540 tabs opened, most of them closed again, with the panels
between, took it from 145 MB to 147.

## 1.9.0

Nothing lost, nothing stuck

This version adds little on purpose. I went through what may go wrong on a real device, a full one, a slow one, one that
ends the app in the middle, and mended what I found.

**Your tabs, notes and settings**

- **A full device no longer empties them.** They were written over the old file, and a device with no room left kept
  neither. They are written beside it now, and take its place when all of it is there. Qaws says so when there is no room.
- **A copy of each of the last seven days** is kept in Qaws's own folder. Settings, General, *Go Back to an Earlier Day*
  brings back the spaces, tabs and notes of one of them, with Undo. Should the newest file be hurt, Qaws takes the last
  good one by itself and says of which day it is. The hurt file is put aside, not written over, and what it may still name,
  pictures of notes, drawings, icons, is not swept away.
- A slow save can no longer finish after a newer one and win. A drawing is kept as you leave the app, not a second later.

**Opening, and pages that stop**

- If Qaws stops twice as it opens, it leaves the last page closed the next time and offers it. A third time the window is
  drawn with OpenGL, that once. One page or one driver cannot lock you out.
- A page that Android ended while you were in another tab or app is simply loaded again. It was shown as a page that
  stopped working. One that falls before your eyes is loaded again too, and asks only if it falls once more.
- On a phone the bar at the foot took no press any more after a page had stopped and was loaded again: the presses went to
  the page. That is mended, and so is a film that filled the screen when its page fell.
- A page whose script does not let go: *This page is busy*, with a button to stop it.

**Every day**

- **Hold Back** for the pages you came from, and go straight to one. On a phone, Back on a tab's first page opens the pages
  ahead: there was no way forward from there.
- **The link you copied** is the first thing the empty bar offers. On Android 12 and newer Qaws only asks whether there is a
  link, and reads it when you press.
- **Zoom belongs to the site**: made larger once, it is so on each of its tabs and the next time. The sizes your tabs had are
  taken over. In a private space nothing is remembered.
- What Qaws says at the foot of a phone's window is not cut any more. It takes two or three lines, stays as long as it takes
  to read, and moves to the top while you type below.

**How I tried it.** With every fifth call to the system refused, files, folders, renames, the network, threads, under random
presses at four sizes: no fall, and no file lost. Two faults in the new way of saving came out of it, and are mended.

Built with Retro Nim UI 0.99.59, which has the mends for Vulkan and the keyboard in it. The copy of the kit that 1.8.1 and
1.8.2 were built with is gone.

## 1.8.2

Boxes to type in, on a phone's keyboard

- "Find a setting" stayed under the letters as one typed: a phone's keyboard holds a word, underlined, till it is done, and
  the box counted as empty till then. So did every other box with a hint in it, and a new note's "Write here".
- **What is looked for is found letter by letter**: in the settings, the library, the notes, every space's tabs, and on a
  page. It waited for the word to be done, a space or Enter.
- A box that was cleared is empty for the keyboard too: "da", cleared, and "da" again was "dada". The cross that clears it
  is there from the first letter.
- The kit's part of it is mended in the copy that Qaws is built with (tools/kit.py).

## 1.8.1

The settings no longer flicker as they scroll on a phone (#1)

1.7.2 was to mend this and did not: it cured a row that lit up under the finger, which is another matter. There are two
faults, both only where the window is drawn with Vulkan, and both are mended with Vulkan as it was:

- **The wrong part of the screen was refreshed.** With each frame the system is told which part of the window changed, and a
  phone's screen may take only that. Android's Vulkan hands the place on with its rows counted from the top, to a call that
  counts them from the bottom: the part mirrored above or below was refreshed, and the list on the glass stayed a frame
  behind. No recording of the screen shows it. Android is not told any more: it shows the whole window, as it does for most
  apps.
- **A black or white block, with words upside down in it,** on a OnePlus 15. A list that scrolls is not drawn again, its rows
  are moved where the last frame is kept, and the shader that moves them was not given all of its numbers. What a graphics
  chip has in their place is its own affair; with the last frame's there the rows are read from the wrong end. The line is in
  Retro Nim UI 0.99.58. Until the kit has it right, Qaws is built with a copy of the kit in which it is (tools/kit.py).

And with a phone on its side the settings' parts scroll: the last ones, Spaces and About, ran off the window's foot.

## 1.8.0

Each space keeps to itself

- A space shows only what was opened, kept and closed in it: its history, the sites and pages on its start page, the pages
  closed last, its reading list, what the command bar finds, Recent Tabs, Back and Forward through the tabs, and Reopen
  Closed Tab. All spaces had shown the same.
- The Library says This Space or All Spaces over the history, the archive and the reading list. In All Spaces each line
  names its space, and Clear takes away what is listed, no more.
- What was kept before this version is given to a space: where that page is open or was closed, else where its site's tabs
  are, else the space you were in just before, else the first one.
- Settings, Spaces, Each Space Keeps to Itself: off, every space shows everything again.
- Favorites stay with the sign-ins, for every space that shares them. A favorite is among the recent tabs of the space you
  used it in.
- A full history or archive lets go of the busiest space's oldest page first, so a busy space no longer empties a quiet one.
- A backup added beside what is here brings its spaces' own history with them.

A private space keeps nothing, now in full

- A favorite made in a private space stayed after the space was closed, and the visits to it went into the history. It goes
  with the space, and one left by an older version is taken away.
- What you type and choose in the command bar of a private space is no longer learnt for the next time.

Whose site it is

- A site's name too long for its place is cut at its beginning, not at its end: accounts.bank.com.other.net shows
  "...com.other.net", and is not taken for the bank. In the address, in a page's questions and in sign-ins.
- On a phone the address has the bar's whole width, so most names are whole.

Steadier

- Back with nowhere left to go puts Qaws away as the Home button does, and it is back at once with every page as it was.
  It had ended itself: opened again a moment later, it began a second time in the same memory and fell.
- Undo after closing a tab, clearing today's tabs or tidying brings back those very tabs, in their space. It took whatever
  stood first in the archive by then.
- A closed tab chosen in the command bar is the one that comes back, also when others were put away meanwhile.
- With two thousand tabs in the archive, tabs put away by themselves went on running unseen.
- A page kept to read from a private space goes to the space you were in before it.

Whole on a phone

- Buttons that ran off the edge go on to a second line: Add-ons, What Is Awake. Choices too long for one line are a list:
  Rules for Links, a space's own settings.
- Names that were cut are whole: the Library's parts, sites on the start page, headings of questions, add-ons' and settings'
  explanations, the advice of the speed test.
- The short messages at the foot stand over the phone's bar, not on it.
- Lists, sliders and the address field say their names to a screen reader.

## 1.7.2

Settings and lists stand still on a phone (#1)

- A row under the finger lit up as each scroll began, and went out again: Settings, a site's card, the tabs and every
  other list flashed. A row shows now that it is pressed once the finger rests on it, as Android's own do.
- On a phone's fine screen a list moved in steps of four of the screen's points, and shivered when it was drawn slowly.
  It moves in steps of two now, as on a tablet, and the lines are finer.
- Names too long for a phone no longer run under their switch, and the ones that were cut are whole.

Typing an address on a phone

- The keyboard is an address's: "/" and Go on it, no space put after "www.", no word put right.
- Where a keyboard holds a word back until it is done, the bar finds as you type all the same. The hint no longer shows
  through what you type.
- "yt cats" offers YouTube's own search. The settings had promised it.

One press of Back is one Back

- On Android 16, with the three buttons at the foot of the screen, one press of Back could count as two: the first closed
  a card, the second Qaws. The swipe was right all along.

Built without Google's NDK

- Qaws is built with Retro Nim UI 0.99.58 and the Android files that kit carries, here and at GitHub. GitHub's builds had
  used the NDK of its machines so far. The Android SDK is still needed, for GeckoView and the Java.
- The kit asks Android for light or dark and for the language only when they change, which Qaws had to see to by itself.

## 1.7.1

3D pages open again

- WebGL, which maps, models and games are drawn with, was off since 1.2.0 unless Speed was set to Fastest. To save memory
  I had moved the graphics card's work into the app's own process, and there the engine turns WebGL off if it is not told
  to leave it on. It is on again, and what a page draws on a canvas is the graphics card's work again too.
- What an update changes in the engine's settings holds from the first start on, not from the second.

Smaller again

- The engine's library is 15 MB less: the tables a debugger needs to walk back through its functions are left out, for
  nothing in Qaws reads them. The download is another 4.5 MB less.
- 28 MB of the engine's constants were code as well to Android. They are only data now, and of no use to somebody who
  looks for a way in.

## 1.7.0

Safer pages

- Each page runs in one of Android's isolated processes: a page that breaks into the browser reaches no file, no camera
  and nothing else of your device. Films play all the same, protected ones and live streams too: that was why I had to
  turn this off in 1.5.1, and I changed the engine so that both work. Settings, Privacy, Locked Page Processes turns it
  off, and Qaws does it by itself on a device that cannot do it.

Your passwords from another browser

- Bring Passwords, in the bar, the Library and the settings, reads the file Chrome, Edge, Firefox or a password app
  exports (CSV). It says how many there are and which you have already, keeps them encrypted, and deletes the file.

The app made harder to break into

- A page could ask to open another app in a way that would have let that app read Qaws's own files, if you had pressed
  Open and that app was made for it. I found it as I went through every way in; nobody has told me it was used. Closed.
- Kept passwords and addresses are locked again as soon as you leave them, and no picture of the screen shows them. A
  copied password is gone from the clipboard after a minute.
- Nothing another app floats over Qaws is there while a question of a site's is on the screen, and Allow waits half a
  second, so that a page cannot put it under your finger.
- An app downloaded from the web asks before it is installed, and says where it came from. A file's name can no longer
  hide what it is.
- Android's own backup takes nothing of Qaws any more. Its place is Back Up Everything, a file of yours.
- A new version is not installed if it is older than the one you have.
- Scripts inside PDF files are not run.

A newer engine every time there is one

- GitHub looks each night for a newer engine of Mozilla's, builds Qaws with it, tries it on an emulator and lays it
  before me. So a hole Mozilla closes is closed here soon after.

Smaller

- What Qaws never opens is left out of the engine: the texts of 97 languages it is not in, the far end of Firefox's
  developer tools, the part that lets a test drive the browser, machine learning. So Remote Debugging from a computer is
  gone from the settings. The download is 5 MB less.

Mended

- A silent video that should begin by itself sometimes stood still on a page that came quickly.
- A long list of passwords scrolls smoothly.

## 1.6.0

Protected video, clearer

- Sites that ask how the way to the screen is protected (HDCP) get the device's real answer. Firefox's engine has none on
  Android.
- A film that does not start says so: whether the site wanted a stronger protection than the engine has, and the ways on,
  such as another app. Once for each site, not each time.
- Settings, Privacy, Video on This Device: Qaws plays a test video and asks for a key, and shows the protection, the
  connected screens and the formats your device decodes in hardware. Copy puts all of it on the clipboard.

Screen readers

- The page itself is read out, not only the sidebar: its headings, links, boxes and buttons, by touch or one by one, with
  the page's name for the window. A reader turned on while Qaws runs is heard at once. I tried it with a small reader of
  my own; if yours says something odd, tell me.

A site on the home screen

- On the site's card, To Home: its own icon and name on your device's home screen. Pressed, it goes to the site's
  open tab, or opens one.

Addresses

- Send a form with a name, a phone or an address, and Qaws offers to keep it. The next form offers it in the small bar
  over the keyboard. Encrypted on the device, to see and change in the Library beside the passwords. Never a payment card.

QR codes

- Scan one with the camera, or from a picture: from the command bar, or the button in it. What it says is shown before
  anything opens. A code for a Wi-Fi network shows its name and its password.
- A page as a QR code, to go on reading on a phone.

Mended

- A kept password pressed in the bar over the keyboard was not always filled in: the press took the box away first.

For everyone

- The README tells what Qaws is, how to install it and what it cannot do.

## 1.5.1

Videos

- Protected video (DRM) opens: it did not on any device. Pages ran in a kind of process that Android keeps from its
  video decoders and from its key for protected films; they run now as in Firefox for Android itself. The engine takes
  Widevine at its software level (L3): sites that ask for more, or that have a list of their own of browsers, still say no.
- MP4 (H.264) videos play. They stopped with "the file is corrupt" wherever a site had no second format.
- Videos are decoded by the device's own decoder where it has one.

GitHub

- The APK is built there again: Firefox's engine is looked for where Mozilla keeps it.

## 1.5.0

Sites that take only the browsers they know

- Open as Another Browser: tell a site that Qaws is Chrome, Edge, Safari or Firefox on a computer, Chrome on Android,
  Safari on an iPhone, or anything in your own words. For one site, on its card; for all of them in Settings, General,
  Sites Are Told This Is. The site's server and its scripts are told the same, and Chrome's version follows Chrome's.
- A page that says it does not take your browser is noticed, and Qaws offers to open it as Chrome.
- Or open the page in another app, from the same card.
- Repair This Site tries it too.

Less memory the longer it runs

- Each tab closed or put to sleep left some 400 KB behind in the engine, until Qaws itself was closed: it grew all day,
  tab by tab. It is a mistake of Firefox's engine, mended in Qaws's own build. Twenty-four tabs put to sleep one after
  another: 10 MB more before, 1 MB now.
- What a screen reader needs of a page is made only while one is on.

GitHub

- Builds and releases need one secret there, the signing key, and say at once when it is missing or another one.
- A version pushed together with its tag is built once, not twice.

## 1.4.2

Less work in every frame, from a speed log of a tablet

- Two thirds of the work of Qaws's own frames was one question: is the device dark? With Colors as the device's, it was
  asked anew after every word from the engine, 5 to 28 ms each time. It is asked once now, and Android says when it
  changes. The device's language the same way, and the battery is read off the frame.
- The app is built with Retro Nim UI 0.99.54: a frame of an ordinary page takes a fifth less.

Less memory

- A page's picture is taken once, as you leave its tab or Qaws, and let go of at once. It was taken after each stop of a
  scroll, and the ones before waited in memory: five stops, 19 MB. The switch is where it was: Settings, Speed, Show a
  Tab's Last Picture While It Loads. Off, none is taken.
- The color at a page's top is looked at once after a scroll, not four times.
- The engine's hunt for its own memory mistakes is off. It is there for crash reports, and Qaws sends none.

Pages

- Thrown fast on a large screen, a page came in white for a moment. With memory to spare the engine has more of it ready.
- Smoother Pages, new in Settings, Speed: pages are drawn with a quarter fewer points, for less work as they scroll.
  Words are a little softer. Off until you turn it on; the speed test offers it where many pictures come late.
- A site can say which page you will likely open next: it is fetched before you press it. Look Up Links Ahead turns it off.

Smaller

- The engine's crash reporter, which Qaws never starts, is left out: 4 MB less to download, 10 MB less on the device.

## 1.4.1

Faster, from numbers taken on a tablet

- The start: the engine read the twenty thousand sites that are kept out, and judged each anew, at every start and
  before the first page. It now has them ready from the last time, and once instead of twice.
- Another tab: one that is awake is there within a few frames, where a quarter of a second went by before it was shown.
- Tabs stay awake longer where there is memory for it: an hour with twelve gigabytes, half an hour with eight. Settings,
  Speed has the choice; who chose one keeps it.
- Less memory: every tab awake kept its last picture on a surface as large as the page, some 50 MB on a tablet. Now
  only the last ones do, and none when Qaws is away for a while.
- A link opened from another app: the add-ons begin once its page is there.

The speed page tells more

- The first page: when it was asked for, when its site answered, when it was seen, and the last ten starts. The first
  start of a new version is slower, and says so.
- How smoothly pages go by under your own finger, beside the test.
- How many processes Android does not measure, and how much memory the device has free.
- Going to a tab that was awake was measured wrongly, often far too long.

## 1.4.0

One bar that answers

- Search inside a site: type its name or its short word, press Tab or its button, and what you type is looked for
  there. Dozens of sites are known, the ones you visit are added when they say how they are searched, and `!yt cats`
  works anywhere.
- Money by the day's rates, lengths, weights, temperatures and the rest, in English and in Arabic: `100 usd`,
  `5 كم بالميل`. Emoji by name: `:fire`. Enter copies.
- New Google Doc, New Word Document, New Gist and a dozen more, a few letters away. Search by voice.
- What looks like a password, an e-mail, a card's or a phone's number is never sent for suggestions.
- On a page of answers the address is what you searched for, and that is what you change.

Your tabs, in order

- `Ctrl+Tab` shows the tabs you used last, with their pictures. `Ctrl+Alt+↑` and `↓` go back and forward through the
  tabs you were in.
- Choose several tabs: move them, share them as a list, put them in a folder, close them.
- Undo in the sidebar: a tab moved, closed or renamed, a folder deleted.
- What Is Awake says which tabs are, and why. Keep one awake, put one to sleep. On a low battery Qaws does less.
- A space can have its own time after which its tabs are archived, and another space's sign-ins.
- Closer rows, unread counts on favorites, a line for how far a page is read.

Links go where they belong

- Rules: a site, a part of a site or anything in an address, to a space, to the one used last, to the quick window
  or to a new tab. The first that fits is followed, and you can try an address on them.

Tabs on your other devices

- See what is open on your phone, open it where you were reading, send a tab over. There is no account and no server
  of mine: each device writes one file into a folder of yours, locked with words only you know. Or a WebDAV address.
- A space as a file, to give away or to take along: what it holds is shown first, addresses with a key in them stay
  out, scripts do not go with it. Any text with links in it can be brought in.

More from a page

- Dark for every site: light ones turn dark while Qaws is, with their pictures and colors as they were.
- A picture of a part: draw round it or press a block. Copy it, share it, draw on it. Chosen words become a card.
- A page's contents, to jump between its headings. The page, or a link, as Markdown.
- Markdown and JSON files are shown as what they are: with a list of headings, as a tree that folds.
- An address in plain words can be opened, or peeked at.
- Repair This Site: what can be tried on a page that does not work, the mildest first.

Sound and video

- What plays, in every tab, in one place. The small video goes at the speed you like, ten seconds back or on, with its
  subtitles.
- YouTube without Shorts, suggestions or comments, each by itself.

Quieter

- Private spaces behind your finger, your face or your code, and out of the list of recent apps.
- More block lists, and rules of your own. A choice of who your secure DNS is, or your own.
- The history of the last hour or of today forgotten in one press. Google's AMP copies skipped.
- A hotel's Wi-Fi that wants to be signed in to: Qaws says so and opens its page. A page that did not come loads
  again when the network is back.

For developers

- A live folder follows a GitHub or GitLab project: its pull requests or issues, each with how it stands.
- Your own scripts for the sites you name. Remote debugging from Firefox on a computer.
- The `qaws` command for Termux: list, open and close tabs, read a page as Markdown, take its picture. `qaws mcp`
  speaks MCP. Off until you turn it on, only for this device, only with its key, and never a private space.

Also

- A download's name is made readable, and Qaws says when you have the file already.
- A phone's dialogs have room at their edges.

## 1.3.0

Words chosen in a page do what you ask

- Copy, Search, Add to Note, Ask and Share work, with a slow finger as with a quick one. The page took its
  words back the moment a button was touched, and the buttons went with them.
- The notes have a Paste button. Their menu opens above the keyboard, not behind it.

A saved password no longer stands in the way

- The names kept for a site wait in a small bar over the keyboard, and you go on typing. It was a card that came
  back at every touch.
- A new password for a name you have: Qaws asks to change the one it keeps. In Library, Passwords, Change puts
  one right by hand. Never for This Site means it.

Every site has its icon

- Whatever kind it is: a drawing, an old .ico, one written into the page, a web app's, one that comes late. The
  engine draws it now, and Qaws remembers it for the lists.
- A space can wear a photo of yours, and so can a tab: Choose a Photo.

Downloads, faster and easy to find

- Several connections for one file, pause and go on. How far it is, is kept every few seconds: a download goes on
  after the connection was cut, or the app was ended in the middle of it. Pause works at once, also when the site
  says nothing any more -- and the list says when that is so.
- A button by the settings with a ring as it comes, the last ones a press away. A file opens, the folder opens,
  and a picture, a PDF or a text opens in Qaws itself; a phone camera's HEIC photo too.
- A PDF that a site sends as a file to keep opens. A tab opened for nothing but a download closes itself.

Quicker, and it shows it

- A tab that slept, and the page you left as the app closed, are there at once as you last saw them.
- The likeliest page begins as you type its name, before Enter.
- The command bar looks through thousands of pages six times faster, and what changes is written in a tenth of
  the time.
- Settings, Speed Test: how long starts and pages take on your device, where the memory goes, and what would help.

A window in the page's color

- The color at the page's own upper edge, as it is seen: a picture or a shaded header too.
- In a split, the page in use has a ring and its address underlined, the others stand back. A button in the
  address bar swaps them, turns the split, makes them equal. F6 goes to the next.
- After a start every page of a split is there, not only the first.

Easier to find your way

- The spaces have their names under their icons, and the name shows as you go from one to another.
- A new tab has the sites you go to often, where you left off, what you kept to read and what you just closed.
- Drag a tab with a finger into a folder or onto a space.
- Draw a page down from its top to load it again.
- Settings can be searched, from the command bar too. A tip now and then, each once.

Your things in one file

- Back Up Everything: spaces, tabs, notes, drawings, reading list, styles, history and settings, in one file.
  Restore it whole, or beside what is here. Passwords and sign-ins stay on the device.

New versions by themselves

- Qaws looks at its own page at GitHub once a day, says what is new, fetches it and hands it to Android. Off in
  Settings, About. A copy from an app store is renewed by the store.

Also

- The page you left no longer comes back black as the app opens.
- A touch beside a card -- the downloads, a site's own -- closes it, and presses nothing on the page.
- On a tablet a question is a small window, not a whole page. A page that did not come keeps the tab's name.
- Certificates you added to Android can be trusted: a company's, a home server's.
- Android 16's rules (target 36).

## 1.2.0

A phone

- The page fills the screen. One bar at the thumb: tabs, back, the address, a new tab, the page's card.
  It goes down as you read and comes back, and what a page fixes to its own foot goes with it.
- Draw the address sideways for the tab beside this one, up for all of them; hold it to copy, share or
  paste and go. The tabs are a sheet, as high as there are tabs, drawn down again.
- The command bar stands on the keyboard, the likeliest answer nearest to the field.
- Settings, the library, notes, drawing, a peek, questions and cards fit a phone, held upright or on its side.
- Sites send a phone's pages (Settings can ask for a computer's). A film that fills the screen turns it.

A phone that folds

- Shut and opened it goes from one to the other as it is: no page loads again, the note stays open.
  Where the two screens are not equally fine, Qaws and its pages take the size of the one in use.
- Half open as a book: the page in one half, the sidebar or the notes in the other. A split parts at the hinge.
- Standing on the table: the page above, the bar and the tabs below; for a film its buttons, large.
- Cards and questions keep off the hinge.

A small tablet, or one held upright, has the strip of small icons beside the page.

Less memory

- On the test device from 368 to 288 MB with one page, from 442 to 366 with four tabs, from 415 to 338 away from the
  screen; where memory is short from 367 to 264, 410 to 311 and 380 to 303.
- The engine's crash reporter, a process of its own, is gone: Qaws sends no reports. The add-ons' process starts
  only when there is an add-on. The graphics card's work is in the app's own process (Speed set to Fastest
  keeps it apart, and so does Qaws by itself if a graphics driver ever stops it).
- The list of ad sites is no longer read, sent and held at each start: the engine keeps its rules.
- Away from the screen Qaws holds the last two tabs beside the one shown, the others sleep.

Sooner

- The engine starts with the app's process, before its window: the first page is asked for about a fifth sooner
  on the test device.
- The command bar's keyboard no longer makes the page lay itself out again.
- Fewer processes on the way from a finger to the page.

Mended

- The status bar stayed over a film that fills the screen.
- A gray veil lay over the page once a key was pressed on a real keyboard.
- Qaws could stop as it was closed, and say so the next time it opened.
- "Kept out of this page" counts what the engine's own tracking protection stops too.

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
