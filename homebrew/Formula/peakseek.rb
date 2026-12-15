class Peakseek < Formula
  desc "CLI indicator for DeepSeek peak/off-peak pricing hours"
  homepage "https://jctosta.github.io/peakseek/"
  version "0.1.0"
  license "MIT"

  if Hardware::CPU.arm?
    url "https://github.com/jctosta/peakseek/releases/download/v#{version}/peakseek-#{version}-linux-aarch64.tar.gz"
    sha256 "15127c52615fcb5854266fe4958ba1761b04f4da657ed1a0bd81581aac65cccc"
  else
    url "https://github.com/jctosta/peakseek/releases/download/v#{version}/peakseek-#{version}-linux-x86_64.tar.gz"
    sha256 "567ec74ad81f8dd2bc3449447ceffeb521d1ec3c438aa17ff87370a5c2962a42"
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
