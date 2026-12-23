#!/bin/sh
# Fetch agent skills and reviewers on the fly into ~/.copilot without cloning repos or copying scripts.
#
# Security model:
#   1. Third-party repos (Dodaios/ste80-humanizer, mattpocock/skills) default to frozen commit SHAs.
#   2. Only regular non-executable Git blobs (mode 100644) ending in .md are ever downloaded.
#   3. Files stage in a temp directory with mode 0644 and pass a strict post-download audit before moving into ~/.copilot.

set -eu
umask 022

# Frozen upstream commit SHAs for third-party skill repositories.
STE80_REPO="Dodaios/ste80-humanizer"
STE80_PINNED_SHA="dc94757522792c4af70371a81a01465a6079ec28"

MATTPOCOCK_REPO="mattpocock/skills"
MATTPOCOCK_PINNED_SHA="8497ce434abe59d36dc159ef47d46b4f84912c4f"

# First-party reviewer repository tracks latest HEAD on every sync.
AWESOME_REVIEWERS_REPO="danielsada/awesome-reviewers"

COPILOT_DIR="${COPILOT_DIR:-$HOME/.copilot}"
USE_LATEST=0
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: ./scripts/sync-skills.sh [options]

Options:
  --latest     Fetch HEAD instead of pinned SHAs for third-party skill repos (still .md only)
  --dry-run    List all markdown files that would be synced without downloading or writing
  -h, --help   Show this help message
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --latest)
      USE_LATEST=1
      ;;
    --dry-run)
      DRY_RUN=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'Unknown option: %s\n\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
  shift
done

info() {
  printf '[skills] %s\n' "$*"
}

die() {
  printf '[skills] ERROR: %s\n' "$*" >&2
  exit 1
}

for cmd in curl jq; do
  command -v "$cmd" >/dev/null 2>&1 || die "'$cmd' is required to sync skills."
done

# Selected mattpocock/skills directories (20 engineering + 7 productivity + 6 selected in-progress).
MATTPOCOCK_SKILLS='
skills/engineering/ask-matt
skills/engineering/code-review
skills/engineering/codebase-design
skills/engineering/diagnosing-bugs
skills/engineering/domain-modeling
skills/engineering/grill-with-docs
skills/engineering/implement
skills/engineering/implement-spec
skills/engineering/improve-codebase-architecture
skills/engineering/pr
skills/engineering/prototype
skills/engineering/research
skills/engineering/retro
skills/engineering/setup-matt-pocock-skills
skills/engineering/tdd
skills/engineering/to-spec
skills/engineering/to-tickets
skills/engineering/triage
skills/engineering/wayfinder
skills/engineering/wizard
skills/productivity/grill-me
skills/productivity/grilling
skills/productivity/handoff
skills/productivity/teach
skills/productivity/to-questionnaire
skills/productivity/wait-what
skills/productivity/writing-for-agents
skills/in-progress/chief-of-staff
skills/in-progress/loop-me
skills/in-progress/perfect-docs
skills/in-progress/software-factory
skills/in-progress/writing-beats
skills/in-progress/writing-fragments
'

github_api_get() {
  endpoint="$1"
  if command -v gh >/dev/null 2>&1; then
    if gh api "$endpoint" 2>/dev/null; then
      return 0
    fi
  fi
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    curl -fsSL \
      -H "Accept: application/vnd.github+json" \
      -H "Authorization: Bearer $GITHUB_TOKEN" \
      "https://api.github.com/$endpoint"
  else
    curl -fsSL \
      -H "Accept: application/vnd.github+json" \
      "https://api.github.com/$endpoint"
  fi
}

resolve_commit_sha() {
  repo="$1"
  ref="$2"
  github_api_get "repos/${repo}/commits/${ref}" | jq -er '.sha'
}

TMP_WORK="$(mktemp -d)"
trap 'rm -rf "$TMP_WORK"' EXIT
STAGE_DIR="$TMP_WORK/stage"
MANIFEST="$TMP_WORK/manifest.tsv"
CURL_CFG="$TMP_WORK/curl.cfg"
mkdir -p "$STAGE_DIR/skills" "$STAGE_DIR/agents"
: > "$MANIFEST"

