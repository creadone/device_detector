module DeviceDetector::Parser
  struct Library
    extend Preparation
    include Helper

    Parser.section :library
    @@libraries = Array(Library).from_yaml(Storage.get(SOURCE.path))

    LIBRARY_HINTS = /curl|libcurl|wget|python|java|okhttp|httpclient|http.rb|Go-http-client|axios|node|ruby|perl|php|postman/i

    def initialize(user_agent : String)
      @user_agent = user_agent
    end

    struct Library
      include YAML::Serializable

      property regex : String
      property name : String
      property version : String?
    end

    # Returns a snapshot of the embedded rules for inspection.
    def libraries : Array(Library)
      @@libraries.dup
    end

    # Returns the regular-expression sources used by this parser.
    def self.regex_patterns : Array(String)
      @@libraries.map(&.regex)
    end

    def call : Hash(String, String)
      result = empty_result
      if human_browser?(@user_agent) && !(LIBRARY_HINTS =~ @user_agent)
        return result
      end

      CatalogMatching.versioned_client(@@libraries, @user_agent, result)
    end
  end
end
