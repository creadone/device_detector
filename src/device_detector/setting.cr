require "./parser"

module DeviceDetector
  module Setting
    # Full parser set
    FULL = [
      Parser::Bot,
      Parser::Browser,
      Parser::BrowserEngine,
      Parser::Camera,
      Parser::CarBrowser,
      Parser::Console,
      Parser::FeedReader,
      Parser::Library,
      Parser::Mediaplayer,
      Parser::MobileApp,
      Parser::Mobile,
      Parser::OS,
      Parser::PIM,
      Parser::PortableMediaPlayer,
      Parser::Television,
      Parser::VendorFragment,
    ]

    {% begin %}
      # Built-in parser classes accepted by `DeviceDetector.prepare`.
      alias ParserClass = {{ FULL.map { |parser| "#{parser}.class" }.join(" | ").id }}
    {% end %}

    # Only for bot and mobile device detection
    LITE = [
      Parser::Bot,
      Parser::Mobile,
    ] of ParserClass

    # Regex options
    REGEX_OPTS = RegexCache::DEFAULT_OPTIONS
  end
end
