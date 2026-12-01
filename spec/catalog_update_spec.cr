require "./spec_helper"
require "../script/regex_catalog_update"

private def with_catalog_fixture(&)
  directory = File.tempname("device-detector-spec-", nil)
  Dir.mkdir(directory)
  destination = File.join(directory, "regexes")
  archive = File.join(directory, "fixture.zip")
  Dir.mkdir(destination)
  File.write(File.join(destination, "previous.yml"), "previous snapshot")
  begin
    yield archive, destination
  ensure
    FileUtils.rm_rf(directory)
  end
end

describe DeviceDetector::RegexCatalogUpdate do
  it "rejects an incomplete archive and preserves the previous snapshot" do
    with_catalog_fixture do |archive, destination|
      Compress::Zip::Writer.open(archive) do |zip|
        zip.add("snapshot/regexes/bots.yml", "[]")
      end

      expect_raises(Exception, "Missing catalog: client/browsers.yml") do
        DeviceDetector::RegexCatalogUpdate.install(archive, destination)
      end
      File.read(File.join(destination, "previous.yml")).should eq("previous snapshot")
      Dir.children(File.dirname(destination)).sort!.should eq(["fixture.zip", "regexes"])
    end
  end

  it "publishes a complete snapshot and rebuilds indexes from those same files" do
    with_catalog_fixture do |archive, destination|
      committed = File.expand_path("../src/device_detector/regexes", __DIR__)
      Compress::Zip::Writer.open(archive) do |zip|
        DeviceDetector::RuleCatalog::SOURCES.each_value do |source|
          zip.add("snapshot/regexes/#{source.path}", File.read(File.join(committed, source.path)))
        end
      end

      DeviceDetector::RegexCatalogUpdate.install(archive, destination)
      File.exists?(File.join(destination, "previous.yml")).should be_false

      DeviceDetector::RuleIndexes.generate(destination).each do |path, contents|
        File.read(File.join(destination, path)).should eq(contents)
        File.read(File.join(committed, path)).should eq(contents)
      end
    end
  end
end
