module DeviceDetector::Parser
  struct Bot
    extend Preparation
    include Helper

    Parser.section :bot
    @@bots = Array(Bot).from_yaml(Storage.get(SOURCE.path))
    @@bot_index = Hash(String, Array(Int32)).from_yaml(Storage.get(SOURCE.index_path))

    BOT_HINTS   = /bot|crawl|spider|archiver|checker|monitor|fetcher|indexer|scanner|scraper|search|validator/i
    COMMON_BOTS = {
      "Googlebot"   => "Googlebot",
      "Bingbot"     => "BingBot",
      "bingbot"     => "BingBot",
      "DuckDuckBot" => "DuckDuckBot",
      "AhrefsBot"   => "aHrefs Bot",
      "SemrushBot"  => "SemrushBot",
      "MJ12bot"     => "MJ12 Bot",
      "DotBot"      => "DotBot",
    }

    def initialize(user_agent : String)
      @user_agent = user_agent
    end

    struct Bot
      include YAML::Serializable

      property regex : String
      property name : String
      property category : String?
    end

    # Returns a snapshot of the embedded rules for inspection.
    def bots : Array(Bot)
      @@bots.dup
    end

    # Returns the regular-expression sources used by this parser.
    def self.regex_patterns : Array(String)
      @@bots.map(&.regex)
    end

    # Returns a snapshot of the embedded rules for inspection.
    def bot_index : Hash(String, Array(Int32))
      @@bot_index.clone
    end

    def detect_bot(bot, detected_bot)
      return false unless regex(bot.regex) =~ @user_agent

      detected_bot.merge!({"name" => bot.name})
      true
    end

    def call
      detected_bot = empty_result
      return detected_bot if human_browser?(@user_agent) && !(BOT_HINTS =~ @user_agent)

      COMMON_BOTS.each do |token, name|
        if @user_agent.includes?(token)
          detected_bot["name"] = name
          return detected_bot
        end
      end

      CatalogMatching.indexed(@@bots, @@bot_index, @user_agent, detected_bot) do |bot, result|
        detect_bot(bot, result)
      end
    end
  end
end
