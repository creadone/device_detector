require "./spec_helper"

private struct CustomParser
  def initialize(@user_agent : String)
  end

  def kind : String
    "custom"
  end

  def call : Hash(String, String)
    {"user_agent" => @user_agent}
  end
end

describe "Detector" do
  it "should return expected response class" do
    user_agent = "Mozilla/5.0 (Windows NT 6.4; WOW64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/36.0.1985.143 Safari/537.36 Edge/12.0"
    d = DeviceDetector::Detector.new user_agent
    d.call.should be_a(DeviceDetector::Response)
  end

  it "runs the declared modes in stable order" do
    detector = DeviceDetector::Detector.new("")
    full_sections = {
      "bot"                   => ["name"],
      "browser"               => ["name", "version"],
      "browser_engine"        => ["name"],
      "camera"                => ["vendor", "model", "device"],
      "car_browser"           => ["vendor", "device", "model"],
      "console"               => ["vendor", "model"],
      "feed_reader"           => ["name", "version"],
      "library"               => ["name", "version"],
      "mediaplayer"           => ["name", "version"],
      "mobile_app"            => ["name", "version"],
      "mobile"                => ["device", "vendor", "type"],
      "os"                    => ["name", "version"],
      "pim"                   => ["name", "version"],
      "portable_media_player" => ["vendor", "model"],
      "tv"                    => ["model", "vendor"],
      "vendorfragment"        => ["vendor"],
    }

    sections = detector.full.raw
    sections.map(&.keys.first).should eq(full_sections.keys)
    {{ DeviceDetector::Response::ENTITIES.keys.map(&.stringify) }}.should eq(full_sections.keys)
    sections.each do |section|
      section.each { |kind, fields| fields.keys.should eq(full_sections[kind]) }
    end
    detector.call.raw.should eq(detector.full.raw)
    detector.lite.raw.map(&.keys.first).should eq(["bot", "mobile"])
  end

  it "keeps custom parser stacks independent of the built-in registry" do
    detector = DeviceDetector::Detector.new("example")
    detector.parse({CustomParser, DeviceDetector::Parser::Bot}).raw.should eq([
      {"custom" => {"user_agent" => "example"}},
      {"bot" => {"name" => ""}},
    ])
  end
end
