<div align = "center">

<h1><a href="https://2kabhishek.github.io/gitrim">gitrim</a></h1>

<a href="https://github.com/2KAbhishek/gitrim/blob/main/LICENSE">
<img alt="License" src="https://img.shields.io/github/license/2kabhishek/gitrim?style=flat&color=eee&label="> </a>

<a href="https://github.com/2KAbhishek/gitrim/graphs/contributors">
<img alt="People" src="https://img.shields.io/github/contributors/2kabhishek/gitrim?style=flat&color=ffaaf2&label=People"> </a>

<a href="https://github.com/2KAbhishek/gitrim/stargazers">
<img alt="Stars" src="https://img.shields.io/github/stars/2kabhishek/gitrim?style=flat&color=98c379&label=Stars"></a>

<a href="https://github.com/2KAbhishek/gitrim/network/members">
<img alt="Forks" src="https://img.shields.io/github/forks/2kabhishek/gitrim?style=flat&color=66a8e0&label=Forks"> </a>

<a href="https://github.com/2KAbhishek/gitrim/watchers">
<img alt="Watches" src="https://img.shields.io/github/watchers/2kabhishek/gitrim?style=flat&color=f5d08b&label=Watches"> </a>

<a href="https://github.com/2KAbhishek/gitrim/pulse">
<img alt="Last Updated" src="https://img.shields.io/github/last-commit/2kabhishek/gitrim?style=flat&color=e06c75&label="> </a>

</div>

Tool to trim accidentally pushed or obsolete files from git history.

## Installation

### 🍺 Homebrew (macOS arm64 & Linux)

```bash
brew install 2KAbhishek/tap/gitrim
```

### 🛠️ From Source

Clone this repo using:

```bash
git clone https://github.com/2kabhishek/gitrim
cd gitrim
# Setup symlink, make sure target directory is added to PATH
ln -sfnv $PWD/gitrim.sh ~/Applications/bin
```

### Usage

Run `gitrim` to open the interactive `fzf` action menu (falls back to the classic numbered menu when `fzf` is not installed).

- **Select Repository** uses an `fzf` repo picker with status and size (`--preview2` on `fzf 0.77+`) previews.
- **Trim Files from History** uses an `fzf` picker over files in git history with history and file-content (`--preview2` on `fzf 0.77+`) previews.
- **Safety confirmations:** Destructive actions (`Trim Files`, `Clean Local Repo`, and `Push Changes`) prompt `[y/N]` before running.
- **Keybindings:** `Ctrl-v` toggles the secondary preview (`fzf 0.77+`).

### Prerequisites

- `git`
- Optional: `fzf` (`0.77+` recommended for `--preview2` dual previews)
- Optional: `dust` and `bat` for richer disk usage and file previews

### More Info

[Blog Post](https://2kabhishek.blogspot.com/2019/08/trim-unnecessary-files-from-git-history.html) with some discussion.
