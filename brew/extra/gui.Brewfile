# extra/gui.Brewfile — opt-in desktop apps. Leave out on Jamf machines where IT
# owns /Applications; each cask is skipped if the app is already there anyway.

# Skip an app IT installed outside brew (it exists, but brew has no Caskroom
# entry for it). Apps brew manages stay listed, so cleanup never removes them.
it_owned = ->(app, token) { ["/Applications", "#{Dir.home}/Applications"].any? { |d| File.exist?("#{d}/#{app}.app") } && !File.exist?("#{ENV.fetch("HOMEBREW_PREFIX", "/opt/homebrew")}/Caskroom/#{token}") }

cask "zed"       unless it_owned.("Zed", "zed")
cask "raycast"   unless it_owned.("Raycast", "raycast")
cask "rectangle" unless it_owned.("Rectangle", "rectangle")
