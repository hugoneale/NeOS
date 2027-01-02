# The Terminal's commands

The Terminal has @COUNT@ commands of its own. They cover the kinds of job the command lines of Windows and Linux do, with names and code of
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
