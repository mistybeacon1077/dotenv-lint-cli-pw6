# dotenv-lint-cli-pw6

A zero-dependency, POSIX `sh` linter for `.env` files. It catches the small mistakes that silently break deployments: invalid keys, duplicate keys, missing `=`, unquoted whitespace, stray inline comments, CRLF line endings, and missing required keys from a schema.

Built by @Alex Heath.

## Requirements

- Any POSIX shell (`sh`, `dash`, `bash`, `zsh`, `ash`) and standard coreutils (`mktemp`, `tr`, `cat`).
- No npm, pip, or third-party packages.

## Install

```sh
cp bin/dotenv-lint /usr/local/bin/dotenv-lint
chmod +x /usr/local/bin/dotenv-lint
```

Or run directly from a checkout:

```sh
sh bin/dotenv-lint .env
```

## Usage

```text
dotenv-lint [OPTIONS] [FILE ...]

Options:
  -s, --strict          Treat warnings as errors (exit 1 on warnings)
  -q, --quiet           Only print errors (suppress warnings and summary)
  -a, --allow-empty     Allow empty values (KEY=)
  -f, --schema FILE     Require keys listed in FILE (one key per line)
  -V, --version         Print version and exit
  -h, --help            Show this help and exit
```

With no `FILE` arguments, `dotenv-lint` reads standard input.

### Examples

Lint one or more files:

```sh
dotenv-lint .env .env.production
```

Lint standard input in a CI pipeline:

```sh
cat .env.example | dotenv-lint --strict --quiet
```

Enforce a required-key schema (`schema.env` may contain comments and blank lines):

```sh
cat > required.keys <<'EOF'
# Keys every environment must define
DATABASE_URL
SECRET_KEY
PORT
EOF

dotenv-lint --schema required.keys --strict .env.production
```

Report format:

```text
.env:3: [error] DUPLICATE_KEY duplicate key 'PORT'
.env:5: [warning] UNQUOTED_SPACE value contains whitespace without quotes
dotenv-lint: 1 error(s), 1 warning(s)
```

### Checks

| Code | Severity | Meaning |
| --- | --- | --- |
| `NO_EQUALS` | error | Line is not a `KEY=VALUE` assignment |
| `INVALID_KEY` | error | Key does not match `[A-Za-z_][A-Za-z0-9_]*` |
| `DUPLICATE_KEY` | error | Key appears more than once in the same file |
| `MISSING_KEY` | error | Key required by `--schema` was not found |
| `GARBAGE_AFTER_QUOTE` | error | Characters after a quoted value's closing quote |
| `LEADING_SPACE` | warning | Whitespace before the key |
| `TRAILING_SPACE_KEY` | warning | Whitespace after the key name |
| `TRAILING_SPACE_VALUE` | warning | Trailing whitespace after a quoted value |
| `UNQUOTED_SPACE` | warning | Whitespace inside an unquoted value |
| `EMPTY_VALUE` | warning | Empty value (`KEY=`), disabled by `--allow-empty` |
| `INLINE_COMMENT` | warning | ` # ...` inside an unquoted value |
| `CRLF` | warning | Windows CRLF line endings |

### Exit codes

- `0` — no problems (or warnings only, without `--strict`)
- `1` — errors found, or warnings found with `--strict`
- `2` — invalid command-line usage
- `3` — a file or schema could not be read

## Tests

```sh
sh test/dotenv-lint.test.sh
```

## License

MIT — see [LICENSE](LICENSE).
