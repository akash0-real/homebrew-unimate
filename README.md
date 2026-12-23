# homebrew-unimate

Official Homebrew tap, Windows PowerShell (`irm | iex`) installer, and precompiled release binaries for **UniMate**.

Installing via **Homebrew** (macOS/Linux) or **PowerShell `irm | iex`** (Windows) avoids browser download quarantine (macOS Gatekeeper `com.apple.quarantine` and Windows SmartScreen Mark-of-the-Web).

---

## macOS & Linux (Homebrew)

```bash
brew tap akash0-real/unimate
brew install unimate
```

Launch UniMate Desktop:

```bash
unimate
```

---

## Windows (PowerShell `irm | iex`)

```powershell
irm https://raw.githubusercontent.com/akash0-real/homebrew-unimate/main/install.ps1 | iex
```

The installer downloads `unimate-windows-x86_64.zip` from GitHub Releases, verifies its SHA-256 checksum, extracts to `%LOCALAPPDATA%\UniMate`, runs `Unblock-File`, adds it to your user `PATH`, and creates a **UniMate** Start Menu shortcut.

---

## Linux / macOS Shell Installer

```bash
curl -fsSL https://raw.githubusercontent.com/akash0-real/homebrew-unimate/main/install.sh | bash
```
