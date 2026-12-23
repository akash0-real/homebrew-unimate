# frozen_string_literal: true

class Unimate < Formula
  desc "Verified campus collaboration OS — native Rune desktop app and Axum server"
  homepage "https://github.com/akash0-real/homebrew-unimate"
  version "0.1.2"
  license :cannot_represent

  on_macos do
    on_arm do
      url "https://github.com/akash0-real/homebrew-unimate/releases/download/v0.1.2/unimate-macos-aarch64.tar.gz"
      sha256 "c5dbe2c764ac460f52532b99816f5961a7a4bfdb6b70244e2503cb593f502a85"
    end
  end

  on_linux do
    on_intel do
      url "https://github.com/akash0-real/homebrew-unimate/releases/download/v0.1.2/unimate-linux-x86_64.tar.gz"
      sha256 "28f07900c0c93c8236df035971a97644c1b8c7a8fd08d8082f2d901051e19760"
    end
  end

  def install
    bin.install "unimate-desktop"
    bin.install "unimate-server"
    bin.install_symlink "unimate-desktop" => "unimate"
    pkgshare.install "web" if Dir.exist?("web")
    pkgshare.install "README.md", "DEPLOYMENT.md", ".env.example"
  end

  def caveats
    <<~EOS
      Launch UniMate Desktop with:
        unimate
      (or `unimate-desktop`)

      Run the local server with:
        unimate-server

      Web assets and example config are installed in:
        #{opt_pkgshare}
    EOS
  end

  test do
    assert_predicate bin/"unimate-desktop", :executable?
    assert_predicate bin/"unimate-server", :executable?
    assert_predicate bin/"unimate", :executable?
  end
end
