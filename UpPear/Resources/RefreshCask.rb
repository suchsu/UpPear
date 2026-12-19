# Runs under brew ruby in a disposable Caskroom. Never dispatch install,
# uninstall, flight blocks, or change external links.
require "cask/installer"
require "cask/cask_loader"
require "json"

def check(condition)
  raise "Unsupported Cask layout at #{caller_locations(1, 1).first.lineno}" unless condition
end

def prepare
  args = JSON.parse(ARGV.fetch(0))
  root = Pathname(args.fetch("root")).realpath
  app = Pathname(args.fetch("app")).realpath
  token, tap = args.values_at("token", "tap")
  previous, version = args.values_at("previous", "version")
  check HOMEBREW_PREFIX.realpath.to_s == args.fetch("prefix")
  check root.parent.realpath == HOMEBREW_PREFIX.realpath
  check root.basename.to_s.start_with?(".uppear-")
  check Cask::Installer.instance_method(:refresh_self_update).parameters == [[:req, :installed]]
  # Only this short-lived Ruby process sees the shadow directory.
  Cask::Caskroom.instance_variable_set(:@path, root)
  check Cask::Caskroom.path == root
  directory = root/token
  current = Cask::CaskLoader.load("#{tap}/#{token}")
  check current.caskroom_path == directory && !current.disabled? && !current.pinned?
  check current.token == token && current.tap&.name == tap
  check current.tab.tabfile == directory/".metadata/INSTALL_RECEIPT.json"
  check current.tab.source.values_at("tap", "version") == [tap, previous]
  old_file = current.installed_caskfile
  check old_file&.extname == ".json" && old_file.realpath == old_file
  old = Cask::CaskLoader.load_from_installed_caskfile(old_file, api_fallback: false)
  check old.token == token && old.tap&.name == tap && old.version.to_s == previous
  check old.staged_path == directory/previous
  return "pending" if current.version.to_s == previous
  return "pending" if current.version.to_s != version && ::Version.new(current.version.to_s) < ::Version.new(version)
  check current.version.to_s == version && current.staged_path == directory/version
  check old.artifacts_list(install_only: true) == current.artifacts_list(install_only: true)
  check old.artifacts_list(uninstall_only: true) == current.artifacts_list(uninstall_only: true)
  check JSON.parse(JSON.generate(old.artifacts_list(uninstall_only: true))) == current.tab.uninstall_artifacts
  [old, current].each do |cask|
    check cask.artifacts.one?(Cask::Artifact::App)
    cask.artifacts.each do |artifact|
      case artifact
      when Cask::Artifact::App
        check artifact.target == app && artifact.source == cask.staged_path/app.basename
      when Cask::Artifact::Binary
        # Direct app links need no retargeting when the receipt changes.
        check artifact.target.dirname == HOMEBREW_PREFIX/"bin"
        check artifact.source.to_s.start_with?("#{app}/") && artifact.source.realpath == artifact.source
        check artifact.target.symlink? && artifact.target.realpath == artifact.source && artifact.source.executable?
      when Cask::Artifact::Zap, Cask::Artifact::Uninstall
        next
      else
        raise "Unsupported artifact"
      end
    end
  end
  Cask::Installer.new(current).refresh_self_update(old)
  Cask::Tab.clear_cache
  check current.tab.source.values_at("tap", "version") == [tap, version]
  check current.installed_version.to_s == version && current.installed_caskfile&.file?
  refreshed = Cask::CaskLoader.load_from_installed_caskfile(current.installed_caskfile, api_fallback: false)
  check refreshed.version.to_s == version && refreshed.tap&.name == tap
  check refreshed.artifacts_list(install_only: true) == current.artifacts_list(install_only: true)
  check (current.staged_path/app.basename).realpath == app
  "prepared"
end

puts "UPPEAR:#{prepare}"
