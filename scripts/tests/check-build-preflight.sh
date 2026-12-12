#!/usr/bin/env bash
# Unsupported SSH-hook builds must fail before fetching or building components.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TEST_DIR"' EXIT

expect_rejection() {
  local expected="$1"
  shift
  if env WORK_DIR="${TEST_DIR}/work" "$@" bash "${ROOT_DIR}/scripts/build-bundle.sh" >"${TEST_DIR}/output" 2>&1; then
    printf 'FAIL: unsupported build was accepted\n' >&2
    exit 1
  fi
  grep -Fq "$expected" "${TEST_DIR}/output"
  test ! -e "${TEST_DIR}/work"
}

expect_rejection 'requires PERFEXT_BUILD_MODE=devcontainer' PERFEXT_BUILD_MODE=host
case "$(uname -m)" in
  arm64|aarch64) other_arch=amd64 ;;
  *) other_arch=arm64 ;;
esac
expect_rejection 'requires a native build' PERFEXT_BUILD_MODE=devcontainer TARGET_ARCH="$other_arch"

# A sethomevar override must not accidentally select that binary for other hooks.
(
  unset PERFEXT_PMIX_HOOK_BIN PERFEXT_SQUASHFS_MOUNTS_BIN PERFEXT_SSH_PRECREATE_HOOK_BIN
  PERFEXT_SETHOMEVAR_BIN="${TEST_DIR}/custom-sethomevar"
  source "${ROOT_DIR}/components.sh"
  test "$PERFEXT_PMIX_HOOK_BIN" = "$PERFEXT_BUILD_DIR/pmix_hook"
  test "$PERFEXT_SQUASHFS_MOUNTS_BIN" = "$PERFEXT_BUILD_DIR/squashfs_mounts"
  test "$PERFEXT_SSH_PRECREATE_HOOK_BIN" = "$PERFEXT_BUILD_DIR/ssh_precreate_hook"
)

printf 'PASS: build preflight and independent hook defaults\n'
