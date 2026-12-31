#!/bin/sh
# Install the command-line tools that this configuration uses.  Safe to run again.

old_path=$PATH
PATH="$PATH:${GOPATH:-$HOME/go}/bin:$HOME/.cargo/bin:$HOME/.local/bin"
status=0

have() { command -v "$1" >/dev/null 2>&1; }

# Usage: tool NAME INSTALLER ARGUMENT...
tool() {
    name=$1
    shift
    if have "$name"; then
        echo "ok         $name"
    elif ! have "$1"; then
        echo "SKIPPED    $name (needs $1)"
    elif "$@"; then
        echo "installed  $name"
    else
        echo "FAILED     $name"
        status=1
    fi
}

tool gopls go install golang.org/x/tools/gopls@latest
tool golangci-lint go install github.com/golangci/golangci-lint/v2/cmd/golangci-lint@latest
tool basedpyright uv tool install basedpyright
tool shellcheck uv tool install shellcheck-py
tool yamllint uv tool install yamllint
tool rg cargo install ripgrep --locked
tool comrak cargo install comrak --locked

# Rustup puts a rust-analyzer command on PATH even when the component is missing.
if have rustup; then
    rustup component add rust-analyzer rustfmt || status=1
else
    echo "SKIPPED    rust-analyzer, rustfmt (needs rustup)"
fi

for name in git cc clangd global gpg claude docker; do
    have "$name" || echo "BY HAND    $name"
done
# A clean macOS has these commands, but they only offer to install the developer tools.
if [ "$(uname)" = Darwin ] && ! xcode-select -p >/dev/null 2>&1; then
    echo "BY HAND    git, cc and clangd: run xcode-select --install"
fi

# Emacs and other programs find a tool only if its directory is on PATH.
for dir in "$HOME/.cargo/bin" "$HOME/.local/bin"; do
    case ":$old_path:" in
    *":$dir:"*) ;;
    *) [ ! -d "$dir" ] || echo "ADD TO PATH $dir" ;;
    esac
done
exit $status
