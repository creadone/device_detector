module DeviceDetector
  # Declares section names, structured accessors, and ordered raw placeholders.
  # :nodoc:
  module ResultSchema
    alias Fields = Hash(String, String)
    alias Section = Hash(String, Fields)

    SECTIONS = {
      bot:                   ["name"],
      browser:               ["name", "version"],
      browser_engine:        ["name"],
      camera:                ["device", "vendor"],
      car_browser:           ["model", "vendor"],
      console:               ["model", "vendor"],
      feed_reader:           ["name", "version"],
      library:               ["name", "version"],
      mediaplayer:           ["name", "version"],
      mobile_app:            ["name", "version"],
      mobile:                ["vendor", "type", "model"],
      os:                    ["name", "version"],
      pim:                   ["name", "version"],
      portable_media_player: ["model", "vendor"],
      tv:                    ["model", "vendor"],
      vendorfragment:        ["vendor"],
    }

    # Raw output exposes additional fields and has its own field order.
    private RAW_PLACEHOLDERS = {
      camera:                ["vendor", "model", "device"],
      car_browser:           ["vendor", "device", "model"],
      console:               ["vendor", "model"],
      mobile:                ["device", "vendor", "type"],
      portable_media_player: ["vendor", "model"],
    }

    macro declare_section(section)
      {% fields = SECTIONS[section] %}
      {% raise "Unknown result section #{section}" unless fields %}
      getter kind = {{ section.id.stringify }}

      private def empty_result : ::DeviceDetector::ResultSchema::Fields
        {
          {% for field in RAW_PLACEHOLDERS[section] || fields %}
            {{ field }} => "",
          {% end %}
        }
      end
    end
  end
end
