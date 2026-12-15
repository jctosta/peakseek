cask "peakseek" do
  version "0.1.0"
  sha256 "e7044fd2716093411fcd37684c498332a961f165b6d1068b1d06a25eacfbffb8"

  url "https://github.com/jctosta/peakseek/releases/download/v#{version}/PeakSeek-#{version}.zip"
  name "PeakSeek"
  desc "Menu bar and CLI indicator for DeepSeek peak/off-peak pricing hours"
  homepage "https://github.com/jctosta/peakseek"

  depends_on macos: ">= :sonoma"

  app "PeakSeek.app"
  binary "#{appdir}/PeakSeek.app/Contents/MacOS/peakseek", target: "peakseek"

  uninstall quit: "io.github.jctosta.peakseek"
end
