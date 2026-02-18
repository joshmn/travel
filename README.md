# Fast-Travel

Directory bookmarks with fuzzy matching. Run `t book` and it drops you there—or pipes whatever you send over.

Everything is stored in `~/.travel.json`.

## Setup

Clone the repo wherever you want, then run:

```
git clone https://github.com/joshmn/travel
ruby travel/travel.rb install
```

That prints the shell snippet with the correct path already filled in. Paste it into your rc file, then source it. Alias defaults to `t`.

If you want a different command name than `t`, pass it as an argument:

```
ruby travel/t.rb install travel
```

## Usage

```
t add <name> [path]   bookmark a directory (defaults to current dir)
t rm <name>           remove a bookmark
t ls                  list all bookmarks
t <query>             travel to a matching bookmark
```

Matching is fuzzy—`t bo` will match `book`, `bookclub`, etc. If more than one bookmark matches, it shows a numbered list and asks you to pick.

Once a match is chosen, it prompts for an action unless you pass one inline:

```
t book           prompts for action (default: cd)
t book cd        cd directly, no prompt
t book open      open in Finder, no prompt
t book code      open in VS Code, no prompt
```

Any command works as an inline action—it gets passed straight to the shell.

You can append a subpath to any query:

```
t book/chapter1        cd into the bookmark + /chapter1
t book/chapter1 open   open that subpath instead
```

Fuzzy matching still applies to the part before the `/`.

## Action aliases

You can define short aliases for commands you use often:

```
t action add <shortcut> <command>
t action rm <shortcut>
t action ls
```

Examples:

```
t action add e code       # t book e  opens in VS Code
t action add r "open -R"  # t book r  reveals in Finder
```
