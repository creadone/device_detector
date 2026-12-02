module DeviceDetector::Parser
  struct MobileApp
    extend Preparation
    include Helper

    Parser.section :mobile_app
    @@mobile_apps = Array(MobileApp).from_yaml(Storage.get(SOURCE.path))
    @@overall_pattern : String = @@mobile_apps.map(&.regex).join("|")

    MOBILE_APP_HINTS = /Mobile|Mobi|Android|iPhone|iPad|iPod|Windows Phone|CFNetwork|Darwin|FBAN|FBAV|WhatsApp|Instagram|Telegram|Twitter|Line\//i

    def initialize(user_agent : String)
      @user_agent = user_agent
    end

    struct MobileApp
      include YAML::Serializable

      property regex : String
      property name : String
      property version : String?
    end

    # Returns a snapshot of the embedded rules for inspection.
    def mobile_apps : Array(MobileApp)
      @@mobile_apps.dup
    end

    def overall_regex : Regex
      regex(@@overall_pattern)
    end

    # Returns the regular-expression sources used by this parser.
    def self.regex_patterns : Array(String)
      patterns = @@mobile_apps.map(&.regex)
      patterns << @@overall_pattern
    end

    def call : Hash(String, String)
      result = empty_result
      return result unless (MOBILE_APP_HINTS =~ @user_agent) && (overall_regex =~ @user_agent)

      CatalogMatching.versioned_client(@@mobile_apps, @user_agent, result, expand_name: true)
    end
  end
end
