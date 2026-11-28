#!/usr/bin/env bash
# Look for things that must never land in a public repo.
# Exit code 1 if anything suspicious is found. Review every hit by hand.
set -uo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO"

PATTERNS=(
  'gh[pousr]_[A-Za-z0-9]{30,}'                 # GitHub tokens
  'github_pat_[A-Za-z0-9_]{30,}'
  'sk-[A-Za-z0-9_-]{20,}'                      # OpenAI/Anthropic style keys
  'AKIA[0-9A-Z]{16}'                           # AWS
  'AIza[0-9A-Za-z_-]{35}'                      # Google API
  'xox[abpr]-[A-Za-z0-9-]{10,}'                # Slack
  '-----BEGIN [A-Z ]*PRIVATE KEY-----'
  '(password|passwd|secret|api[_-]?key|token|bearer)["'"'"' ]*[:=] *["'"'"']?[A-Za-z0-9/+_.-]{8,}'
)

hits=0
for p in "${PATTERNS[@]}"; do
  out="$(git ls-files -co --exclude-standard -z | xargs -0 grep -nIiE -- "$p" 2>/dev/null |
         grep -vE 'recaptureToken')"   # known false positives (QML variable names)
  if [ -n "$out" ]; then echo "== pattern: $p"; echo "$out" | cut -c1-200; hits=1; fi
done

# Files that should never be committed, by name
bad="$(git ls-files -co --exclude-standard | grep -iE '(^|/)(\.env|id_rsa|id_ed25519|hosts\.yml|credentials|\.netrc|kwallet|cookie|.*_history)$')"
[ -n "$bad" ] && { echo "== suspicious filenames"; echo "$bad"; hits=1; }

# Files over 50 MB (GitHub warns at 50, rejects at 100)
big="$(git ls-files -co --exclude-standard -z | xargs -0 -r find 2>/dev/null -maxdepth 0 -size +50M)"
[ -n "$big" ] && { echo "== files over 50MB"; echo "$big"; hits=1; }

[ "$hits" = 0 ] && echo "secret-scan: clean" || echo "secret-scan: REVIEW THE HITS ABOVE before pushing"
exit "$hits"
