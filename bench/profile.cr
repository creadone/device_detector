require "../src/device_detector"
require "json"

# Release-only, single-worker diagnostic harness. See bench/PERFORMANCE.md.
# Timing builds and regex-counter builds must be run separately.
module DeviceDetectorProfile
  COUNTERS = {{ flag?(:profile_regex) }}

  class_property checksum = 0_u64
  class_property regex_calls = 0_u64
  # Counts returned MatchData structs, not heap objects; their ovectors allocate.
  class_property match_results = 0_u64
  class_property capture_bytes = 0_u64
  class_property token_scans = 0_u64
  class_property group_fills = 0_u64

  def self.reset : Nil
    self.regex_calls = 0_u64
    self.match_results = 0_u64
    self.capture_bytes = 0_u64
    self.token_scans = 0_u64
    self.group_fills = 0_u64
  end

  def self.measure(label : String, agents : Array(String), repeats : Int32, & : String -> Int32) : Nil
    GC.collect
    reset
    before_gc = GC.prof_stats.gc_no
    before_bytes = GC.stats.total_bytes
    started = Time.instant
    checksum = 0_u64
    repeats.times do
      agents.each { |agent| checksum &+= yield(agent).to_u64! }
    end
    elapsed = started.elapsed.total_seconds
    bytes = GC.stats.total_bytes - before_bytes
    collections = GC.prof_stats.gc_no - before_gc
    self.checksum &+= checksum
    count = agents.size.to_i64 * repeats
    printf "%s,%d,%.3f,%.1f,%d,%.2f,%.2f,%.1f,%.2f,%.2f\n",
      label, count, elapsed * 1e6 / count, bytes.to_f64 / count, collections,
      regex_calls.to_f64 / count, match_results.to_f64 / count,
      capture_bytes.to_f64 / count, token_scans.to_f64 / count, group_fills.to_f64 / count
  end
end

{% if flag?(:profile_regex) %}
  # Internal PCRE2 hooks deliberately exist only in the diagnostic binary.
  # These counters are single-threaded and are not a production profiler API.
  module Regex::PCRE2
    private def match_impl(str, byte_index, options)
      DeviceDetectorProfile.regex_calls &+= 1
      result = previous_def
      if result
        DeviceDetectorProfile.match_results &+= 1
        DeviceDetectorProfile.capture_bytes &+= ((capture_count_impl + 1) * 16).to_u64
      end
      result
    end

    private def matches_impl(str, byte_index, options)
      DeviceDetectorProfile.regex_calls &+= 1
      previous_def
    end
  end

  module DeviceDetector::Helper
    def token_candidates(index : Hash(String, Array(Int32)), user_agent : String, reverse = false)
      DeviceDetectorProfile.token_scans &+= 1
      previous_def
    end

    def fill_groups(str : String, regex : String, user_agent : String)
      DeviceDetectorProfile.group_fills &+= 1
      previous_def
    end
  end
{% end %}

