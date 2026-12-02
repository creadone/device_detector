require "./spec_helper"

private alias CatalogMatching = DeviceDetector::Parser::CatalogMatching

describe CatalogMatching do
  it "prefers an earlier qualifying rule even if it has no index token" do
    index = {"shared" => [1]}
    rules = ["first", "indexed", "last"]

    CatalogMatching.indexed(rules, index, "shared", {"name" => ""}) do |rule, result|
      result["name"] = rule
      true
    end.should eq({"name" => "first"})

    CatalogMatching.indexed(rules, index, "shared", {"name" => ""}, reverse: true) do |rule, result|
      result["name"] = rule
      true
    end.should eq({"name" => "last"})
  end

  it "keeps partial fields when the fallback has no decisive result" do
    index = {"shared" => [1]}
    rules = ["first", "indexed", "last"]

    CatalogMatching.indexed(rules, index, "shared", {"name" => ""}, reverse: true) do |rule, result|
      result["name"] = rule
      false
    end.should eq({"name" => "first"})
  end

  it "falls back when token indexes are absent or point past the catalog" do
    rules = ["first", "last"]
    [{"shared" => [42]}, {} of String => Array(Int32)].each do |index|
      CatalogMatching.indexed(rules, index, "shared", {"name" => ""}) do |rule, result|
        result["name"] = rule
        true
      end.should eq({"name" => "first"})
    end
  end
end
