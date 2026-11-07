# azure.Brewfile — Azure CLI, Developer CLI, AKS auth.

# Skip an app IT installed outside brew (it exists, but brew has no Caskroom
# entry for it). Apps brew manages stay listed, so cleanup never removes them.
it_owned = ->(app, token) { ["/Applications", "#{Dir.home}/Applications"].any? { |d| File.exist?("#{d}/#{app}.app") } && !File.exist?("#{ENV.fetch("HOMEBREW_PREFIX", "/opt/homebrew")}/Caskroom/#{token}") }

tap "azure/kubelogin"

cask "azure-cli"                  # moved from formula to cask upstream
brew "azure-dev"                  # azd
brew "azure/kubelogin/kubelogin"  # AKS Entra ID auth (core `kubelogin` is a different, OIDC tool)
brew "azcopy"                     # bulk Blob/ADLS copy
cask "microsoft-azure-storage-explorer" unless it_owned.("Microsoft Azure Storage Explorer", "microsoft-azure-storage-explorer")
