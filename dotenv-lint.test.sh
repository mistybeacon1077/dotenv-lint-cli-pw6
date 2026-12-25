#!/bin/sh
# Test suite for dotenv-lint. Run with: sh test/dotenv-lint.test.sh

set -u

BIN=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)/bin/dotenv-lint
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT INT TERM

PASS=0
FAIL=0

assert_eq() {
    _name=$1
    _expected=$2
    _actual=$3
    if [ "$_expected" = "$_actual" ]; then
        PASS=$((PASS + 1))
    else
        FAIL=$((FAIL + 1))
        printf 'FAIL: %s\n  expected: %s\n  actual:   %s\n' "$_name" "$_expected" "$_actual"
    fi
}

assert_contains() {
    _name=$1
    _needle=$2
    _haystack=$3
    case "$_haystack" in
        *"$_needle"* )
            PASS=$((PASS + 1))
            ;;
        * )
            FAIL=$((FAIL + 1))
            printf 'FAIL: %s\n  expected output to contain: %s\n  actual:\n%s\n' "$_name" "$_needle" "$_haystack"
            ;;
    esac
}

# --- Clean file via stdin ---
out=$(printf 'FOO=bar\n# comment\n\nEXPORTED="hello world"\nEMPTY=\n' | "$BIN" -q 2>&1)
assert_eq "clean file exit" "0" "$?"
assert_eq "quiet clean output" "" "$out"

# --- Quoted values, export, comments ---
out=$(printf 'export API_KEY=abc123\nMSG="hello world"\nSINGLE='"'"'a b'"'"'\n' | "$BIN" -q 2>&1)
assert_eq "valid syntax exit" "0" "$?"
assert_eq "valid syntax output" "" "$out"

# --- Invalid key ---
out=$(printf '1BAD=value\n' | "$BIN" -q 2>&1)
assert_eq "invalid key exit" "1" "$?"
assert_contains "invalid key code" "INVALID_KEY" "$out"

# --- Missing equals ---
out=$(printf 'JUST_A_KEY\n' | "$BIN" -q 2>&1)
assert_eq "no equals exit" "1" "$?"
assert_contains "no equals code" "NO_EQUALS" "$out"

# --- Duplicate key ---
out=$(printf 'A=1\nA=2\n' | "$BIN" -q 2>&1)
assert_eq "duplicate key exit" "1" "$?"
assert_contains "duplicate key code" "DUPLICATE_KEY" "$out"
assert_contains "duplicate line number" "<stdin>:2:" "$out"

# --- Warnings are non-fatal unless --strict ---
out=$(printf 'EMPTY=\n' | "$BIN" 2>&1)
assert_eq "empty value warning exit" "0" "$?"
assert_contains "empty value code" "EMPTY_VALUE" "$out"

out=$(printf 'EMPTY=\n' | "$BIN" -q 2>&1)
assert_eq "quiet suppresses warnings" "" "$out"

out=$(printf 'EMPTY=\n' | "$BIN" --strict -q 2>&1)
assert_eq "strict fails on warning" "1" "$?"
assert_eq "strict quiet output" "" "$out"

out=$(printf 'EMPTY=\n' | "$BIN" --allow-empty --strict -q 2>&1)
assert_eq "allow-empty with strict" "0" "$?"

# --- Whitespace warnings ---
out=$(printf '  KEY=value\n' | "$BIN" 2>&1)
assert_contains "leading whitespace" "LEADING_SPACE" "$out"

out=$(printf 'KEY =value\n' | "$BIN" 2>&1)
assert_contains "trailing space in key" "TRAILING_SPACE_KEY" "$out"
assert_contains "invalid key after trim" "INVALID_KEY" "$out"

out=$(printf 'KEY=hello world\n' | "$BIN" 2>&1)
assert_contains "unquoted space" "UNQUOTED_SPACE" "$out"

out=$(printf 'KEY="hello" junk\n' | "$BIN" 2>&1)
assert_contains "garbage after quote" "GARBAGE_AFTER_QUOTE" "$out"

out=$(printf 'KEY="hello" \n' | "$BIN" 2>&1)
assert_contains "trailing space after quote" "TRAILING_SPACE_VALUE" "$out"

# --- Inline comment ---
out=$(printf 'KEY=value # note\n' | "$BIN" 2>&1)
assert_contains "inline comment" "INLINE_COMMENT" "$out"

# --- CRLF detection ---
out=$(printf 'KEY=value\r\n' | "$BIN" 2>&1)
assert_contains "crlf warning" "CRLF" "$out"

# --- Schema checks ---
cat > "$TMP/schema" <<EOF
# required keys
DB_HOST
DB_PORT
EOF
printf 'DB_HOST=localhost\n' > "$TMP/env"

out=$("$BIN" -q -f "$TMP/schema" "$TMP/env" 2>&1)
assert_eq "schema missing key exit" "1" "$?"
assert_contains "schema missing code" "MISSING_KEY" "$out"
assert_contains "schema missing key name" "DB_PORT" "$out"

printf 'DB_HOST=localhost\nDB_PORT=5432\nEXTRA=1\n' > "$TMP/env"
out=$("$BIN" -q -f "$TMP/schema" "$TMP/env" 2>&1)
assert_eq "schema satisfied exit" "0" "$?"
assert_eq "schema satisfied output" "" "$out"

# --- Multiple files and header printing ---
printf 'A=1\n' > "$TMP/one.env"
printf 'B=2\n' > "$TMP/two.env"
out=$("$BIN" "$TMP/one.env" "$TMP/two.env" 2>&1)
assert_eq "multiple files exit" "0" "$?"
assert_contains "headers printed" "# $TMP/one.env" "$out"
assert_contains "second header printed" "# $TMP/two.env" "$out"
assert_contains "summary printed" "0 error(s), 0 warning(s)" "$out"

# --- Missing file and bad option ---
out=$("$BIN" -q "$TMP/does-not-exist.env" 2>&1)
assert_eq "missing file exit" "3" "$?"
assert_contains "missing file message" "cannot read file" "$out"

out=$("$BIN" --nope 2>&1)
assert_eq "unknown option exit" "2" "$?"
assert_contains "unknown option message" "unknown option" "$out"

out=$("$BIN" --version 2>&1)
assert_eq "version exit" "0" "$?"
assert_contains "version text" "dotenv-lint 1.0.0" "$out"

out=$("$BIN" --help 2>&1)
assert_eq "help exit" "0" "$?"
assert_contains "help usage" "Usage:" "$out"

printf 'Passed: %s, Failed: %s\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ] || exit 1
