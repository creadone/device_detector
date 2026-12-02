require "set"
require "yaml"
require "../src/device_detector/rule_catalog"

module DeviceDetector
  # Builds deterministic token indexes from the order of the catalog rules.
  module RuleIndexes
    private MAX_TOKEN_RULES = 250
    private IGNORED_TOKENS  = Set{
      "mozilla", "applewebkit", "khtml", "like", "gecko", "version", "mobile",
      "safari", "build", "compatible", "windows", "linux",
    }

    private struct IndexedRule
      include YAML::Serializable

      getter regex : String
    end

    def self.generate(directory : String) : Hash(String, String)
      indexes = {} of String => String
      RuleCatalog::SOURCES.each_value do |source|
        next unless index_kind = source.index_kind

        contents = File.read(File.join(directory, source.path))
        index = {} of String => Array(Int32)
        case index_kind
        in .sequence?
          Array(IndexedRule).from_yaml(contents).each_with_index do |rule, position|
            add_rule(index, rule.regex, position)
          end
        in .grouped?
          YAML.parse(contents).as_h.each_with_index do |(_vendor, rule), position|
            if pattern = rule["regex"]?.try(&.as_s?)
              add_rule(index, pattern, position)
            end
          end
        end
        indexes[source.index_path] = to_yaml(index)
      end
      indexes
    end

    private def self.add_rule(index : Hash(String, Array(Int32)), pattern : String, position : Int32) : Nil
      tokens = Set(String).new
      pattern.scan(RuleCatalog::TOKEN_REGEX) do |match|
        token = match[0].downcase
        next if IGNORED_TOKENS.includes?(token)

        tokens << token
      end
      tokens.each { |token| (index[token] ||= [] of Int32) << position }
    end

    private def self.to_yaml(index : Hash(String, Array(Int32))) : String
      String.build do |io|
        index.keys.sort!.each do |token|
          positions = index[token]
          next if positions.size > MAX_TOKEN_RULES

          io << token << ":\n"
          positions.each { |position| io << "  - " << position << '\n' }
        end
      end
    end
  end
end
