cask "peakseek" do
  version "0.1.0"
  sha256 "bbadf60afc462832ca22907e2c93bb52e4c7ddd479cbd35fa502b306ba16348d"

  url "https://github.com/jctosta/peakseek/releases/download/v#{version}/PeakSeek-#{version}.zip"
  name "PeakSeek"
  desc "Menu bar and CLI indicator for DeepSeek peak/off-peak pricing hours"
  homepage "https://github.com/jctosta/peakseek"

  depends_on macos: ">= :sonoma"

  app "PeakSeek.app"
  binary "#{appdir}/PeakSeek.app/Contents/MacOS/peakseek", target: "peakseek"

  uninstall quit: "io.github.jctosta.peakseek"
end