input = ENV["DD_PROFILE_INPUT"]? || "#{__DIR__}/profile_agents.txt"
agents = File.read_lines(input)
abort "Input must contain at least one User-Agent" if agents.empty?
count = ENV.fetch("DD_PROFILE_COUNT", "10000").to_i
abort "DD_PROFILE_COUNT must be positive" unless count > 0
repeats = Math.max(1, (count + agents.size - 1) // agents.size)
mode = ENV.fetch("DD_PROFILE_MODE", "matrix")

puts "# crystal=#{Crystal::VERSION} input=#{input} agents=#{agents.size} mode=#{mode} counters=#{DeviceDetectorProfile::COUNTERS}"
puts "label,calls,us_per_call,gc_bytes_per_call,gc_collections,regex_calls,match_results,capture_vector_bytes,token_scans,group_fills"

if mode == "cold"
  DeviceDetectorProfile.measure("first/full", agents, 1) { |user_agent| DeviceDetector::Detector.new(user_agent).call.raw.size }
  DeviceDetectorProfile.measure("warm/full", agents, repeats) { |user_agent| DeviceDetector::Detector.new(user_agent).call.raw.size }
  exit
end

if ENV.fetch("DD_PROFILE_PREPARE", "1") == "1"
  DeviceDetectorProfile.measure("prepare", [""], 1) do |_ua|
    DeviceDetector.prepare
    0
  end
end
# Warm lazy state and caches outside every measured region, even without prepare.
agents.each { |user_agent| DeviceDetector::Detector.new(user_agent).call }

case mode
when "registry"
  {% for parser_type in [DeviceDetector::Parser::Bot, DeviceDetector::Parser::Browser, DeviceDetector::Parser::Mobile, DeviceDetector::Parser::OS, DeviceDetector::Parser::MobileApp] %}
    pattern = {{ parser_type }}.regex_patterns.first
    prepared_regex = DeviceDetector::Helper.regex(pattern)
    parser_regex = {{ parser_type }}.new("").regex(pattern)
    puts "# {{ parser_type }} shares_prepared_regex=#{prepared_regex.same?(parser_regex)}"
  {% end %}
when "sample"
  puts "# ready pid=#{Process.pid}"
  STDOUT.flush
  started = Time.instant
  duration = ENV.fetch("DD_PROFILE_SECONDS", "15").to_i
  while started.elapsed.total_seconds < duration
    agents.each do |user_agent|
      DeviceDetectorProfile.checksum &+= DeviceDetector::Detector.new(user_agent).call.raw.size.to_u64
    end
  end
when "dump"
  agents.each { |user_agent| puts DeviceDetector::Detector.new(user_agent).call.raw.to_json }
when "micro"
  micro_agent = agents.find(&.includes?("Chrome/")) || agents.first
  hint = DeviceDetector::Helper::HUMAN_BROWSER_HINTS
  DeviceDetectorProfile.measure("hint/=~", [micro_agent], count) { |value| (hint =~ value) ? 1 : 0 }
  DeviceDetectorProfile.measure("hint/matches?", [micro_agent], count) { |value| hint.matches?(value) ? 1 : 0 }
  target = {"name" => ""}
  DeviceDetectorProfile.measure("hash/merge!", [micro_agent], count) { |value| target.merge!({"name" => value}).size }
  DeviceDetectorProfile.measure("hash/[]=", [micro_agent], count) do |value|
    target["name"] = value
    target.size
  end
  DeviceDetectorProfile.measure("token_candidates/os", [micro_agent], count) do |value|
    DeviceDetector::Helper.token_candidates(DeviceDetector::Parser::OS.new(value).os_index, value).size
  end
  DeviceDetector::Helper.fill_groups("version $1", "Browser/(\\d+\\.\\d+)", "Browser/123.45")
  DeviceDetectorProfile.measure("fill_groups", ["Browser/123.45"], count) do |value|
    DeviceDetector::Helper.fill_groups("version $1", "Browser/(\\d+\\.\\d+)", value).bytesize
  end
  response = DeviceDetector::Detector.new(micro_agent).call
  DeviceDetectorProfile.measure("response/browser", [micro_agent], count) { |_value| response.browser.version.try(&.bytesize) || 0 }
  browser = response.browser
  DeviceDetectorProfile.measure("response/cached-browser", [micro_agent], count) { |_value| browser.version.try(&.bytesize) || 0 }
  DeviceDetectorProfile.measure("response/raw", [micro_agent], count) { |_value| response.raw.size }
  DeviceDetectorProfile.measure("detector/empty-stack", [micro_agent], count) do |value|
    DeviceDetector::Detector.new(value).parse([] of DeviceDetector::Setting::ParserClass).raw.size
  end
  app_parser = DeviceDetector::Parser::MobileApp.new(micro_agent)
  overall = app_parser.overall_regex
  puts "# mobile_app_overall_pattern_bytes=#{overall.source.bytesize}"
  DeviceDetectorProfile.measure("cache/mobile-app-overall", [micro_agent], count) { |_value| app_parser.overall_regex.source.bytesize }
  DeviceDetectorProfile.measure("cache/held-regex", [micro_agent], count) { |_value| overall.source.bytesize }
  DeviceDetectorProfile.measure("match/mobile-app-overall", [micro_agent], count) { |value| overall.matches?(value) ? 1 : 0 }
  tvs = DeviceDetector::Parser::Television.new(micro_agent).tvs
  DeviceDetectorProfile.measure("tv/reverse-copy", [micro_agent], count) { |_value| tvs.to_a.reverse.to_h.size }
  entries = tvs.to_a
  DeviceDetectorProfile.measure("tv/reverse-each", [micro_agent], count) do |_value|
    size = 0
    entries.reverse_each { |_entry| size += 1 }
    size
  end
when "full"
  3.times do |run|
    DeviceDetectorProfile.measure("full/#{run + 1}", agents, repeats) { |user_agent| DeviceDetector::Detector.new(user_agent).call.raw.size }
    DeviceDetectorProfile.measure("lite/#{run + 1}", agents, repeats) { |user_agent| DeviceDetector::Detector.new(user_agent).lite.raw.size }
  end
when "matrix"
  3.times do |run|
    DeviceDetectorProfile.measure("full/#{run + 1}", agents, repeats) { |user_agent| DeviceDetector::Detector.new(user_agent).call.raw.size }
    DeviceDetectorProfile.measure("lite/#{run + 1}", agents, repeats) { |user_agent| DeviceDetector::Detector.new(user_agent).lite.raw.size }
  end
  DeviceDetector::Setting::FULL.each do |parser|
    DeviceDetectorProfile.measure("parser/#{parser}", agents, repeats) { |user_agent| parser.new(user_agent).call.size }
  end
  agents.each_with_index do |user_agent, index|
    break if index >= 100
    DeviceDetectorProfile.measure("user_agent/#{index + 1}", [user_agent], Math.min(count, 1000)) do |value|
      DeviceDetector::Detector.new(value).call.raw.size
    end
  end
else
  abort "Unknown DD_PROFILE_MODE: #{mode}"
end

puts "# checksum=#{DeviceDetectorProfile.checksum}"
