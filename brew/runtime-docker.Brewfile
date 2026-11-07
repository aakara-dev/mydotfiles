# runtime-docker.Brewfile — Docker Desktop. Skipped when the app already exists.

# Skip an app IT installed outside brew (it exists, but brew has no Caskroom
# entry for it). Apps brew manages stay listed, so cleanup never removes them.
it_owned = ->(app, token) { ["/Applications", "#{Dir.home}/Applications"].any? { |d| File.exist?("#{d}/#{app}.app") } && !File.exist?("#{ENV.fetch("HOMEBREW_PREFIX", "/opt/homebrew")}/Caskroom/#{token}") }

cask "docker-desktop" unless it_owned.("Docker", "docker-desktop")
