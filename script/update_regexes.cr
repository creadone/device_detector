require "http/client"
require "./regex_catalog_update"

REMOTE_REPO_URL = "https://codeload.github.com/matomo-org/device-detector/zip/refs/heads/master"
REGEXES_DIR     = File.expand_path("../src/device_detector/regexes", __DIR__)

case ARGV
when ["--check"]
  generated = DeviceDetector::RuleIndexes.generate(REGEXES_DIR)
  mismatched = generated.keys.reject do |path|
    committed = File.join(REGEXES_DIR, path)
    File.file?(committed) && File.read(committed) == generated[path]
  end
  actual = Dir.glob(File.join(REGEXES_DIR, "index", "*.yml")).map do |path|
    Path[path].relative_to(REGEXES_DIR).to_s
  end
  mismatched.concat(actual - generated.keys)
  abort "Token indexes differ from their catalogs: #{mismatched.sort.join(", ")}" unless mismatched.empty?
  puts "Token indexes match their catalogs"
when [] of String
  File.tempfile("matomo-device-detector-", ".zip") do |archive|
    HTTP::Client.get(REMOTE_REPO_URL) do |response|
      unless response.success?
        raise "Could not download regexes archive: HTTP #{response.status_code} #{response.status_message}"
      end

      IO.copy(response.body_io, archive)
      archive.flush
    end
    DeviceDetector::RegexCatalogUpdate.install(archive.path, REGEXES_DIR)
  ensure
    archive.close
    File.delete?(archive.path)
  end
  puts "Updated"
  puts "Don't forget run `crystal spec`"
else
  abort "Usage: crystal run script/update_regexes.cr -- [--check]"
end
