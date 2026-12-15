cask "peakseek" do
  version "0.2.0"
  sha256 "80308dbefb6a7d7308244704a690230a2ab668b84dbd0792850b3e250b3ce2ca"

  url "https://github.com/jctosta/peakseek/releases/download/v#{version}/PeakSeek-#{version}.zip"
  name "PeakSeek"
  desc "Menu bar and CLI indicator for DeepSeek peak/off-peak pricing hours"
  homepage "https://jctosta.github.io/peakseek/"

  depends_on macos: :sonoma

  app "PeakSeek.app"
  binary "#{appdir}/PeakSeek.app/Contents/MacOS/peakseek", target: "peakseek"

  uninstall quit: "io.github.jctosta.peakseek"
end
