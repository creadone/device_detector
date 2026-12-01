module DeviceDetector::Parser
  struct Console
    extend Preparation
    include Helper

    Parser.section :console
    @@consoles = Hash(String, MultiModelConsole | SingleModelConsole).from_yaml(Storage.get(SOURCE.path))
    @@overall_pattern : String = @@consoles.values.map(&.regex).join("|")

    def initialize(user_agent : String)
      @user_agent = user_agent
    end

    struct SingleModelConsole
      include YAML::Serializable

      property regex : String
      property device : String?
      property model : String
    end

    struct MultiModelConsole
      include YAML::Serializable

      property regex : String
      property device : String
      property models : Array(SingleModelConsole)
    end

    # Returns a snapshot of the embedded rules for inspection.
    def consoles : Hash(String, MultiModelConsole | SingleModelConsole)
      @@consoles.transform_values { |rule| CatalogMatching.copy_device_rule(rule, MultiModelConsole) }
    end

    def overall_regex : Regex
      regex(@@overall_pattern)
    end

    # Returns the regular-expression sources used by this parser.
    def self.regex_patterns : Array(String)
      patterns = [@@overall_pattern]
      @@consoles.each_value { |rule| CatalogMatching.append_device_patterns(patterns, rule, MultiModelConsole) }
      patterns
    end

    def call : Hash(String, String)
      result = empty_result
      return result unless overall_regex =~ @user_agent

      CatalogMatching.vendor_model(@@consoles, MultiModelConsole, @user_agent, result)
    end
  end
end
