#!/usr/bin/env bash
# Unstuck Coach installer: loads the coach into Claude Code, Hermes, or a Codex / AI IDE folder.
# Needs bash plus curl or git. No Python, no sudo. A failing step exits non-zero and is named.
# Works on bash 3.2 (macOS default) and newer: no ${var,,}, no associative arrays, no mapfile.
set -euo pipefail

REPO="simongonzalezdc/unstuck-coach"
URL="https://github.com/${REPO}"
FIRST_PROMPT="I need a coach to get started on this."
HOST=""
REF="main"
TARGET_DIR=""
DRY_RUN=0
STEP="parse arguments"
WORK=""
SOURCE_DIR=""
SHA=""
REF_DESC=""

usage() {
  cat <<EOF
Usage: bash install.sh [--host <claude-code|hermes|codex|folder>] [--ref <branch|tag|sha|dir>]
                        [--dir <path>] [--dry-run]

Loads Unstuck Coach into a host so the coach loads itself. Nothing to paste.

  --host <name>   claude-code  (default) copy skills/unstuck-coach/SKILL.md, coach/ and
                              reference/ into the Claude Code personal skill folder
                              (~/.claude/skills/unstuck-coach). Claude Code loads the skill
                              itself when you are stuck. Re-running replaces that one skill.
                 hermes       run: hermes plugins install ${URL} --ref <sha> --enable
                 codex        clone to ~/unstuck-coach and print the codex line to start;
                 folder       the same folder is the install for any AI IDE (Antigravity,
                              Cursor, Windsurf). AGENTS.md is the entrypoint they read.
  --ref <ref>     branch, tag or 40-character commit to install (default: main).
                 An existing directory installs from that checkout instead (offline;
                 the hermes host needs a published commit and is refused for a directory).
  --dir <path>    destination for the claude-code skill folder or the codex/folder clone
  --dry-run       print the plan and write nothing

Without --host the installer asks one question; Enter chooses claude-code.
EOF
}

err() { printf 'install.sh: %s\n' "$*" >&2; }
say() { printf '%s\n' "$*"; }

on_exit() {
  rc=$?
  if [[ -n "$WORK" && -d "$WORK" ]]; then rm -rf -- "$WORK"; fi
  if (( rc != 0 )); then err "step failed: ${STEP} (exit ${rc})"; fi
}
trap on_exit EXIT

while (( $# )); do
  case "$1" in
    --host)    (( $# >= 2 )) || { err "--host needs a value"; exit 2; }; HOST="$2"; shift 2 ;;
    --ref)     (( $# >= 2 )) || { err "--ref needs a value"; exit 2; }; REF="$2"; shift 2 ;;
    --dir)     (( $# >= 2 )) || { err "--dir needs a value"; exit 2; }; TARGET_DIR="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) err "unknown argument: $1 (try --help)"; exit 2 ;;
  esac
done

# ---- host -------------------------------------------------------------------
STEP="choose a host"
if [[ -z "$HOST" ]]; then
  printf 'Load the coach into which host? [claude-code / hermes / codex / folder, default: claude-code] ' >&2
  if ! read -r HOST; then HOST=""; fi
  printf '\n' >&2
fi
HOST="$(printf '%s' "$HOST" | tr '[:upper:]' '[:lower:]')"
case "$HOST" in
  ""|claude-code|claude|claudecode|cc) HOST="claude-code" ;;
  hermes) HOST="hermes" ;;
  codex|folder) HOST="folder" ;;
  *) err "unknown host '$HOST' (claude-code / hermes / codex / folder)"; exit 2 ;;
esac

# ---- ref --------------------------------------------------------------------
STEP="resolve the ref"
if [[ -d "$REF" ]]; then
  SOURCE_DIR="$(cd "$REF" && pwd)"
  REF_DESC="local checkout $SOURCE_DIR"
  if [[ "$HOST" == "hermes" ]]; then
    err "the hermes host needs a published commit: --ref must be a branch, tag or sha, not a directory"
    exit 2
  fi
else
  if [[ "$REF" =~ ^[0-9a-f]{40}$ ]]; then
    SHA="$REF"
  elif command -v git >/dev/null 2>&1; then
    for pattern in "refs/heads/$REF" "refs/tags/$REF" "$REF"; do
      SHA="$(git ls-remote "$URL.git" "$pattern" 2>/dev/null | head -n 1 | cut -f1 || true)"
      [[ "$SHA" =~ ^[0-9a-f]{40}$ ]] && break
      SHA=""
    done
  fi
  if [[ -z "$SHA" ]] && command -v curl >/dev/null 2>&1; then
    SHA="$(curl -fsSL "https://api.github.com/repos/${REPO}/commits/${REF}" 2>/dev/null | grep -m1 '"sha"' | cut -d'"' -f4 || true)"
  fi
  [[ "$SHA" =~ ^[0-9a-f]{40}$ ]] || { err "could not resolve '$REF' to a commit on $URL"; exit 1; }
  REF_DESC="$REF at $SHA"
fi

# ---- destination ------------------------------------------------------------
STEP="choose the destination"
case "$HOST" in
  claude-code) DEST="${TARGET_DIR:-$HOME/.claude/skills/unstuck-coach}" ;;
  hermes)      DEST="" ;;
  folder)      DEST="${TARGET_DIR:-$HOME/unstuck-coach}" ;;
