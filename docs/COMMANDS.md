# The Terminal's commands

The Terminal has 178 commands of its own. They cover the kinds of job the command lines of Windows and Linux do, with names and code of
NeOS: a name is a plain word that says what happens (`list`, `sift`, `order`, `tally`). Who knows a Windows or Linux name types it all the
same: the Terminal says what it is called here and how it is written, and runs nothing. `help grep` and `which dir` say the same. The names the
Terminal had before (`ls`, `cd`, `cat`, `mkdir`, `rm`, `cp`, `mv`, `echo` and so on) still work.

`help` lists every command, `help <command>` explains one, `help <group>` a group, `help all` everything, `help pipes` the signs below. Tab
completes commands, files, folders, places and values; when several fit it shows them.

## How a line is written

| Written | What it does |
|---|---|
| `show a.txt \| sift tea \| count` | What one command says goes into the next one |
| `list > names.txt`, `>> names.txt` | Into a file: a new one, or at its end |
| `count < names.txt` | Out of a file |
| `one ; two` | One after the other |
| `one && two`, `one \|\| two` | The second only when the first went well, or only when it did not |
| `*.txt`, `a?.txt` | Every file whose name fits. A name that begins with a point only when the point is typed |
| `"two words"`, `'just $this'` | Belongs together. In `'...'` nothing is filled in |
| `$name`, `$home`, `$here`, `$user`, `$today` | The value of `let name = ...`, and some that are always there |
| `~`, `@work` | The home folder, and a folder that `place work` remembered |
| `# words` | A note, in a script |

A command takes and gives up to 1 MB at a time. The window keeps the last 120 lines; of more than that the end is shown, and a file or the next
command still gets everything.

## Scripts

A script is a text file with one command on each line, and `script file.neo first second` does them: `$1` is `first`, `$2` is `second`, `$0` the
file. What a script says can go into a file or another command like that of any command.

```
# thumbs: says which pictures are large
each Pictures/*.* do
  if $it = Pictures/old.png then
    say left out: $it
  else
    facts $it | sift size
  end
end
```

`if <question> then`, `repeat <times> do`, `each <words> do` and `while <question> do` go on until a line says `end`, and `else` may stand
between. On one line they need no `end`: `repeat 3 say $it`. A question is `exists a.txt`, `folder b`, `empty $x`, `$a = $b`, `$a != $b`, `$n < 5`,
`$n > 5`, `ok` (did the last command go well), and `not` before any of them. A loop stops by itself after 20000 rounds.

`wait`, `every`, `timer`, `ping` and `lookup` do not hold the Terminal: it can be typed in meanwhile, and Ctrl+C stops what waits. They belong to
their tab and go on when another tab shows. A tab where something came to its end gets a point. What waits ends with its window.

Short names of your own (`nick`) and places (`place`) are kept in `Interface/neosh.txt` in the home folder, in the words they were made with.

## What commands may do

The Terminal is a program with the rights its line in `prog/PROGS` names, so a command reaches the home folder's files, what the desktop shows,
the settings listed by `setting`, and nothing else of the system. `ping` and `lookup` send one question for the name that was typed and no more;
`fetch` asks for one page. No agent and no model can type a command. `remove` and `emptybin` delete for good; `bin` can be undone with `unbin`.

What has no command, and why: partitions and formatting are the installer's and Disk Utility's; users, groups and file permissions do not exist
in NeOS, where a program has a folder and rights instead; installing drivers and editing the registry or `/etc` have nothing here to act on.
Files carry no date, only the order in which they were changed, so `latest` and `list -new` sort by that.

## Adding one

A line in `apps/cmds.txt` (its name, other names, its group, how it is done, how it is written, what it does, the Windows and Linux names) and a
function `cm_<name>` in one of the files `apps/cm_files.p`, `cm_text.p`, `cm_num.p` or `cm_sys.p`. What the function can use is at the top of
`apps/neosh.p`: `nsh_ok` and `nsh_opt` for its words, `nsh_gather` for what comes in, `out` and its kin for what it says, `nsh_fail` when it goes
wrong. Then `tools/gencmds.py doc > docs/COMMANDS.md` and a line in `tests/test_commands.py`.

## Getting around

