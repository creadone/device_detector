module DeviceDetector::Parser
  struct Television
    extend Preparation
    include Helper

    Parser.section :tv
    @@tvs = Hash(String, SingleModelTV | MultiModelTV).from_yaml(Storage.get(SOURCE.path))
    @@overall_pattern : String = @@tvs.values.map(&.regex).join("|")

    TV_HINTS = /TV|HbbTV|SmartTV|NetCast|Web0S|Tizen|BRAVIA|AFT|Roku|CrKey|AppleTV|GoogleTV|Aquos|Viera|DTV/i

    def initialize(user_agent : String)
      @user_agent = user_agent
    end

    struct SingleModelTV
      include YAML::Serializable

      property regex : String
      property model : String
    end

    struct MultiModelTV
      include YAML::Serializable

      property regex : String
      property models : Array(SingleModelTV)
    end

    # Returns a snapshot of the embedded rules for inspection.
    def tvs : Hash(String, SingleModelTV | MultiModelTV)
      @@tvs.transform_values { |rule| CatalogMatching.copy_device_rule(rule, MultiModelTV) }
    end

    def overall_regex : Regex
      regex(@@overall_pattern)
    end

    # Returns the regular-expression sources used by this parser.
    def self.regex_patterns : Array(String)
      patterns = [@@overall_pattern]
      @@tvs.each_value { |rule| CatalogMatching.append_device_patterns(patterns, rule, MultiModelTV) }
      patterns
    end

    def call : Hash(String, String)
      result = empty_result
      return result unless TV_HINTS =~ @user_agent
      return result unless overall_regex =~ @user_agent

      CatalogMatching.vendor_model(@@tvs.to_a.reverse_each, MultiModelTV, @user_agent, result)
    end
  end
end
