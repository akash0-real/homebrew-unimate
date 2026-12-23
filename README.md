# homebrew-unimate

Private Homebrew tap and Windows/Unix installers for **UniMate** (`akash0-real/UniMate-web`).

Installing via **Homebrew** (macOS/Linux) or **PowerShell `irm | iex`** (Windows) avoids browser download quarantine (macOS Gatekeeper `com.apple.quarantine` and Windows SmartScreen Mark-of-the-Web) without requiring an Apple Developer or Windows code-signing certificate.

---

## macOS & Linux (Homebrew)

Because `akash0-real/UniMate-web` and `akash0-real/homebrew-unimate` are currently **private**, export a GitHub token with `repo` access (for example via GitHub CLI):

```bash
export HOMEBREW_GITHUB_API_TOKEN="$(gh auth token)"
brew tap akash0-real/unimate https://github.com/akash0-real/homebrew-unimate.git
brew install unimate
```

> If the repositories are made public in the future, `HOMEBREW_GITHUB_API_TOKEN` is no longer needed:
> ```bash
> brew tap akash0-real/unimate
> brew install unimate
> ```

Launch the desktop app:

```bash
unimate
```

---

## Windows (PowerShell `irm | iex`)

### Private repository (using GitHub CLI)

```powershell
gh api repos/akash0-real/homebrew-unimate/contents/install.ps1 -H "Accept: application/vnd.github.raw" | iex
```

Or with a GitHub token in `$env:GH_TOKEN`:

```powershell
$env:GH_TOKEN = "<your-github-token>"
irm -Headers @{ Authorization = "Bearer $env:GH_TOKEN" } https://raw.githubusercontent.com/akash0-real/homebrew-unimate/main/install.ps1 | iex
```

### Public repository (once public)

```powershell
irm https://raw.githubusercontent.com/akash0-real/homebrew-unimate/main/install.ps1 | iex
```

The installer downloads `unimate-windows-x86_64.zip`, verifies its SHA-256 checksum, extracts to `%LOCALAPPDATA%\UniMate`, runs `Unblock-File`, adds it to your user `PATH`, and creates a **UniMate** Start Menu shortcut.

---

## Linux / macOS Shell Installer (alternative to Homebrew)

```bash
gh api repos/akash0-real/homebrew-unimate/contents/install.sh -H "Accept: application/vnd.github.raw" | bash
```

---

## Automatic Updates from Release CI

`akash0-real/UniMate-web`'s `.github/workflows/release.yml` automatically updates `Formula/unimate.rb` (version + SHA-256 checksums) and syncs `install.ps1` and `install.sh` into this repo on every release when a `HOMEBREW_TAP_TOKEN` repository secret (a Personal Access Token with `repo` scope on `akash0-real/homebrew-unimate`) is configured in `UniMate-web`.
