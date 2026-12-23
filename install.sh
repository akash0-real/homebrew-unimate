#!/usr/bin/env bash
# Installs UniMate Desktop & Server on macOS (Apple Silicon) and Linux (x86_64).
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/akash0-real/homebrew-unimate/main/install.sh | bash
set -euo pipefail

REPO="${UNIMATE_REPO:-akash0-real/homebrew-unimate}"
VERSION="${UNIMATE_VERSION:-latest}"
INSTALL_DIR="${UNIMATE_INSTALL_DIR:-$HOME/.local/share/unimate}"
BIN_DIR="${UNIMATE_BIN_DIR:-$HOME/.local/bin}"

OS="$(uname -s)"
ARCH="$(uname -m)"

case "$OS" in
    Darwin) TARGET_OS="macos" ;;
    Linux)  TARGET_OS="linux" ;;
    *)
        echo "Unsupported OS: $OS (expected Darwin or Linux)" >&2
        exit 1
        ;;
esac

case "$ARCH" in
    arm64|aarch64) TARGET_ARCH="aarch64" ;;
    x86_64|amd64)  TARGET_ARCH="x86_64" ;;
    *)
        echo "Unsupported architecture: $ARCH" >&2
        exit 1
        ;;
esac

TARGET="unimate-${TARGET_OS}-${TARGET_ARCH}"
ASSET_NAME="${TARGET}.tar.gz"
SHA_NAME="${ASSET_NAME}.sha256"

TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
if [ -z "$TOKEN" ] && command -v gh >/dev/null 2>&1; then
    TOKEN="$(gh auth token 2>/dev/null || true)"
fi

curl_api() {
    local url="$1"
    local accept="${2:-application/vnd.github+json}"
    if [ -n "$TOKEN" ]; then
        curl -fsSL -H "User-Agent: unimate-installer" -H "Accept: $accept" -H "Authorization: Bearer $TOKEN" "$url"
    else
        curl -fsSL -H "User-Agent: unimate-installer" -H "Accept: $accept" "$url"
    fi
}

if [ "$VERSION" = "latest" ]; then
    API_URL="https://api.github.com/repos/${REPO}/releases/latest"
else
    TAG="${VERSION#v}"
    API_URL="https://api.github.com/repos/${REPO}/releases/tags/v${TAG}"
fi

echo "==> Fetching UniMate release metadata (${VERSION}) from ${REPO}..."
RELEASE_JSON="$(curl_api "$API_URL")" || {
    echo "Failed to fetch release from ${REPO}. If the repo is private, run 'gh auth login' or set GH_TOKEN." >&2
    exit 1
}

if python3 -c 'import json' >/dev/null 2>&1; then
    PY="python3"
else
    PY="python"
fi

read -r TAG_NAME ASSET_URL SHA_URL <<EOF
$("$PY" -c '
import json, sys
asset_name, sha_name, has_token = sys.argv[1], sys.argv[2], sys.argv[3] == "1"
data = json.load(sys.stdin)
key = "url" if has_token else "browser_download_url"
assets = {a["name"]: a[key] for a in data.get("assets", [])}
print(data.get("tag_name", ""), assets.get(asset_name, ""), assets.get(sha_name, ""))
' "$ASSET_NAME" "$SHA_NAME" "$([ -n "$TOKEN" ] && echo 1 || echo 0)" <<< "$RELEASE_JSON")
EOF

if [ -z "$ASSET_URL" ]; then
    echo "Release ${TAG_NAME} does not contain asset '${ASSET_NAME}'." >&2
    exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "==> Downloading ${ASSET_NAME} (${TAG_NAME})..."
if [ -n "$TOKEN" ]; then
    curl_api "$ASSET_URL" "application/octet-stream" > "${TMP_DIR}/${ASSET_NAME}"
else
    curl -fsSL -H "User-Agent: unimate-installer" "$ASSET_URL" -o "${TMP_DIR}/${ASSET_NAME}"
fi

if [ -n "$SHA_URL" ]; then
    if [ -n "$TOKEN" ]; then
        curl_api "$SHA_URL" "application/octet-stream" > "${TMP_DIR}/${SHA_NAME}"
    else
        curl -fsSL -H "User-Agent: unimate-installer" "$SHA_URL" -o "${TMP_DIR}/${SHA_NAME}"
    fi
    EXPECTED="$(awk '{print $1}' "${TMP_DIR}/${SHA_NAME}")"
    if command -v sha256sum >/dev/null 2>&1; then
        ACTUAL="$(sha256sum "${TMP_DIR}/${ASSET_NAME}" | awk '{print $1}')"
    else
        ACTUAL="$(shasum -a 256 "${TMP_DIR}/${ASSET_NAME}" | awk '{print $1}')"
    fi
    if [ "$EXPECTED" != "$ACTUAL" ]; then
        echo "SHA-256 mismatch for ${ASSET_NAME}: expected ${EXPECTED}, got ${ACTUAL}" >&2
        exit 1
    fi
    echo "==> Verified SHA-256 checksum (${ACTUAL})"
fi

echo "==> Installing to ${INSTALL_DIR}..."
rm -rf "$INSTALL_DIR"
mkdir -p "$INSTALL_DIR" "$BIN_DIR"
tar -xzf "${TMP_DIR}/${ASSET_NAME}" -C "${TMP_DIR}"
cp -R "${TMP_DIR}/${TARGET}/." "${INSTALL_DIR}/"
chmod +x "${INSTALL_DIR}/unimate-desktop" "${INSTALL_DIR}/unimate-server"

if [ "$TARGET_OS" = "macos" ] && command -v xattr >/dev/null 2>&1; then
    xattr -dr com.apple.quarantine "$INSTALL_DIR" 2>/dev/null || true
fi

ln -sf "${INSTALL_DIR}/unimate-desktop" "${BIN_DIR}/unimate-desktop"
ln -sf "${INSTALL_DIR}/unimate-desktop" "${BIN_DIR}/unimate"
ln -sf "${INSTALL_DIR}/unimate-server" "${BIN_DIR}/unimate-server"

echo ""
echo "UniMate ${TAG_NAME} installed successfully!"
echo "  Run: unimate (or unimate-desktop)"
case ":$PATH:" in
    *":${BIN_DIR}:"*) ;;
    *) echo "  Note: add '${BIN_DIR}' to your PATH (e.g. export PATH=\"\$HOME/.local/bin:\$PATH\")" ;;
esac
