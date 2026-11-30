#!/bin/bash
# Runs SQL against the Seni Supabase project through the Management API.
#   scripts/sql.sh supabase/migrations/0001_init.sql
#   scripts/sql.sh -e "select count(*) from corners"
# Needs Secrets/supabase.env (SUPABASE_ACCESS_TOKEN, SUPABASE_REF). Never commit that file.
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; . Secrets/supabase.env; set +a
if [ "${1:-}" = "-e" ]; then SQL="$2"; else SQL="$(cat "$1")"; fi
python3 -c 'import json,sys; print(json.dumps({"query": sys.stdin.read()}))' <<<"$SQL" \
  | curl -sS "https://api.supabase.com/v1/projects/$SUPABASE_REF/database/query" \
      -H "Authorization: Bearer $SUPABASE_ACCESS_TOKEN" -H "Content-Type: application/json" --data-binary @-
echo