| Command | What it does | On Windows | On Linux |
|---|---|---|---|
| `go [folder or @place]` (also `cd`) | Go to a folder. Alone it goes home | cd, chdir, set-location | cd |
| `back` | Go to the folder you were in before | popd | popd |
| `up [how many]` | Go to the folder above, or several up |  |  |
| `here` (also `pwd`) | The folder you are in | get-location | pwd |
| `place [name] [folder]` (also `places`) | Remember a folder under a name, to go there with go @name. Alone it lists them | pushd, subst | pushd, dirs |
| `list [-long] [-all] [-size] [-new] [-plain] [folder or names]` (also `ls`) | What is in a folder. -size and -new put the largest or the newest first | dir, get-childitem | ls, dir, vdir |
| `tree [folder]` | A folder with all that is in it, as a tree | tree | tree |
| `seek <name or *.txt> [folder] [-files] [-folders] [-over 10k] [-under 1m]` | Find files by their name, in a folder and all below it | where, forfiles | find, locate |
| `latest [how many] [folder]` | The files that were changed last | forfiles | find |
| `tally [folder]` | How many files and folders there are, and how large they are together | dir | find |
| `sizes [folder]` | What takes the room in a folder, the largest first | diskusage, cleanmgr | du, ncdu |
| `room` (also `df`, `free`) | How full the drive and the memory for your files are | freedisk, fsutil, vol | df, free |

## Files

| Command | What it does | On Windows | On Linux |
|---|---|---|---|
| `show <files> [-numbers]` (also `cat`) | Say what is in files, one after the other | type, get-content, more | cat, zcat, less, more |
| `new <files>` (also `touch`) | Make empty files. A file that is there is marked as changed now | new-item | touch, mktemp, mknod |
| `folder <folders>` (also `mkdir`) | Make folders, with the ones above them that are missing | md, mkdir | mkdir |
| `copy <from> <to> [-over]` (also `cp`) | Copy files or folders. Several go into a folder. -over replaces what is there | copy, xcopy, copy-item, replace | cp, install |
| `move <from> <to> [-over]` (also `mv`) | Move files or folders, or give one a new name | move, move-item | mv |
| `rename <old> <new>` | A new name. With a star it does many: rename \*.txt \*.md | ren, rename, rename-item | rename |
| `bin [files]` | Put files into the Recycle bin. Alone it says what is in it | recycle | trash, gio |
| `unbin <names>` | Take files out of the Recycle bin, back to where they were |  |  |
| `emptybin -yes` | Delete for good what is in the Recycle bin | clear-recyclebin |  |
| `remove [-r] <files>` (also `rm`) | Delete files for good. -r also folders with all that is in them | del, erase, rd, rmdir, remove-item | rm, rmdir, unlink, shred |
| `mirror <from> <to> [-try]` | Make a folder the same as another: only what is new or changed is copied. -try only says what it would do | robocopy | rsync |
| `spare <files>` | A copy beside each file, with the day in its name |  |  |
| `facts <files>` | All about a file: kind, size, lines, where, may it be changed | attrib, fsutil, get-item | stat, file, lsattr |
| `same <file> <file>` | Are two files the same, and where do they begin to differ | comp | cmp |
| `differ <old> <new>` | The lines that went and the lines that came | fc, compare-object | diff, sdiff |
| `twins [folder]` | Files with the same contents |  | fdupes |
| `inside <file> [from byte]` | A file's bytes as numbers and letters | format-hex, debug | xxd, hexdump, od, hd |
| `readable <files> [-over 8]` | The words that can be read in any file, such as a program: four letters in a row or more |  | strings |
| `split <file> <size>` | Cut a large file into pieces: name.1, name.2 and so on. show name.1 name.2 > name puts them together |  | split, csplit, dd |
| `blank <file> <size>` | Make a file of that size, full of zeros | fsutil | fallocate, truncate |
| `shorten <file> <size>` | Cut a file off after so many bytes |  | truncate |
| `pack <files>` | Put files into a .zip, as Files does | compress-archive, tar, makecab, compact, diantz | zip, tar, gzip, bzip2, xz, zstd, 7z |
| `nameof <paths>` | The last part of a path |  | basename |
| `folderof <paths>` | A path without its last part |  | dirname |
| `endingof <paths>` | What a name ends in, such as txt | assoc, ftype |  |
| `full <paths>` | The whole path, from the start of the drive | resolve-path | realpath, readlink |
| `import` | Bring in the files of a transfer drive | import | mount |
| `export <file>` | Put a file on the transfer drive | export |  |

## Text

