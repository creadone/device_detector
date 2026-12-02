module DeviceDetector::Parser
  struct CarBrowser
    extend Preparation
    include Helper

    Parser.section :car_browser
    @@car_browsers = Hash(String, MultiModelBrowser | SingleModelBrowser).from_yaml(Storage.get(SOURCE.path))
    @@overall_pattern : String = @@car_browsers.values.map(&.regex).join("|")

    def initialize(user_agent : String)
      @user_agent = user_agent
    end

    #
    # Tesla:
    #   regex: '(?:Tesla/[0-9.]+|QtCarBrowser)'
    #   device: 'car browser'
    #   models:
    #     - regex: 'QtCarBrowser'
    #       model: 'Model S'
    #     - regex: 'Tesla/[0-9.]+'
    #       model: ''

    struct SingleModelBrowser
      include YAML::Serializable

      property regex : String
      property model : String
    end

    struct MultiModelBrowser
      include YAML::Serializable

      property regex : String
      property device : String
      property models : Array(SingleModelBrowser)
    end

    # Returns a snapshot of the embedded rules for inspection.
    def car_browsers : Hash(String, MultiModelBrowser | SingleModelBrowser)
      @@car_browsers.transform_values { |rule| CatalogMatching.copy_device_rule(rule, MultiModelBrowser) }
    end

    def overall_regex : Regex
      regex(@@overall_pattern)
    end

    # Returns the regular-expression sources used by this parser.
    def self.regex_patterns : Array(String)
      patterns = [@@overall_pattern]
      @@car_browsers.each_value { |rule| CatalogMatching.append_device_patterns(patterns, rule, MultiModelBrowser) }
      patterns
    end

    def call : Hash(String, String)
      result = empty_result
      return result unless overall_regex =~ @user_agent

      CatalogMatching.each_device_match(@@car_browsers, MultiModelBrowser, @user_agent) do |vendor, browser, model|
        result["vendor"] = vendor
        if browser.is_a?(MultiModelBrowser)
          result["device"] = browser.device
          result["model"] = expand_captures(model.model, model.regex, @user_agent)
        else
          result["model"] = model.model
        end
      end
      result
    end
  end
end
