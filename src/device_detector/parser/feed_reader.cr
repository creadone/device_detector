module DeviceDetector::Parser
  struct FeedReader
    extend Preparation
    include Helper

    Parser.section :feed_reader
    @@readers = Array(Reader).from_yaml(Storage.get(SOURCE.path))
    @@overall_pattern : String = @@readers.map(&.regex).join("|")

    def initialize(user_agent : String)
      @user_agent = user_agent
    end

    struct Reader
      include YAML::Serializable

      property regex : String
      property name : String
      property version : String?
    end

    # Returns a snapshot of the embedded rules for inspection.
    def readers : Array(Reader)
      @@readers.dup
    end

    def overall_regex : Regex
      regex(@@overall_pattern)
    end

    # Returns the regular-expression sources used by this parser.
    def self.regex_patterns : Array(String)
      patterns = @@readers.map(&.regex)
      patterns << @@overall_pattern
    end

    def call : Hash(String, String)
      result = empty_result
      return result unless overall_regex =~ @user_agent

      CatalogMatching.versioned_client(@@readers, @user_agent, result)
    end
  end
end