| Command | What it does | On Windows | On Linux |
|---|---|---|---|
| `say <words>` (also `echo`) | Say words, or put them into a file with > or >>. \n begins a new line | echo, write-output, msg, wall | echo, printf, wall, logger |
| `exact <text> [> file]` | Says a line exactly as it stands: the bar ; $ # and quotes are letters like all others |  |  |
| `sift <words or pattern> [files] [-not] [-case] [-count] [-numbers] [-names] [-pattern]` | Only the lines that hold the words | find, findstr, select-string | grep, egrep, fgrep, rgrep, rg, ack |
| `swap <old> <new> [files] [-save]` | Put other words in the place of words. -save writes the files again |  | sed |
| `first [how many] [files]` | The first lines, ten if you do not say | select-object | head |
| `last [how many] [files]` | The last lines |  | tail |
| `lines <from-to> [files]` | Some of the lines: 5, 5-10, 5- or -5 |  | sed |
| `count [files] [-lines] [-words] [-letters]` | How many lines, words, letters and bytes | measure-object | wc |
| `order [files] [-back] [-numbers] [-size] [-once] [-by 2]` | Put lines in order, by a column if you want | sort, sort-object | sort |
| `once [files] [-count] [-twice]` | A line that stands there several times in a row only once | get-unique | uniq |
| `pick <columns> [files] [-at ,]` | Some of the columns: pick 1,3 or pick 2- |  | cut, awk |
| `columns [files] [-at ,]` | Put the columns under each other | format-table | column, pr |
| `beside <file> <file> [-with ,]` | Two files side by side, line by line |  | paste, join |
| `both <file> <file>` | The lines that stand in both files |  | comm |
| `only <file> <file>` | The lines of the first file that the second one does not have |  | comm |
| `upper [files]` | All in large letters |  | tr |
| `lower [files]` | All in small letters |  | tr |
| `title [files]` | Every Word With A Large Letter |  |  |
| `turn <letters> <letters> [files]` | Each of these letters becomes the one at its place: turn abc xyz |  | tr |
| `drop <letters> [files]` | Take these letters out |  | tr |
| `trim [files]` | No blanks at the start and the end of lines |  |  |
| `squeeze [files]` | Several blanks or empty lines in a row become one |  |  |
| `flip [files]` | The last line first |  | tac |
| `backwards [files]` | Each line from its end to its start |  | rev |
| `number [files]` | A number before each line |  | nl |
| `wrap <width> [files]` | Break long lines between words |  | fold, fmt |
| `before <words> [files]` | Put words before each line |  | sed |
| `after <words> [files]` | Put words after each line |  | sed |
| `words [files] [-count]` | Each word on a line of its own, or how often each one is used |  |  |
| `shuffle [files]` | The lines in an order of chance | get-random | shuf |
| `tabs2blanks [files]` | Tabs become blanks |  | expand |
| `blanks2tabs [files]` | Blanks at the start of lines become tabs |  | unexpand |
| `winlines [files]` | Line ends as Windows wants them |  | unix2dos |
| `neolines [files]` | Line ends as NeOS and Linux want them |  | dos2unix |
| `json [files] [-get name.name.0]` | Set JSON out so that it can be read, or take one value out of it | convertfrom-json | jq |
| `save <file> [-add]` | Write what comes in to a file and hand it on | tee-object | tee |
| `clip [words]` | Put words, or what comes in, on the clipboard | clip, set-clipboard | xclip, xsel, wl-copy |
| `paste` | Say what is on the clipboard | get-clipboard | wl-paste |

## Numbers and codes

