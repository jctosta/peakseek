cask "peakseek" do
  version "0.1.0"
  sha256 "45c4b88730ad54bce9a27a94e37c79ae06568e5aac190e97af7cfef311b063ca"

  url "https://github.com/jctosta/peakseek/releases/download/v#{version}/PeakSeek-#{version}.zip"
  name "PeakSeek"
  desc "Menu bar and CLI indicator for DeepSeek peak/off-peak pricing hours"
  homepage "https://github.com/jctosta/peakseek"

  depends_on macos: ">= :sonoma"

  app "PeakSeek.app"
  binary "#{appdir}/PeakSeek.app/Contents/MacOS/peakseek", target: "peakseek"
end
