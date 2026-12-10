#!/usr/bin/env bash
# Sonde P2-500 : lance sonde-fuites.test.ts contre une COPIE du mod ecluse-sas
# (le mod n'est jamais modifié). Exige `claude` (Claude Code ≥ 2.1.287).
# Usage, depuis la racine du dépôt : bash agent/specs/P2-500/lancer.sh
set -euo pipefail
racine="$(cd "$(dirname "$0")/../../.." && pwd)"
copie="$(mktemp -d)"
trap 'rm -rf "$copie"' EXIT
cp -r "$racine/integrations/claude-code/ecluse-sas/." "$copie/"
rm -f "$copie"/tests/*.test.ts
cp "$racine/agent/specs/P2-500/sonde-fuites.test.ts" "$copie/tests/"
claude plugin test "$copie" || true
