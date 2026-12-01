module DeviceDetector::Parser
  struct PIM
    extend Preparation
    include Helper

    Parser.section :pim
    @@pims = Array(PIM).from_yaml(Storage.get(SOURCE.path))
    @@overall_pattern : String = @@pims.map(&.regex).join("|")

    def initialize(user_agent : String)
      @user_agent = user_agent
    end

    struct PIM
      include YAML::Serializable

      property regex : String
      property name : String
      property version : String?
    end

    # Returns a snapshot of the embedded rules for inspection.
    def pims : Array(PIM)
      @@pims.dup
    end

    def overall_regex : Regex
      regex(@@overall_pattern)
    end

    # Returns the regular-expression sources used by this parser.
    def self.regex_patterns : Array(String)
      patterns = @@pims.map(&.regex)
      patterns << @@overall_pattern
    end

    def call : Hash(String, String)
      result = empty_result
      return result unless overall_regex =~ @user_agent

      CatalogMatching.versioned_client(@@pims, @user_agent, result)
    end
  end
end