esac
if [[ -n "$DEST" ]]; then
  case "$DEST" in
    /|//|"$HOME"|"$HOME/") err "refusing destination '$DEST': it must be its own folder, not / or your home directory"; exit 2 ;;
  esac
  if [[ -d "$DEST" ]]; then
    OTHER="$(ls -A "$DEST" | grep -v -x -e SKILL.md -e coach -e reference || true)"
    [[ -z "$OTHER" ]] || { err "refusing destination '$DEST': it already holds other files ($OTHER); choose an empty folder"; exit 2; }
  fi
fi

# ---- steps ------------------------------------------------------------------
# Each step returns non-zero on failure; set -e exits and the EXIT trap names it.

fetch_tree() {
  # Sets TREE to a checkout of the coach files at SHA (or the local --ref directory).
  if [[ -n "$SOURCE_DIR" ]]; then TREE="$SOURCE_DIR"; return 0; fi
  STEP="download the coach files"
  WORK="$(mktemp -d "${TMPDIR:-/tmp}/unstuck-coach.XXXXXX")"
  if command -v curl >/dev/null 2>&1 && command -v tar >/dev/null 2>&1; then
    curl -fsSL "$URL/archive/$SHA.tar.gz" | tar -xz -C "$WORK"
    local tops=() d
    for d in "$WORK"/*/; do tops+=("${d%/}"); done
    (( ${#tops[@]} == 1 )) || { err "archive did not contain exactly one top-level folder"; return 1; }
    TREE="${tops[0]}"
  elif command -v git >/dev/null 2>&1; then
    git -c advice.detachedHead=false clone --quiet --no-checkout "$URL.git" "$WORK/repo"
    git -C "$WORK/repo" fetch --quiet --depth 1 origin "$SHA"
    git -C "$WORK/repo" checkout --quiet FETCH_HEAD
    TREE="$WORK/repo"
  else
    err "need curl or git to download the coach files"
    return 1
  fi
  [[ -f "$TREE/skills/unstuck-coach/SKILL.md" && -d "$TREE/coach" && -d "$TREE/reference" ]] || {
    err "the downloaded tree lacks skills/unstuck-coach/SKILL.md, coach/ or reference/"
    return 1
  }
}

install_claude_code() {
  local n replaced=""
  if [[ -d "$DEST" ]]; then
    for n in SKILL.md coach reference; do
      if [[ -e "$DEST/$n" ]]; then replaced="$replaced $n"; fi
    done
  fi
  if (( DRY_RUN )); then
    say "Plan: copy skills/unstuck-coach/SKILL.md, coach/ and reference/ into $DEST"
    [[ -n "$replaced" ]] && say "Plan: replace the earlier install:$replaced"
    return 0
  fi
  fetch_tree
  STEP="copy the coach files into $DEST"
  for n in $replaced; do rm -rf -- "$DEST/$n"; done
  mkdir -p -- "$DEST"
  cp "$TREE/skills/unstuck-coach/SKILL.md" "$DEST/SKILL.md"
  cp -R "$TREE/coach" "$DEST/coach"
  cp -R "$TREE/reference" "$DEST/reference"
  [[ -f "$DEST/SKILL.md" && -f "$DEST/coach/identity.md" && -f "$DEST/reference/safety-boundaries.md" ]] || {
    err "copy into $DEST is incomplete"; return 1; }
  [[ -n "$replaced" ]] && say "Replaced the earlier install in $DEST:$replaced"
  say "Installed the unstuck-coach skill into $DEST"
}

install_hermes() {
  if (( DRY_RUN )); then
    say "Plan: hermes plugins install $URL --ref $SHA --enable"
    say "Plan: Hermes runs its own plugin scan first and asks you to confirm its findings; this installer never passes --force for you"
    return 0
  fi
  command -v hermes >/dev/null 2>&1 || { err "hermes is not on PATH; install Hermes first or choose another host"; return 1; }
  say "Running: hermes plugins install $URL --ref $SHA --enable"
  say "Hermes runs its own plugin scan first and asks you to confirm its findings; this installer never passes --force for you"
  if ! hermes plugins install "$URL" --ref "$SHA" --enable; then
    err "hermes did not finish the install; its scan findings are printed above"
    err "Review them, then if you trust them run: hermes plugins install $URL --ref $SHA --enable --force"
    return 1
  fi
}

install_folder() {
  if [[ -n "$SOURCE_DIR" ]]; then
    if (( DRY_RUN )); then say "Plan: copy $SOURCE_DIR to $DEST"; return 0; fi
    [[ -e "$DEST" ]] && { err "$DEST already exists; pass --dir elsewhere"; return 1; }
    cp -R "$SOURCE_DIR" "$DEST"
  elif [[ -d "$DEST/.git" ]]; then
    if (( DRY_RUN )); then say "Plan: update the clone in $DEST to $SHA"; return 0; fi
    say "Updating the existing clone in $DEST"
    git -C "$DEST" fetch --quiet origin "$SHA"
    git -C "$DEST" checkout --quiet --detach FETCH_HEAD
  else
    if (( DRY_RUN )); then say "Plan: git clone $URL.git into $DEST at $SHA"; return 0; fi
    git -c advice.detachedHead=false clone --quiet "$URL.git" "$DEST"
    git -C "$DEST" checkout --quiet --detach "$SHA"
  fi
  [[ -f "$DEST/skills/unstuck-coach/SKILL.md" && -f "$DEST/coach/PROJECT_INSTRUCTIONS.md" && -d "$DEST/reference" ]] || { err "the folder at $DEST is incomplete"; return 1; }
  [[ -f "$DEST/AGENTS.md" ]] || err "note: this checkout has no AGENTS.md yet, so Codex and AI IDEs will not load the coach contract from the folder until it has one; ask the workspace to read coach/PROJECT_INSTRUCTIONS.md, coach/identity.md, coach/rules.md, coach/examples.md, and reference/ in the meantime"
  command -v codex >/dev/null 2>&1 || say "Note: codex is not on PATH; the folder is still a complete install for any AI IDE."
  say "Installed the coach folder at $DEST (AGENTS.md is the entrypoint Codex and AI IDEs read)"
  say "Start Codex with: codex -C $DEST \"$FIRST_PROMPT\""
}

# ---- run --------------------------------------------------------------------
say "Unstuck Coach installer"
say "  host:    $HOST"
say "  source:  $REF_DESC"
if [[ -n "$DEST" ]]; then say "  target:  $DEST"; fi
case "$HOST" in
  claude-code) STEP="install the Claude Code skill"; install_claude_code ;;
  hermes)      STEP="run hermes plugins install"; install_hermes ;;
  folder)      STEP="install the coach folder"; install_folder ;;
esac
if (( DRY_RUN )); then
  say "Dry run: nothing was written."
else
  case "$HOST" in
    claude-code) say "Claude Code loads the unstuck-coach skill when you say you are stuck. Start a chat with: \"$FIRST_PROMPT\"" ;;
    hermes)      say "Hermes lists the unstuck-coach skill and loads it when you say you are stuck. Start a chat with: \"$FIRST_PROMPT\"" ;;
  esac
fi
