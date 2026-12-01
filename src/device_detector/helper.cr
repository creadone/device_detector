require "set"
require "./regex_cache"
require "./rule_catalog"

module DeviceDetector
  module Helper
    extend self

    CAPTURE_GROUP_REGEX = /(\$\d)/
    TOKEN_REGEX         = Regex.new(RuleCatalog::TOKEN_REGEX.source, Regex::Options::IGNORE_CASE)
    HUMAN_BROWSER_HINTS = /Mozilla|AppleWebKit|Chrome|Safari|Firefox|Edge|Edg|MSIE|Trident/i
    DESKTOP_HINTS       = /Windows NT|Macintosh|X11|CrOS/i

    def prepare_regexes(patterns : Enumerable(String), options : Regex::Options = RegexCache::DEFAULT_OPTIONS) : Nil
      RegexCache.prepare(patterns, options)
    end

    def regex(pattern : String, options : Regex::Options = RegexCache::DEFAULT_OPTIONS) : Regex
      RegexCache.fetch(pattern, options)
    end

    def human_browser?(user_agent : String)
      !!(HUMAN_BROWSER_HINTS =~ user_agent)
    end

    def desktop?(user_agent : String)
      !!(DESKTOP_HINTS =~ user_agent)
    end

    def token_candidates(index : Hash(String, Array(Int32)), user_agent : String, reverse = false)
      candidates = [] of Int32
      seen = Set(Int32).new

      user_agent.downcase.scan(TOKEN_REGEX) do |match|
        token = match[0]
        next unless indexes = index[token]?

        indexes.each do |rule_index|
          next if seen.includes?(rule_index)

          seen << rule_index
          candidates << rule_index
        end
      end

      candidates.sort!
      candidates.reverse! if reverse
      candidates
    end

    # Detect capture group
    def capture_groups?(str : String)
      !(CAPTURE_GROUP_REGEX =~ str).nil?
    end

    def expand_captures(value : String, pattern : String, user_agent : String) : String
      capture_groups?(value) ? fill_groups(value, pattern, user_agent) : value
    end

    # Fill capture groups
    def fill_groups(str : String, regex : String, user_agent : String)
      keys = str.scan(CAPTURE_GROUP_REGEX)
      values = user_agent.match(self.regex(regex))
      new_str = str

      keys.each do |key|
        place = key[1]
        index = place.delete("$").to_i
        filler = values.try(&.[index]?.to_s) || ""
        new_str = new_str.gsub(place, filler)
      end

      new_str
    end
  end
end
