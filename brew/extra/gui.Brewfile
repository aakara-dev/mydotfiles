# extra/gui.Brewfile — opt-in desktop apps. Leave out on Jamf machines where IT
# owns /Applications; each cask is skipped if the app is already there anyway.

cask "ghostty"   unless File.exist?("/Applications/Ghostty.app")
cask "zed"       unless File.exist?("/Applications/Zed.app")
cask "raycast"   unless File.exist?("/Applications/Raycast.app")
cask "rectangle" unless File.exist?("/Applications/Rectangle.app")