| Command | What it does | On Windows | On Linux |
|---|---|---|---|
| `calc 12*3.5` | Work out a sum | set | bc, expr |
| `math <sum>` | A larger calculator: + - \* / % ^ ( ) sqrt sin cos tan atan log ln exp abs round floor ceil pi e |  | bc, dc, awk |
| `convert <number> <unit> <unit>` | From one unit to another: convert 5 miles km. convert alone lists them |  | units, numfmt |
| `base <number> [to]` | A number in other bases. 0x and 0b are understood: base 255 16 |  | printf |
| `range <from> <to> [step]` | Numbers, one on a line |  | seq |
| `total [files]` | The sum of the numbers that come in, one on a line, with mean, smallest and largest | measure-object | awk, datamash |
| `bars [files]` | Numbers as bars. A word before the number becomes its name |  |  |
| `primes <up to>` | The prime numbers |  | primes |
| `factor <numbers>` | What a number can be divided into |  | factor |
| `roman <number>` | A number as the Romans wrote it, or back |  |  |
| `random [from] [to]` | A number of chance | get-random | shuf |
| `dice [how many] [sides]` | Throw dice |  |  |
| `coin` | Heads or tails |  |  |
| `password [length] [-easy]` | A password of chance, made on this PC. -easy makes one of words parts that can be said aloud |  | pwgen, apg, mkpasswd |
| `newid` | A new id that no one else has | new-guid | uuidgen |
| `hash [files]` | The SHA-256 fingerprint of files or of what comes in | certutil, get-filehash | sha256sum, md5sum, sha1sum, b2sum, openssl |
| `crc [files]` | The CRC-32 and the size |  | cksum, sum, crc32 |
| `base64 [files] [-back]` | Bytes as letters that can be mailed, and back | certutil | base64, uuencode, basenc, base32 |
| `hex [files] [-back]` | Bytes as pairs of digits, and back | certutil | xxd |
| `urltext [words] [-back]` | Words as a web address carries them, and back |  |  |
| `morse <words>` | Words in Morse code |  |  |

## Time

| Command | What it does | On Windows | On Linux |
|---|---|---|---|
| `now` (also `date`) | The day and the time | date, time, get-date | date, hwclock |
| `month [month] [year]` | A month as a calendar |  | cal, ncal |
| `day <2027-03-01> [+10]` | The day of the week of a date, and the day so many days on |  | date |
| `until <date> [date]` | How many days to a date, or between two | new-timespan | date |
| `wait <seconds>` | Go on with the rest of the line or the script after a while | timeout, start-sleep, waitfor | sleep |
| `every <seconds> [5x] <command>` | Do a command again and again. Ctrl+C stops it |  | watch, cron |
| `timer <minutes or 90s>` | Rings when the time is over | timeout | at |
| `clock <command>` | How long a command takes | measure-command | time, hyperfine |
| `uptime` | How long NeOS has been running | systeminfo | uptime |

## This PC

| Command | What it does | On Windows | On Linux |
|---|---|---|---|
| `machine` (also `uname`) | This PC and its NeOS on one page | systeminfo, ver, msinfo32, get-computerinfo | uname, neofetch, inxi, hostnamectl |
| `processor` | The processor: its name, speed, cores and how busy it is | wmic | lscpu, nproc, mpstat, arch |
| `memory` | The memory: how much there is and who has it | mem | free, vmstat |
| `load` | What the PC is doing now: processor, memory, drive, network | perfmon, typeperf, sysmon | top, htop, iostat, sar, vmstat, iostat |
| `hardware` | The devices inside this PC | driverquery, devcon, pnputil | lspci, lshw, lsmod, lsusb, lsmem |
| `drives` | The drives, how large they are and what they are | diskpart, wmic, list, mountvol | lsblk, blkid, fdisk, parted |
| `battery` | How full it is, and for how long | powercfg | acpi, upower |
| `devices [what]` | Paired devices. devices help lists what else it can do |  | bluetoothctl |
| `services [crash or fail] [name]` | The services that run beside the kernel | sc, net, get-service | systemctl, service |
| `modules [out or in] [name]` | The parts NeOS can load and take out | driverquery | lsmod, modprobe, insmod, rmmod, modinfo |
| `reports [number]` | What went wrong lately, or one report in full | eventvwr, wevtutil, get-eventlog | dmesg, journalctl, last |
| `tpm [on or off]` | Tie the drive to this PC | tpmtool, manage-bde |  |
| `update` | Look for a new NeOS on the other drives | wuauclt, winget, sfc | apt, dnf, yum, pacman |
| `snapshot [now]` | The copy of your files kept on the drive, or take a new one | vssadmin, wbadmin | timeshift |
| `restore [off]` | Put the files of the snapshot back at the next start | rstrui, recover, repair, wbadmin |  |
| `lock` | Lock the screen | rundll32 | loginctl |
| `sleep` | Put the PC to sleep. To wait in a script, use wait |  | systemctl |
| `restart` | Restart the PC | shutdown, restart-computer | reboot |
| `off` (also `poweroff`) | Shut the PC down | shutdown, logoff, stop-computer | shutdown, halt, init |
| `about` | What NeOS is | winver |  |
| `version` (also `ver`) | The version of NeOS | ver, winver | lsb_release |
| `me` (also `whoami`) | Your account's name | whoami, quser, qwinsta | whoami, id, logname, who, users, w, groups |
| `name` (also `hostname`) | The name of this PC | hostname | hostname |

