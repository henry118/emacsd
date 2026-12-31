# Working on this configuration

Layout, keys and setup are in `README.md`. This file has the decisions and the traps.
This repo is public: never mention work projects, internal names or machine details in it.

## Goals

- Speed is a key objective of every change. Emacs must start fast and never make the user wait
  for a key. A change that makes it slower needs a good reason and the user's agreement.
- Emacs 31 or newer only, with no code for older versions.
- macOS and Linux, in the GUI and in a terminal (Ghostty). No Windows.
- Mainly for Go, C/C++ and Python, often inside a running Docker container.
- Built-in features first. Add a package only when it is clearly better.
- One small file per topic in `lisp/`. No third-party code in the repo.
- Emacs must start without a network, an external tool or a font.

## Process

For each new feature or bug fix:

1. If the change is visible on screen or changes a key, propose it first and agree on it with the
   user. Show a drawing or an example. Write no code before that.
2. After the code change, ask separate agents to review it. Fix what they find and ask again,
   until no important issue is left.
3. Run the tests, for both function and speed (see Testing), and try the change with real keys.
   Fix every regression and slow action, then go back to step 2.
4. Add tests for the change, and make sure the GitHub workflow runs them. Run the workflow's
   steps in its own container image before the push. If a test cannot run on GitHub, say why.
5. Only then report the task as complete: what changed, what was tested and what was not.

## Rules

- Load a package when it is first used, not at startup: `:defer t`, `:bind` or `:hook`.
- Compare the startup time before and after a change to startup code or packages, in the GUI
  and in a terminal. Report both numbers.
- When the configuration starts using a new external tool, add it to `install-tools.sh` and
  to the README. Emacs must still start without it.
- When a key changes, update the table in the README. Check that Ghostty and macOS do not
  already use the key.
- `.gitignore` ignores everything by default. List each new top-level file there.

## Decisions

- Vertico, Consult and Corfu instead of Helm; Eglot instead of lsp-mode.
- Dropped on purpose: org, LaTeX, Perl, Ruby, Lua, PHP, PlantUML, email and chat.
- The documentation hint stays in the top right corner. At the cursor it was annoying.
- `golangci-lint` runs only on request, not on save.
- The theme and font match Ghostty: Catppuccin and DroidSansM Nerd Font Mono.
- Claude sessions start in manual mode, and Claude cannot run Lisp in Emacs.
- `claude-code-ide` is pinned to a commit. Read the changes before moving it forward.
- `eat` is the terminal, because it needs no downloaded binary.

## Testing

- Every change must work in these four setups, or say why one does not matter for it:

  | Setup | How to test it |
  | --- | --- |
  | Emacs on macOS, local files | `check.el`, `tests.el`, `perf.el`, real keys in the GUI and in Ghostty |
  | Files in a Docker container | `perf.el` with `/docker:NAME:/path`, in a throwaway container |
  | Emacs on Linux, local files | GitHub runs `check.el` and `tests.el`; keys and the GUI need a Linux machine |
  | Files on a Linux host, `/ssh:HOST:/path` | `perf.el` with that path; a request can take 100 ms or more |

- Never test in `~/.emacs.d`. Copy the files to a scratch folder and start
  `Emacs --init-directory=FOLDER`. Batch mode with the real folder installs packages there.
- `.github/check.el` checks startup and compiles the files. `.github/tests.el` tests our own
  functions. GitHub runs both on Linux for pull requests and for `main`. Run them on a scratch
  copy before a push; their headers say how.
- Add a test when one of our functions could lose data or fail without a message. Break the
  function once to see the test fail.
- `.github/perf.el` types common actions in a copy of the Kubernetes repo and fails if Emacs
  ignores the keyboard for too long. Run it after a change that could make Emacs wait, and add
  new actions to its list. GitHub does not run it, because it needs `gopls` and that repo.
- The tests do not cover keys, windows or containers. Test those in the GUI and in Ghostty. Send
  real keys; calling a command misses key conflicts.
- Use a throwaway container, never one that is in use, and remove it afterwards.
- The first start of a new copy is slow, because Emacs compiles the packages. Time the third.

## Traps

- macOS checks each compiled file (`.eln`) that Emacs loads. A new one takes about 0.2 seconds,
  so each package that loads at startup makes the first start after an update much slower.
- Docker leaves programs running in a container when Emacs quits. `init-remote.el` tags and
  stops them. Check for leftovers after changing it. After a crash of Emacs they stay.
- Eglot watches every directory of a project, which froze Emacs for 20 seconds in the Kubernetes
  repo. `init-lang.el` skips this above 500 directories. Test speed on a repo of that size.
- `gopls` answers nothing while it loads a project, a minute or more there. A blocking request,
  even the formatting on save, froze Emacs. See `my/eglot-request`.
- A container's `PATH` comes from its image. A login shell resets it.
- `:custom` in `use-package` does not reach variables that are not user options, such as
  `eglot-workspace-configuration`. Use `setq-default`.
- `defvar` a package's variable before binding it with `let` if the package loads later.
