require "./spec_helper"

describe "Embedded catalog ownership" do
  it "keeps returned rule arrays and token lists detached from the parser" do
    parser = DeviceDetector::Parser::Bot.new("example")
    rules = parser.bots
    index = parser.bot_index
    token = index.keys.first
    expected_rules = rules.size
    expected_positions = index[token].dup

    rules.clear
    index[token].clear

    parser.bots.size.should eq(expected_rules)
    parser.bot_index[token].should eq(expected_positions)
  end

  it "keeps nested model arrays detached in every mobile view" do
    parser = DeviceDetector::Parser::Mobile.new("")
    rule = parser.mobiles["Huawei"]
    rule.should be_a(DeviceDetector::Parser::Mobile::MultiModelMobile)
    if rule.is_a?(DeviceDetector::Parser::Mobile::MultiModelMobile)
      rule.models.clear
    end

    separate = parser.mobile_entries.find { |vendor, _rule| vendor == "Huawei" }.try(&.[1])
    separate.should be_a(DeviceDetector::Parser::Mobile::MultiModelMobile)
    if separate.is_a?(DeviceDetector::Parser::Mobile::MultiModelMobile)
      separate.models.should_not be_empty
      separate.models.clear
    end

    fresh = parser.mobiles["Huawei"]
    fresh.as(DeviceDetector::Parser::Mobile::MultiModelMobile).models.should_not be_empty
  end
end
