#!/usr/bin/env bash
# Runs the migrations and RLS tests on a throwaway local PostgreSQL cluster.
# Needs the PostgreSQL server binaries (initdb, pg_ctl) and psql.
# Usage: supabase/tests/run_rls_tests.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
bin="$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1 || true)"
[ -n "$bin" ] || bin="$(dirname "$(command -v initdb)")"
work="$(mktemp -d)"
sock="$work/sock"; mkdir -p "$sock"
cleanup() { "$bin/pg_ctl" -D "$work/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$work"; }
trap cleanup EXIT
"$bin/initdb" -D "$work/data" -A trust -U postgres >/dev/null
"$bin/pg_ctl" -D "$work/data" -o "-c listen_addresses='' -k $sock" -w -l "$work/log" start >/dev/null
psql_() { psql -h "$sock" -U postgres -v ON_ERROR_STOP=1 -q "$@"; }
psql_ -d postgres -c "create database t" >/dev/null
psql_ -d t -f "$here/support_mock_supabase.sql" >/dev/null
for m in "$here"/../migrations/*.sql; do psql_ -d t -f "$m" >/dev/null; done
for test in "$here"/*_rls_test.sql; do
  if out="$(psql_ -d t -f "$test" 2>&1)"; then
    echo "== $(basename "$test")"
    echo "$out" | grep -E "ok - "
  else
    echo "$out"; exit 1
  fi
done
echo "ALL RLS TESTS PASSED"