validate_rel_path() {
  p="$1"
  case "$p" in
    ""|/*|*..*|*"	"*|*"
"*)
      die "Unsafe relative path rejected: $p"
      ;;
  esac
  case "$p" in
    *.md) ;;
    *) die "Non-markdown file rejected: $p" ;;
  esac
}

append_manifest_entries() {
  repo="$1"
  sha="$2"
  pairs_file="$3"
  [ -s "$pairs_file" ] || die "Zero markdown files matched for $repo @ $sha"

  while IFS='	' read -r repo_path stage_rel; do
    [ -z "$repo_path" ] && continue
    validate_rel_path "$repo_path"
    validate_rel_path "$stage_rel"
    url="https://raw.githubusercontent.com/${repo}/${sha}/${repo_path}"
    out="${STAGE_DIR}/${stage_rel}"
    printf '%s\t%s\t%s\t%s\n' "$repo" "$stage_rel" "$url" "$out" >> "$MANIFEST"
  done < "$pairs_file"
}

# 1. Resolve target commit SHAs.
if [ "$USE_LATEST" = "1" ]; then
  ste80_sha="$(resolve_commit_sha "$STE80_REPO" "HEAD")"
  mattpocock_sha="$(resolve_commit_sha "$MATTPOCOCK_REPO" "HEAD")"
  info "Resolved latest SHAs:"
  info "  $STE80_REPO @ $ste80_sha"
  info "  $MATTPOCOCK_REPO @ $mattpocock_sha"
else
  ste80_sha="$STE80_PINNED_SHA"
  mattpocock_sha="$MATTPOCOCK_PINNED_SHA"
fi
awesome_sha="$(resolve_commit_sha "$AWESOME_REVIEWERS_REPO" "HEAD")"

# 2. Query trees and filter strictly to regular 100644 .md blobs.
info "Collecting markdown manifest for $STE80_REPO (${ste80_sha%"${ste80_sha#????????}"})..."
github_api_get "repos/${STE80_REPO}/git/trees/${ste80_sha}?recursive=1" | jq -r '
  .tree[]
  | select(.type == "blob" and .mode == "100644")
  | .path
  | select((. == "SKILL.md") or (startswith("references/") and endswith(".md")))
  | select(contains("..") | not)
  | "\(.)\tskills/ste80-humanizer/\(.)"
' > "$TMP_WORK/ste80.tsv"
append_manifest_entries "$STE80_REPO" "$ste80_sha" "$TMP_WORK/ste80.tsv"

info "Collecting markdown manifest for $MATTPOCOCK_REPO (${mattpocock_sha%"${mattpocock_sha#????????}"})..."
allowed_json="$(printf '%s\n' "$MATTPOCOCK_SKILLS" | sed '/^$/d' | jq -R . | jq -s .)"
github_api_get "repos/${MATTPOCOCK_REPO}/git/trees/${mattpocock_sha}?recursive=1" | jq -r --argjson allowed "$allowed_json" '
  .tree[]
  | select(.type == "blob" and .mode == "100644")
  | .path as $p
  | select($p | endswith(".md"))
  | select($p | contains("..") | not)
  | ($allowed[] | . as $prefix | select($p | startswith($prefix + "/"))) as $prefix
  | ($prefix | split("/") | last) as $skill_name
  | ($p | ltrimstr($prefix + "/")) as $rel
  | "\($p)\tskills/\($skill_name)/\($rel)"
' > "$TMP_WORK/mattpocock.tsv"
append_manifest_entries "$MATTPOCOCK_REPO" "$mattpocock_sha" "$TMP_WORK/mattpocock.tsv"

info "Collecting Copilot skills and agents for $AWESOME_REVIEWERS_REPO (${awesome_sha%"${awesome_sha#????????}"})..."
# Discover every skill directory (one containing SKILL.md) under the standalone and plugin skill
# roots, plus every flat plugin agent, so new reviewers and skills sync without editing this script.
github_api_get "repos/${AWESOME_REVIEWERS_REPO}/git/trees/${awesome_sha}?recursive=1" | jq -r '
  [
    .tree[]
    | select(.type == "blob" and .mode == "100644")
    | .path
    | select(endswith(".md"))
    | select(contains("..") | not)
  ] as $paths
  | [
      $paths[]
      | select(test("^(\\.github/skills|plugins/copilot/awesome-reviewers/skills)/[^/]+/SKILL\\.md$"))
      | sub("/SKILL\\.md$"; "")
    ] as $skill_roots
  | $paths[]
  | . as $p
  | if test("^plugins/copilot/awesome-reviewers/agents/[^/]+\\.agent\\.md$") then
      "\($p)\tagents/\($p | ltrimstr("plugins/copilot/awesome-reviewers/agents/"))"
    else
      (first($skill_roots[] | select(. as $root | $p | startswith($root + "/"))) // empty) as $root
      | "\($p)\tskills/\($root | split("/") | last)/\($p | ltrimstr($root + "/"))"
    end
' > "$TMP_WORK/awesome.tsv"
duplicate_dest="$(cut -f2 "$TMP_WORK/awesome.tsv" | sort | uniq -d)"
[ -z "$duplicate_dest" ] || die "Conflicting $AWESOME_REVIEWERS_REPO destinations: $duplicate_dest"
append_manifest_entries "$AWESOME_REVIEWERS_REPO" "$awesome_sha" "$TMP_WORK/awesome.tsv"

total_files="$(wc -l < "$MANIFEST" | tr -d ' ')"
[ "$total_files" -gt 0 ] || die "Manifest came back empty; aborting."

if [ "$DRY_RUN" = "1" ]; then
  info "Dry run: $total_files markdown files queued for $COPILOT_DIR:"
  awk -F '	' '{ printf "  [%s] %s\n", $1, $2 }' "$MANIFEST"
  exit 0
fi

# 3. Download raw .md files in parallel without cloning any repository.
jq -Rr 'split("\t") | "url = \(.[2] | @json)\noutput = \(.[3] | @json)"' "$MANIFEST" > "$CURL_CFG"

info "Downloading $total_files raw markdown files..."
if curl --help all 2>&1 | grep -q -- '--parallel'; then
  curl -fsSL --parallel --parallel-max 8 --create-dirs -K "$CURL_CFG"
else
  while IFS='	' read -r _ _ url out; do
    mkdir -p "$(dirname -- "$out")"
    curl -fsSL -o "$out" "$url"
  done < "$MANIFEST"
fi

# 4. Enforce non-executable 0644 permissions and audit staged tree before touching ~/.copilot.
find "$STAGE_DIR" -type f -exec chmod 0644 {} +

unexpected="$(
  find "$STAGE_DIR" \
    \( -type l \) -o \
    \( -type f ! -name '*.md' \) -o \
    \( -type f \( -perm -0100 -o -perm -0010 -o -perm -0001 \) \)
)"
if [ -n "$unexpected" ]; then
  die "Security check failed; unexpected or executable files found in staging: $unexpected"
fi

# 5. Install staged skills and agents into ~/.copilot, preserving any unrelated user items.
mkdir -p "$COPILOT_DIR/skills" "$COPILOT_DIR/agents"

skill_count=0
for skill_src in "$STAGE_DIR"/skills/*; do
  [ -d "$skill_src" ] || continue
  skill_name="$(basename -- "$skill_src")"
  [ -f "$skill_src/SKILL.md" ] || die "Staged skill '$skill_name' is missing SKILL.md"
  rm -rf "${COPILOT_DIR:?}/skills/$skill_name"
  mv "$skill_src" "$COPILOT_DIR/skills/$skill_name"
  skill_count=$((skill_count + 1))
done

agent_count=0
for agent_src in "$STAGE_DIR"/agents/*.agent.md; do
  [ -f "$agent_src" ] || continue
  agent_name="$(basename -- "$agent_src")"
  mv "$agent_src" "$COPILOT_DIR/agents/$agent_name"
  agent_count=$((agent_count + 1))
done

info "Installed $skill_count skills into $COPILOT_DIR/skills and $agent_count agents into $COPILOT_DIR/agents."
