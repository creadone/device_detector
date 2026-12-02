require "./spec_helper"

private alias EmbeddedStorage = DeviceDetector::Storage

describe EmbeddedStorage do
  it "resolves catalog and legacy paths to the same embedded bytes" do
    {
      "client/browsers.yml"   => "browsers.yml",
      "device/mobiles.yml"    => "mobiles.yml",
      "client/hints/apps.yml" => "hints/apps.yml",
    }.each do |canonical, legacy|
      EmbeddedStorage.get(" /#{canonical} ").should eq(EmbeddedStorage.get(legacy))
      EmbeddedStorage.find_file(legacy).try(&.path).should eq("/#{legacy}")
    end

    paths = EmbeddedStorage.files.map(&.path)
    paths.should contain("/client/browsers.yml")
    paths.should contain("/browsers.yml")
  end

  it "gives each reader its own cursor" do
    expected = EmbeddedStorage.get("bots.yml")
    first = EmbeddedStorage.find_file("bots.yml") || raise "missing embedded bots.yml"
    second = EmbeddedStorage.get?("/bots.yml") || raise "missing embedded bots.yml"

    first.read_byte.should eq(expected.byte_at(0))
    second.gets_to_end.should eq(expected)
    first.gets_to_end.should eq(expected.byte_slice(1))
  end

  it "preserves the missing-file behavior of each lookup" do
    EmbeddedStorage.find_file("missing.yml").should be_nil
    EmbeddedStorage.get?("missing.yml").should be_nil
    expect_raises(Exception, "Embedded regex file not found: missing.yml") do
      EmbeddedStorage.get("missing.yml")
    end
  end
end
