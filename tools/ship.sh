#!/usr/bin/env bash
# Publishes a finished version: tests a clean copy, pushes, creates the GitHub release, waits for its downloads, publishes the website
# and updates the game on this PC. Usage: tools/ship.sh 0.1.0 [--check]   (--check: only the quick conditions, changes nothing)
# May be started again after a failure: what is already done is skipped. Rules: COLLAB.md.
set -euo pipefail
cd "$(dirname "$0")/.."
V="${1:?version, e.g. 0.1.0}"; TAG="v$V"; NOTES=".agent-handoff/release-notes/$V.md"; ASSETS=8
die() { echo "ship: $*" >&2; exit 1; }
[[ "$V" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "version must look like 0.1.0"

# ---- conditions
board="$(sed -n '/^## This version: '"${V//./\\.}"'\b/,/^## /p' COLLAB.md)"
[[ -n "$board" ]] || die "COLLAB.md has no section 'This version: $V'"
grep -q '^- \[x\]' <<<"$board" || die "no finished task in COLLAB.md"
if grep -E '^- \[[^x]\]' <<<"$board"; then die "these tasks are not finished"; fi
if grep -E '^- \[x\] U' <<<"$board" | grep -v reviewed; then die "Claude has not reviewed these tasks of Codex"; fi
[[ "$(git branch --show-current)" == main ]] || die "not on main"
[[ -z "$(git status --porcelain)" ]] || die "there are uncommitted changes"
grep -q "VERSION := \"$V\"" godot/core/version.gd || die "godot/core/version.gd is not $V"
grep -q "config/version=\"$V\"" godot/project.godot || die "godot/project.godot is not $V"
grep -q "\"softwareVersion\":\"$V\"" website/index.html || die "website/index.html is not $V"
[[ -s "$NOTES" ]] || die "$NOTES is missing"
[[ -z "$(git ls-files art/reference '*.zip')" ]] || die "reference pictures or zip archives are in the repository"
gh auth status >/dev/null 2>&1 || die "gh is not signed in"
git fetch -q origin main
git merge-base --is-ancestor origin/main HEAD || die "GitHub has commits that are missing here"
echo "ship: $V is ready"
[[ "${2:-}" == --check ]] && exit 0

# ---- the full tests on exactly what is committed
HEAD="$(git rev-parse HEAD)"; PASSED="$HOME/.cache/dragon-legend-tested"
if [[ "$(cat "$PASSED" 2>/dev/null)" != "$HEAD" ]]; then
  COPY="$HOME/.cache/dragon-legend-ship"; git worktree remove --force "$COPY" 2>/dev/null || true
  git worktree add -q --detach "$COPY" "$HEAD"
  trap 'git worktree remove --force "$COPY" 2>/dev/null || true' EXIT
  [[ -d node_modules ]] && ln -s "$PWD/node_modules" "$COPY/node_modules"
  flock /tmp/dl_test.lock "$COPY/tools/godot_test.sh" --check-data > "$HOME/.cache/dragon-legend-ship.log" 2>&1 || die "tests failed, see ~/.cache/dragon-legend-ship.log"
  echo "$HEAD" > "$PASSED"
fi
echo "ship: tests passed"

# ---- publish
if ! gh release view "$TAG" >/dev/null 2>&1; then
  git push -q origin main
  gh release create "$TAG" --target "$HEAD" --title "The Dragon Legend" --notes-file "$NOTES"
fi
count() { gh release view "$TAG" --json assets -q '.assets|length'; }
for _ in $(seq 120); do
  [[ "$(count)" -ge $ASSETS ]] && break
  state="$(gh run list --workflow release.yml --limit 10 --json headBranch,conclusion -q "[.[]|select(.headBranch==\"$TAG\")][0].conclusion")"
  [[ "$state" == failure || "$state" == cancelled ]] && die "GitHub could not build the downloads (gh run list). The website still offers the old version."
  sleep 60
done
[[ "$(count)" -ge $ASSETS ]] || die "the downloads are not complete after two hours"
echo "ship: $TAG is on GitHub with all downloads"
tools/publish_site.sh "$V"

# ---- the user's PC
appdata="$(wslpath "$(cd /mnt/c && powershell.exe -NoProfile -Command '$env:APPDATA' | tr -d '\r')")"
localdata="$(wslpath "$(cd /mnt/c && powershell.exe -NoProfile -Command '$env:LOCALAPPDATA' | tr -d '\r')")"
if (cd /mnt/c && tasklist.exe) | grep -qi "the dragon legend"; then echo "ship: the game is running, so this PC was not updated. Start me again later."; exit 0; fi
tmp="$(mktemp -d "$HOME/.cache/dl-install.XXXX")"
gh release download "$TAG" -p Dragon-Legend-windows.zip -D "$tmp"
python3 -m zipfile -e "$tmp/Dragon-Legend-windows.zip" "$tmp/game"
exe="$(find "$tmp/game" -name 'The Dragon Legend.exe' -print -quit)"; [[ -n "$exe" ]] || die "no game in the Windows download"
save="$appdata/DragonLegend/profile.json"; [[ -f "$save" ]] && cp "$save" "${save%.json}.before-$V-$(date +%Y%m%d-%H%M).json"
cp -r "$(dirname "$exe")/." "$localdata/Programs/The Dragon Legend/"
rm -r "$tmp"
echo "ship: $V is published and installed"
