# emacsd

[![test](https://github.com/henry118/emacsd/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/henry118/emacsd/actions/workflows/test.yml?query=branch%3Amain)

My Emacs configuration, for macOS and Linux, in the GUI and in a terminal.

## Install

It needs Emacs 31 or newer and, on first start, a network connection.

```
git clone https://github.com/henry118/emacsd.git ~/.emacs.d
```

Then start Emacs. The first start installs the packages.

Run `~/.emacs.d/install-tools.sh` to install the language servers and other tools. It uses
`go`, `rustup`, `cargo` and `uv`, and lists what you have to install by hand. The GUI uses the
font DroidSansM Nerd Font Mono if it is installed.

The GUI reopens the files of your last session, except remote and container files.

Emacs reads `~/.emacs` instead of this configuration if that file exists.

## Layout

| File | Purpose |
| --- | --- |
| `early-init.el` | Frame settings, before the first window opens |
| `init.el` | Loads the files in `lisp/` |
| `lisp/init-*.el` | One file per topic |
| `install-tools.sh` | Installs the external tools |
| `local.el` | Settings for this machine only; not tracked by git |

If a new package fails to install after an update, run `M-x package-refresh-contents` and
restart Emacs.

Install `gpg` if you want Emacs to check package signatures. Without it, packages
are protected only by HTTPS.

## Languages

Emacs works without these tools; each one adds completion, navigation or error checks.
`install-tools.sh` installs all of them except `clangd` and GNU Global.

| Language | Tool |
| --- | --- |
| C, C++ | `clangd` and a `compile_commands.json` file, for example from `bear -- make` |
| C, C++ without `compile_commands.json` | GNU Global: run `C-c i` once in the project |
| Go | `gopls`, `golangci-lint` |
| Rust | `rust-analyzer`, `rustfmt` |
| Python | `basedpyright`; `pytest` in the project's `.venv` or for `python3` |
| Shell | `shellcheck` (error checks only) |
| YAML | `yamllint` (error checks only) |

Highlighting for some languages needs a grammar. Emacs downloads and builds it when you
first open such a file, which needs `git` and a C compiler.

## Containers and remote hosts

Press `C-c d` to pick a running Docker container and open a file or directory in it. Language
servers, builds (`M-P`), `M-x shell` and Magit then run in the container, with the tools
installed there. The path is an ordinary file name, so `C-x C-f` also works:

```
/docker:NAME:/path/to/file
/ssh:HOST:/path/to/file
```

## Markdown preview

It needs `comrak`, which `install-tools.sh` installs.

- `C-c C-c p` opens the page in the browser, with Mermaid diagrams. A page with a diagram
  loads the Mermaid script from the internet.
- Both previews show local images written as `![text](file)`, except for a file in a container or
  on a remote host.
- `C-c C-c l` shows a plain preview beside the text and updates it on each save.
  Press `q` in the preview to close it.

## Claude

These need the `claude` command, logged in.

- **Sessions** start in manual mode: Claude asks before each edit and shows it as a diff.
  Press `q` in the diff, then answer `y` to accept or `n` to reject. You can change the
  proposed text before you accept it. A session also gets the name of the file you are in, the
  cursor position and the selected text. If you start it from a file in a container, `claude`
  must be installed there.
- **Quick ask and rewrite** send only your question and the selected text. Claude gets no
  tools. A rewrite is shown as a patch; `C-c C-a` applies one change. `C-c RET a` applies all of
  them and saves the file.

## Keys

| Key | Action |
| --- | --- |
| `M-.` / `M-,` | Go to definition / back |
| `C-,` / `C-.` | Find references / implementations |
| `M-m` | Jump to a symbol in this file |
| `Page Up` / `Page Down` | Scroll the minibuffer list; `M-p` / `M-n` for earlier inputs |
| `M-p` / `M-P` | Recompile / compile |
| `C-c t` / `C-c T` | Run the Go or Python test at point / the last test again. With Go tests selected, press `t` quickly, or `C-c` copies them |
| `C-c l` | Run `golangci-lint` on the Go module |
| `C-c r` | Rename a symbol in the whole project |
| `C-c a` | Quick fix and other code actions |
| `C-c e` | List the problems in this file |
| `M-o` | Switch between C header and source |
| `C-c i` / `C-c u` | Create / update the gtags database |
| `M-/` | Complete at point |
| `C-h .` | Full documentation of the symbol at point |
| `C-c f` | Fold or unfold a block (in the GUI also `C-<tab>`) |
| `C-;` | Edit all matches of the word at point |
| `C-'` | Magit status |
| ``C-` `` | Show or hide a terminal, in the container if the file is there |
| `C-x o` | Pick a window |
| `C-x <left>` / `C-x <right>` | Previous / next file tab, then the next repository |
| `C-x b` | Switch buffer or recent file |
| `C-x u` | Visual undo |
| `M-y` | Pick from the kill ring |
| `M-s l` / `M-s r` | Search this buffer / the project (faster with `rg`) |
| `C-x v ]` / `C-x v [` | Next / previous Git change in this file |
| `C-x v n` | Undo the Git change at point |
| `C-c <left>` | Undo a window layout change |
| `C-c d` | Open a file in a running container |
| `M-i i` | Claude Code menu: start, continue or stop a session |
| `M-i m` | Mention the current file or selection in the Claude session |
| `M-i a` | Ask Claude a quick question, about the selection if there is one |
| `M-i r` | Rewrite the selected lines |

To edit many files at once: search with `M-s r`, press `C-c C-e` to export the results,
`e` to edit them, `C-c C-c` to finish, and `C-x s` to save the files.

In a terminal, `C-,`, `C-.`, `C-;`, `C-'` and ``C-` `` need one that supports the Kitty
keyboard protocol, such as Ghostty.

## License

Copyright (C) Henry Wang. You may use, change and share this configuration under the
[GNU General Public License](LICENSE), version 3 or later.
