module DeviceDetector
  # Names the embedded sources consumed by parsers and the index generator.
  # :nodoc:
  module RuleCatalog
    enum IndexKind
      Sequence
      Grouped
    end

    record Source, path : String, index_kind : IndexKind? = nil do
      def index_path : String
        File.join("index", File.basename(path))
      end
    end

    SOURCES = {
      bot:                   Source.new("bots.yml", IndexKind::Sequence),
      browser:               Source.new("client/browsers.yml", IndexKind::Sequence),
      browser_engine:        Source.new("client/browser_engine.yml"),
      camera:                Source.new("device/cameras.yml"),
      car_browser:           Source.new("device/car_browsers.yml"),
      console:               Source.new("device/consoles.yml"),
      feed_reader:           Source.new("client/feed_readers.yml"),
      library:               Source.new("client/libraries.yml"),
      mediaplayer:           Source.new("client/mediaplayers.yml"),
      mobile_app:            Source.new("client/mobile_apps.yml"),
      mobile:                Source.new("device/mobiles.yml", IndexKind::Grouped),
      os:                    Source.new("oss.yml", IndexKind::Sequence),
      pim:                   Source.new("client/pim.yml"),
      portable_media_player: Source.new("device/portable_media_player.yml"),
      tv:                    Source.new("device/televisions.yml"),
      vendorfragment:        Source.new("vendorfragments.yml"),
    }

    TOKEN_REGEX = /[A-Za-z0-9][A-Za-z0-9._+-]{2,}/
  end
end
