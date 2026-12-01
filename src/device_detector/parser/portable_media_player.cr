module DeviceDetector::Parser
  struct PortableMediaPlayer
    extend Preparation
    include Helper

    Parser.section :portable_media_player
    @@media_players = Hash(String, SingleModelPlayer | MultiModelPlayer).from_yaml(Storage.get(SOURCE.path))
    @@overall_pattern : String = @@media_players.values.map(&.regex).join("|")

    def initialize(user_agent : String)
      @user_agent = user_agent
    end

    struct SingleModelPlayer
      include YAML::Serializable

      property regex : String
      property device : String?
      property model : String
    end

    struct MultiModelPlayer
      include YAML::Serializable

      property regex : String
      property device : String
      property models : Array(SingleModelPlayer)
    end

    # Returns a snapshot of the embedded rules for inspection.
    def media_players : Hash(String, SingleModelPlayer | MultiModelPlayer)
      @@media_players.transform_values { |rule| CatalogMatching.copy_device_rule(rule, MultiModelPlayer) }
    end

    def overall_regex : Regex
      regex(@@overall_pattern)
    end

    # Returns the regular-expression sources used by this parser.
    def self.regex_patterns : Array(String)
      patterns = [@@overall_pattern]
      @@media_players.each_value { |rule| CatalogMatching.append_device_patterns(patterns, rule, MultiModelPlayer) }
      patterns
    end

    def call : Hash(String, String)
      result = empty_result
      return result unless overall_regex =~ @user_agent

      CatalogMatching.vendor_model(@@media_players, MultiModelPlayer, @user_agent, result)
    end
  end
end
