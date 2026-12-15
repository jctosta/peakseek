class Peakseek < Formula
  desc "CLI indicator for DeepSeek peak/off-peak pricing hours"
  homepage "https://jctosta.github.io/peakseek/"
  version "0.2.0"
  license "MIT"

  if Hardware::CPU.arm?
    url "https://github.com/jctosta/peakseek/releases/download/v#{version}/peakseek-#{version}-linux-aarch64.tar.gz"
    sha256 "7767d4c6068c4aeec1731748cea88caecba5494a34c7e23e74fc1e130f472b07"
  else
    url "https://github.com/jctosta/peakseek/releases/download/v#{version}/peakseek-#{version}-linux-x86_64.tar.gz"
    sha256 "5742a94b7e3b39ff27387d3c43c1a5c860ed59b6d050d0a53bb692798d7132f4"
  end

  # Static Linux binaries. On macOS, install the app and CLI with the cask instead:
  # brew install --cask jctosta/peakseek/peakseek
  depends_on :linux

  def install
    bin.install "peakseek"
  end

  test do
    assert_equal "peakseek #{version}", shell_output("#{bin}/peakseek --version").strip
  end
end
