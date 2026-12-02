require "./spec_helper"
require "fiber/execution_context"
require "wait_group"

describe "Helper" do
  it "should detect capture group" do
    DeviceDetector::Helper.capture_groups?("$1").should be_true
  end

  it "should fill capture groups" do
    user_agent = "Browser/123.45"
    DeviceDetector::Helper.fill_groups("version $1", "Browser/(\\d+\\.\\d+)", user_agent).should eq("version 123.45")
  end

  it "shares prepared expressions between the helper and included parser methods" do
    pattern = "SharedBrowser/(\\d+)"
    DeviceDetector::Helper.prepare_regexes([pattern])
    context = Fiber::ExecutionContext::Parallel.new("shared-regex-spec", 2)
    compiled = Channel(Regex).new(1)

    context.spawn do
      compiled.send(DeviceDetector::Parser::Browser.new("").regex(pattern))
    end

    compiled.receive.same?(DeviceDetector::Helper.regex(pattern)).should be_true
    DeviceDetector::Helper.regex(pattern, DeviceDetector::Setting::REGEX_OPTS)
      .same?(DeviceDetector::Helper.regex(pattern)).should be_true
  end

  it "keeps explicit regex options distinct and reuses their prepared entry" do
    pattern = "SharedOptions/(\\d+)"
    options = Regex::Options::None
    DeviceDetector::Helper.prepare_regexes([pattern], options)

    explicit = DeviceDetector::Helper.regex(pattern, options)
    explicit.matches?("sharedoptions/42").should be_false
    DeviceDetector::Helper.regex(pattern).matches?("sharedoptions/42").should be_true
    DeviceDetector::Parser::Browser.new("").regex(pattern, options).same?(explicit).should be_true
  end

  it "keeps the previous snapshot when preparation fails and allows retry" do
    committed = "ExistingSnapshot/(\\d+)"
    pending = "NextSnapshot/(\\d+)"
    DeviceDetector::Helper.prepare_regexes([committed])
    prepared = DeviceDetector::Helper.regex(committed)
    fallback = DeviceDetector::Helper.regex(pending)

    expect_raises(ArgumentError) do
      DeviceDetector::Helper.prepare_regexes([pending, "["])
    end

    DeviceDetector::Helper.regex(committed).same?(prepared).should be_true
    DeviceDetector::Helper.regex(pending).same?(fallback).should be_true

    DeviceDetector::Helper.prepare_regexes([pending])
    DeviceDetector::Helper.regex(pending).same?(fallback).should be_false
  end

  it "matches prepared regular expressions across parallel workers" do
    pattern = "PreparedBrowser/(\\d+\\.\\d+)"
    DeviceDetector::Helper.prepare_regexes([pattern])
    context = Fiber::ExecutionContext::Parallel.new("prepared-regex-spec", 4)
    workers = WaitGroup.new(100)
    failures = Atomic(Int32).new(0)

    100.times do
      context.spawn do
        100.times do
          matched = DeviceDetector::Helper.regex(pattern).match("PreparedBrowser/123.45")
          failures.add(1, :relaxed) unless matched.try(&.[1]?) == "123.45"
        end
      ensure
        workers.done
      end
    end

    workers.wait
    failures.get(:relaxed).should eq(0)
  end

  it "uses thread-safe fallback caches for unprepared regular expressions" do
    context = Fiber::ExecutionContext::Parallel.new("fallback-regex-spec", 4)
    workers = WaitGroup.new(100)
    failures = Atomic(Int32).new(0)

    100.times do |worker|
      context.spawn do
        100.times do |iteration|
          suffix = (worker + iteration) % 17
          pattern = "Fallback#{suffix}/(\\d+)"
          failures.add(1, :relaxed) unless DeviceDetector::Helper.regex(pattern) =~ "Fallback#{suffix}/42"
        end
      ensure
        workers.done
      end
    end

    workers.wait
    failures.get(:relaxed).should eq(0)
  end
end