## Network

| Command | What it does | On Windows | On Linux |
|---|---|---|---|
| `network` | How this PC is connected: its address, the router, the name server | ipconfig, getmac, get-netipconfiguration, nbtstat, netsh | ifconfig, ip, nmcli, iw, route |
| `ping <address or name>` | Does another computer answer, and how fast | ping, test-connection, pathping | ping |
| `lookup <name>` | The address behind a name | nslookup, resolve-dnsname | dig, host, nslookup, getent |
| `traffic` | What has gone in and out | netstat, pktmon | ss, netstat, iftop, nload |
| `fetch <https address>` | Get a page. Alone it says what came of it | curl, invoke-webrequest | curl, wget, lynx |

## Settings

| Command | What it does | On Windows | On Linux |
|---|---|---|---|
| `dark [on, off or auto]` | Dark mode | color |  |
| `volume [0 to 100, +10, -10, off or on]` | How loud sounds are | sndvol | amixer, alsamixer, pactl |
| `bright [20 to 100]` | How bright the screen is |  | brightnessctl, xbacklight |
| `night [on or off]` | Night light: warmer colours |  | redshift |
| `setting [name] [value]` | All the settings that can be changed here, or change one | reg, setx, gpupdate, regedit | gsettings, sysctl, dconf |
| `look [words]` | How NeOS looks, or change it in your own words | themes |  |
| `sound` | Play the NeOS chime |  | aplay, speaker-test |

## Apps and windows

| Command | What it does | On Windows | On Linux |
|---|---|---|---|
| `open <app or file>` | Open an app, or a file in its app | start, explorer, invoke-item, extract, expand | xdg-open, open, unzip, gunzip, bunzip2, unxz, 7z |
| `edit <file>` | Open a file in the Text Editor | edit, notepad | nano, vi, vim, emacs, ed |
| `view <picture>` | Open a picture in Images | mspaint | feh, display |
| `apps [words]` | The apps there are | get-startapps |  |
| `tasks` (also `top`) | All that runs, with its share of the processor and its memory | tasklist, query, get-process, qprocess | ps, top, pgrep, pidof |
| `windows` (also `ps`) | The open windows and their numbers |  | wmctrl |
| `front <number or app>` | Bring a window to the front | start | fg, wmctrl |
| `close <number or app>` (also `kill`) | Close a window | taskkill, tskill, stop-process | kill, killall, pkill, xkill |
| `exit` | Close this Terminal | exit, end | exit, logout |
| `run <program.exe> [arguments]` | Run a Windows program in its own box | start | wine |
| `pc <source.p> <result>` | Compile a P-Type program | csc | gcc, cc, make |

## Assistants

| Command | What it does | On Windows | On Linux |
|---|---|---|---|
| `ask <words>` | Let the Coordinator choose who does it | copilot |  |
| `chat <who> <words>` | Talk to VEGA or to an agent | msg | talk, write |
| `agent <1 to 5>` | Run that agent's task. agent last says how it ended |  |  |
| `circuit [name]` | The jobs for agents, or start one. Also status, stop, log, forget | schtasks |  |

## Scripts

| Command | What it does | On Windows | On Linux |
|---|---|---|---|
| `let [name = value]` | Keep a value, to use with $name. let n = $n + 1 adds. Alone it lists them | set, setx, setlocal | export, set, declare, env, printenv |
| `nick [name = command]` | A short name of your own for a command. Alone it lists them | doskey, set-alias | alias |
| `forget <names>` | Forget a value, a nickname or a place | remove-item | unset, unalias |
| `script <file> [words]` (also `call`) | Do the commands in a file. $1 is the first word, $0 the file | call, cmd, powershell, cscript, exec | bash, sh, source, exec |
| `repeat <times> <command>` | Do a command several times. $it counts | for | yes, seq |
| `each <words or *.txt> do <command>` | Do a command for each of them. $it is the one | for, forfiles, foreach-object | for, xargs, parallel |
| `if <question> then <command> [else <command>]` | if exists a.txt then ..., if $n > 3 then ..., if not ... | if | if, test |
| `while <question> do <command>` | Do a command as long as the question is true | while | while, until |
| `input [words]` | Asks, and waits for a line to be typed. What was typed is then $answer | choice, pause, read-host | read |
| `stop` | End a script here | exit, goto | exit, return, break |
| `fail [words]` | Say that something went wrong. After two bars comes what is done then | exit | false |
| `nothing` | Does nothing, and does it well | rem | true |

