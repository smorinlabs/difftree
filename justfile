# difftree task runner
# Run `just` or `just --list` to see available recipes.

# Symlink-install location (already on PATH); the real install uses ~/.cargo/bin via cargo.
bindir  := home_directory() / ".local" / "bin"
binname := "difftree"

# Show available recipes
default:
    @just --list

# Build (debug)
build:
    cargo build

# Build (release)
build-release:
    cargo build --release

# Remove difftree's own build output in every profile; compiled third-party packages stay
clean:
    cargo clean -p difftree
    cargo clean -p difftree --release
    cargo clean -p difftree --profile debugging
    cargo clean -p difftree --profile profiling

# Format the code
format:
    cargo fmt

# Check formatting without modifying files (CI)
format-check:
    cargo fmt --check

# Lint with clippy, treating warnings as errors
lint:
    cargo clippy -- -D warnings

# Typecheck (Rust's compiler front-end; faster than a full build)
typecheck:
    cargo check

# Run the test suite
test:
    cargo test

# Run the binary, forwarding any arguments: `just run -aG .`
run *ARGS:
    cargo run -- {{ARGS}}

# Format-check, lint, typecheck, and test
all: format-check lint typecheck test

# Run local CI parity checks for the current OS (override via LOCAL_CI_OS_OVERRIDE=Linux|Darwin; pass --dry-run to preview)
[group('workflow')]
[positional-arguments]
ci-local *args:
    #!/usr/bin/env bash
    set -euo pipefail
    dry_run=0
    for arg in "$@"; do
        case "$arg" in
            --dry-run) dry_run=1 ;;
            *) echo "Unknown option for ci-local: $arg (supported: --dry-run)" >&2; exit 2 ;;
        esac
    done
    raw_os="${LOCAL_CI_OS_OVERRIDE:-$(uname -s)}"
    case "$raw_os" in
        Darwin|darwin|macOS|macos) target_os="macos" ;;
        Linux|linux)               target_os="linux" ;;
        *) echo "Unsupported OS for ci-local: ${raw_os}" >&2; exit 1 ;;
    esac
    if [ "$dry_run" -eq 0 ]; then
        command -v cargo >/dev/null 2>&1 || { echo "Missing prerequisite: cargo (https://rustup.rs)" >&2; exit 1; }
        cargo fmt --version >/dev/null 2>&1 || { echo "Missing prerequisite: rustfmt (rustup component add rustfmt)" >&2; exit 1; }
        cargo clippy --version >/dev/null 2>&1 || { echo "Missing prerequisite: clippy (rustup component add clippy)" >&2; exit 1; }
    fi
    echo "[ci-local] target_os=${target_os}"
    if [ "$target_os" = "macos" ]; then
        echo "[ci-local] SKIP (Linux-only): build-release"
        steps=(
            "just format-check"
            "just lint"
            "just typecheck"
            "just test"
        )
    else
        steps=(
            "just format-check"
            "just lint"
            "just typecheck"
            "just test"
            "just build-release"
        )
    fi
    for cmd in "${steps[@]}"; do
        if [ "$dry_run" -eq 1 ]; then
            echo "[dry-run] $cmd"
        else
            echo "==> $cmd"
            $cmd
        fi
    done

# Install the release binary to ~/.cargo/bin via cargo
install:
    cargo install --path .

# Uninstall the cargo-installed binary
uninstall:
    cargo uninstall {{binname}}

# Symlink-install: link ~/.local/bin -> the built release binary (auto-updates on rebuild)
install-symlink: build-release
    mkdir -p {{bindir}}
    ln -sf {{justfile_directory()}}/target/release/{{binname}} {{bindir}}/{{binname}}

# Remove the ~/.local/bin symlink (only if it is a symlink)
uninstall-symlink:
    if [ -L {{bindir}}/{{binname}} ]; then rm -f {{bindir}}/{{binname}}; fi
