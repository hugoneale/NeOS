#!/usr/bin/env python3
"""Generate shell/text.p: readable strings -> core P-Type (which has no string literals yet).
Edit STRINGS, run `python3 tools/gentext.py > shell/text.p`."""
STRINGS = """
NEOS|NeOS
SUB|Operating System
APP0|Getting Started
APP1|Files
APP2|Browser
APP3|Terminal
APP4|Settings
APP5|Editor
APP6|VEGA
APP7|Calculator
APP8|Images
APP9|Task Manager
APP10|Hive
APP11|System Monitor
APP12|Jepa Kernel
APP13|Devices
APP14|Personalise
APP15|Quick settings
APP16|Notes
APP17|Calendar
APP18|Audio Mixer
APP19|Disk Utility
APP20|P-Type Studio
APP21|Program Check
APP22|Sealed Box
APP23|File progress
FILE|File
EDIT|Edit
VIEW|View
GO|Go
WINDOW|Window
HELP|Help
CLOCK|9:41
SHPROMPT|neos $
LS|ls
GS0|Welcome to NeOS
WALL|Lava Lamp Liquid
SIDE|Favourites
USER|Neo
SLEEP|Sleep
GSH|Quick start
TYPE|Type here
SHELLV|neosh 0.17
SHOFFLINE|Offline
WELCOME|Welcome to NeOS
WEL2|Let's get you set up. It takes about a minute.
NAMEQ|What should we call you?
NAME_DEF|NeOS User
PWQ|Create a password
PW2|You type it every time you sign in.
PWHINT|Type a password, then press Enter
DONE|You're all set
DONE2|Sign in with the password you just chose.
CONT|Continue
LOGIN_T|Welcome back
LOGIN_BAD|Wrong password, try again
SUPER|Super
PINNED|Favourites
RESULTS|Results
WEBQ|Search the web for
GS1|Find apps and files: press Super or Ctrl+Space
GS2|Drag a title bar to the screen edge to snap
GS3|Super+Arrows snap and maximise windows
GS4|Minimise, maximise and close are top right
GS5|Ask VEGA anything from the dock
FILES1|Documents
FILES2|Pictures
FILES3|Downloads
FILES4|Desktop
TERM1|neos$ uname -a
TERM2|NeOS 0.17.0 x86_64 P-Type
SET1|Display
SET2|Network
SET3|NeSecure
SET4|About NeOS
PREFT|Make it yours
LAVA_T|Moving liquid wallpaper
TIPS_T|Show tips at sign-in
WIPET|Protect this device
WIPE1|Erase after 5 wrong passwords
WIPE2|Erase only when I choose
WIPE3|Never erase (default)
SETWIPE|Wipe on failed sign-ins
STEPN|You can change this later in Settings
NOTE1|New note
VEGA1|Hi, I'm VEGA. How can I help?
BROW1|Search or enter address
X|X
MINUS|-
SHUT|NeOS 0.17.0 lava lamp liquid
GS6|Install NeOS on a disk: restart from the disc, choose Install
CREW|Your crew is asleep. Sign in to wake them.
NOWEB|No browser engine yet
M_ABOUT|About NeOS
M_LOCK|Lock
M_RESTART|Restart
M_SHUTDOWN|Power Off
M_OPENFILES|Open Files
M_NEWDOC|Open the Editor
M_NEWTERM|Open the Terminal
M_CLOSE|Close window
M_THEME|Dark look
M_STILL|Still wallpaper
M_MOTION|Less movement
M_MIN|Minimise
M_MAX|Maximise or restore
M_TILE|Tile terminals
M_NEXTSCR|Next desktop
M_SENDSCR|Move to the next desktop
M_SEARCH|Search apps
M_SHAKE|Shake to minimise
SW_GROUP|Snap group
TV_DESK|Desktop
TV_NEW|New desktop
TV_EMPTY|No open windows
WM_RESTORE|Restore
WM_MOVE|Move
WM_SIZE|Size
WM_MAXI|Maximise
WM_ALL|On all desktops
W_NOWIN|Open a window first
W_CLIP|This app has nothing to edit
W_AUDIO|NeOS found no sound card it can play through
HIVE|Hive
HIVE_OFF|stopped
HIVE_ON|working
HIVE_ASK|An agent needs your answer.
HIVE_SUB|Your agents, and where you ask them
HIVE_NONE|Not here
HIVE_ABSENT|The agents run in the full NeOS disc image.
HIVE_LEDGER|Entries in the agents' ledger
HIVE_OK|chain intact
HIVE_BROKEN|chain broken
HIVE_VEGA|Ask VEGA
AG0|Quack
AG1|Gremlin
AG2|Wrench
AG3|Town Crier
AG4|Sparkplug
AGD0|Reads crash reports
AGD1|Runs the tests
AGD2|Checks the services
AGD3|Writes summaries
AGD4|Diagnoses hardware
RUN|Run
ALLOW|Allow
DENY|Not now
CONTROLS|System controls
C0|Night light
C1|Less motion
C2|Contrast
C3|Light mode
C4|Liquid
C5|24-hour clock
RADIOS|Wi-Fi and Bluetooth
THEME|Theme
SK0|Lava clean
SK1|Lava plasma
SK2|Marble gold
SK3|Soda Fluid
UNDO|Undo
KEEP|Keep
P0|Lock
P1|Restart
P2|Off
RESOURCES|System Monitor
SCREEN|Screen work
CPULOAD|Processor load
RAMUSE|Memory in use, MB
DISKFREE|Drive space free, MB
APPMEM|Memory held by apps
DRIVE|Files on the drive
UPTIME|Up for
KB|KB
SECS|seconds
OPEN|Open apps
END|End
NOTHING|Nothing is open.
W_MARBLE|This theme is light only.
W_DRIVE|This works when NeOS runs from its own drive.
W_UNDO|There is no theme change to undo.
W_NOBACK|This is where you started.
W_NOPASTE|Copy a file first.
W_NOTASK|Choose an app in the list first.
W_NOIMG|Open a picture from Files first.
LOGIN_LAST|One more wrong password erases this drive
W_SEND|NeOS sends nothing off this computer
SHRES|System Monitor
SHJEPA|Jepa Kernel
HIVE_ASK1|needs you
W_WEB|The web waits for the browser, which is not built yet
W_CHFIRST|This is the first conversation
W_CHLAST|This is the latest conversation
W_CHNEW|This is a new conversation already
W_EMPTY|Write something first
W_NONOTE|There is no note open
W_NODATE|NeOS does not know the date
W_MUTED|Sound is switched off
W_BINEMPTY|The Recycle bin is empty
W_NOEVENT|Type what is planned first
W_PAUSED|This agent is switched off
W_BUSY|Still answering the last one
W_PAIR|Needs the full NeOS and a network
W_AWAY|This device does not answer now
W_NOPANEL|This window cannot become a panel
M_ONTOP|Always on top
W_NOPICK|Choose a file or a folder first
M_DOCK|Panel or window
W_WINBOX|NeOS runs only 64-bit Windows programs for the Terminal so far
W_INQUAR|It is in Quarantine already
W_NOPROG|Open a program from Files first
W_QRUN|It is in Quarantine. Move it out in Files first
W_BOXDONE|It is not running
W_VEGA|VEGA cannot be turned off yet
WS_S0|Welcome
WS_S1|Your name
WS_S2|Password
WS_S3|Protection
WS_S4|Your desktop
WS_S5|Ready
WS_NAME2|NeOS uses it to greet you. It stays on this computer.
WS_WIPE2|What happens when somebody types a wrong password?
WS_PREF2|Two things to start with.
WS_CREW|These five look after this computer:
WS_O1|After five wrong passwords in a row, everything is erased.
WS_O2|Nothing is erased until you do it yourself in Settings.
WS_O3|Each wrong password makes the next try wait longer.
WS_L2|The lava behind your windows moves slowly.
WS_T2|A short list of what NeOS can do.
WS_BACK|Back
WS_START|Get started
WS_FINISH|Go to sign in
WS_PWHOLD|Type a password
WS_PWNEED|Type a password first
WS_WAIT|Too many tries. Wait
WS_SEC|seconds
WS_GO|Sign in
WS_POWER|Power off
WS_G0|Good morning
WS_G1|Good afternoon
WS_G2|Good evening
WS_LOCKED|Encrypted with NeSecure
WS_NET0|No network
WS_NET1|Connecting
WS_NET2|Connected
WS_ASLEEP|Asleep
WS_R0|Reads crash reports
WS_R1|Runs the tests
WS_R2|Checks the services
WS_R3|Writes summaries
WS_R4|Diagnoses hardware
WS_A0|Quack
WS_A1|Gremlin
WS_A2|Wrench
WS_A3|Town Crier
WS_A4|Sparkplug
M_SLEEP|Sleep
FL_OFF|Shutting down
FL_RE|Restarting
FL_BYE|See you soon
W_REDUCE|Reduce motion is on: the colours stay still.
W_ALREADY|The window is like this already.
W_RESTFIRST|Restore the window first.
W_ISPANEL|A panel keeps its size.
W_NOMSG|There are no messages.
W_NOCLIP|Copy something first.
W_NOSEL|Choose something first.
W_FIXED|This belongs to NeOS and stays as it is.
W_NOUNDO|There is nothing to undo.
W_NOFILE|Choose a file or folder first.
W_ONEFILE|One at a time: choose a single one.
W_TWO|Choose two files or more.
W_INSEARCH|End the search first.
W_NOMONTH|None of these names has a date in it.
W_NOMOVE|No file is in a folder yet.
W_STAYS|It stays here already.
W_NOWORDS|Write what you want first.
W_NOFWD|There is nothing to go forward to.
W_ASTILES|As tiles
W_ASLIST|As a list
W_FORWARD|Forward
W_BACK|Back
W_ONETAB|This is the only tab.
W_FULLTAB|A window holds 32 tabs.
W_LASTTAB|It is the last one.
W_NOCLOSED|No tab was closed.
TAB_NEW|New tab beside this
TAB_DUP|Duplicate
TAB_OUT|Move to a new window
TAB_PIN|Pin
TAB_UNPIN|Unpin
TAB_GNEW|Add to a new group
TAB_C0|Add to the violet group
TAB_C1|Add to the blue group
TAB_C2|Add to the green group
TAB_C3|Add to the amber group
TAB_C4|Add to the rose group
TAB_C5|Add to the grey group
TAB_C6|Add to the teal group
TAB_C7|Add to the yellow group
TAB_GOUT|Remove from the group
TAB_CLOSE|Close
TAB_OTHERS|Close the others
TAB_RIGHT|Close those to the right
TAB_BACK|Reopen the closed tab
TAB_BESIDE|Put beside this one
TAB_BESIDE1|Put the next tab beside it
TAB_GNAME|Name this group
TAB_B0|New tab in the group
TAB_B1|Ungroup
TAB_B2|Move group to a new window
TAB_B3|Close group
TAB_BELOW|Close those below
TAB_SIDE|Tabs at the side
TAB_TOP|Tabs on top
TAB_FIND|Search tabs
MD_DESK|Desktop
MD_GAMES|Games
MD_MEDIA|Media
MD_AI|Project
MD_TAB|Tablet
MD_HERE|You are here
MD_READY|Kept ready
MD_COLD|Not loaded
TB_HOME|Home
TB_KEYS|Keyboard
TB_BACK|Back
TB_CHOOSE|Choose an app for this side
TB_DEL|Delete
TB_ENTER|Enter
TB_TAB|Tab
TB_ESC|Esc
TB_HIDE|Hide
TB_NUM|123
TB_ABC|abc
TB_SHIFT|Shift
TB_G1|Home shows every app, and the search
TB_G2|The button beside Close puts two apps side by side
TB_G3|Drag the handle between two apps to share the screen
TB_G4|The keyboard is at the end of the dock
TB_G5|The logo in the corner goes back to the desktop
TB_L0|qwertyuiop
TB_L1|asdfghjkl
TB_L2|zxcvbnm,.
TB_N0|1234567890
TB_N1|@#$%&*()'
TB_N2|-/:;+=!?"
MG_LIB|NeoGames
MG_MENU|Menu
MG_NOW|Now playing
MG_BACK|Back to the game
MG_LIBN|The game stays open
MG_LEAVE|Play on the desktop
MG_LEAVEN|The game goes there with you
MG_END|Close the game
MG_VOL|Sound
MG_NOTES|Notifications
MG_HOW|Arrows and Enter choose, Esc goes back
"""
import sys
# files named on the command line add their lines: the installer has its own (install/pic.txt)
for f in sys.argv[1:]: STRINGS+=open(f).read()
items=[l.split('|',1) for l in STRINGS.strip().splitlines()]
out=["; generated by tools/gentext.py. Do not edit; edit the strings there.","static TXT 256"]
for i,(k,_) in enumerate(items): out.append(f"const T_{k} {i}")
out+= ["; put text number k into TXT; returns its length. From 65536 (T_PKG0) on it is the name of an app in a folder of its own, 256 further its short name (tools/genapps.py)",
       "fn text k:i64 -> i64","  if uge k 65536","    a = sub k 65536","    if uge a 256","      a = sub a 256","      n = call pkg_short a","      ret n","    end","    n = call pkg_text a","    ret n","  end","  b = static TXT","  n = 0"]
for k,s in items:
    out.append(f"  ; '{s}'"); out.append(f"  if eq k T_{k}")
    bs=s.encode()
    for i in range(0,len(bs),8):
        out.append(f"    st64 b {i//8} {hex(int.from_bytes(bs[i:i+8],'little'))}")
    out.append(f"    n = {len(bs)}"); out.append("  end")
out+=["  ret n","endfn",
      "; the text number of app a's name: the desktop's own apps have theirs here, an app in a folder brings its own",
      "fn app_tk a:i64 -> i64","  if uge a 32","    r = add a 65536","    ret r","  end","  r = add a T_APP0","  ret r","endfn"]
print("\n".join(out))