## The Terminal

| Command | What it does | On Windows | On Linux |
|---|---|---|---|
| `help [command, group or words]` (also `man`) | What a command does. help all lists every one, and a Windows or Linux name finds ours | help, get-help | man, info, apropos, whatis, help |
| `which <names>` | What a word is: a command, a nickname, an app | where, get-command, path | which, type, whereis, command |
| `history` | The last 16 commands | doskey, get-history | history |
| `again [number]` | The last command once more, or one of the history |  | fc |
| `clear` (also `cls`) | Empty the screen. Ctrl+L does the same | cls, clear-host | clear, reset, tput |
| `banner <words>` | Words in very large letters |  | banner, figlet, toilet |
| `saying` | A thought for the day |  | fortune, cowsay |
| `crash <number>` | Make a window's program fail, for testing |  |  |

## Names that have nothing to do here

| On Windows or Linux | Why |
|---|---|
| sudo, su, runas, doas | every command already runs with your own rights. What changes the PC asks you first, or has a page in Settings |
| chmod, chown, chgrp, umask, icacls, cacls, takeown, setfacl, getfacl, chcon | files have no permissions of their own here. A program only reaches the folder it was given: Settings, Apps |
| useradd, userdel, usermod, groupadd, groupdel, passwd, chpasswd, gpasswd, adduser, cmdkey, chage | one PC, one account. Its name and password are in Settings |
| ssh, scp, sftp, ftp, telnet, tftp, rsh, rexec, nc, ncat, winrs, mstsc, rpcping, rpcinfo, ssh-keygen | connecting to other computers from here is not there yet. Devices pairs NeOS computers |
| traceroute, tracert, mtr, arp, iptables, nft, firewall-cmd, ufw, ethtool, tcpdump, netcfg | the network has no tool for this yet. network, traffic, ping and lookup say what is known |
| format, mkfs, fsck, chkdsk, chkntfs, defrag, mkswap, swapon, swapoff, e2fsck, tune2fs, mkfs.ext4, label, select, clean, shrink, extend | a drive is set up by the installer, and Disk Utility looks after it. drives and room say what is there |
| umount, automount, losetup | drives need no mounting. import and export reach a transfer drive, and Files shows USB drives |
| apt-get, snap, flatpak, brew, zypper, dpkg, rpm, msiexec, choco, scoop, pip, npm | apps come with NeOS and with its updates. apps lists them |
| regini, regsvr32, gpresult, secedit | there is no registry. setting lists what can be changed here, and Settings has the rest |
| crontab, atq, batch | nothing runs by a calendar yet. every, timer and wait work while a Terminal is open |
| jobs, bg, nohup, disown, screen, tmux | what waits goes on by itself, also in a tab that is not shown. Ctrl+Shift+D puts two Terminals side by side |
| ln, link, mklink | a file has one name and one place. copy makes a second one |
| print, lpr, lp, lpq, lprm, prnmngr, prnjobs, prncnfg, prndrvr, prnport, prnqctl, pubprn | NeOS does not print yet |
| stty, tty, chcp, mode, tset | the Terminal needs no setting up. The palette button has its styles |
| strace, ltrace, gdb, perf, valgrind, dtrace | P-Type Studio looks into programs, and reports says what went wrong in one |
| git, svn, hg | there is no version control here yet |
| ps1, zsh, fish, pwsh, python, python3, perl, ruby, node, php | NeOS has its own language for this: help pipes, and script file |
| clang, cl, ld, cmake, msbuild, rustc, go-build | pc compiles P-Type programs |
| chkconfig, bcdedit, bcdboot, bootcfg, grub, efibootmgr | how the PC starts is chosen in the menu at start-up |
| patch | differ shows what changed, but nothing applies it to another file yet |
| sha512sum, sha384sum, sha224sum | hash makes SHA-256, which is what these are for |
| cipher, cryptsetup | the NeOS drive is always sealed with your password, every file on it |
| nice, renice, ionice, taskset | the system shares the processor out by itself. tasks shows who has it |
| sync | files go to the drive by themselves, there is nothing to hand over |
