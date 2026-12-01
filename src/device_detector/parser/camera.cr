module DeviceDetector::Parser
  struct Camera
    extend Preparation
    include Helper

    Parser.section :camera
    @@cameras = Hash(String, SingleModel | MultiModel).from_yaml(Storage.get(SOURCE.path))
    @@overall_pattern : String = @@cameras.values.map(&.regex).join("|")

    def initialize(user_agent : String)
      @user_agent = user_agent
    end

    struct SingleModel
      include YAML::Serializable

      property regex : String
      property device : String?

      @[YAML::Field(key: "model")]
      property name : String
    end

    struct MultiModel
      include YAML::Serializable

      property regex : String
      property device : String
      property models : Array(SingleModel)
    end

    # Returns a snapshot of the embedded rules for inspection.
    def cameras : Hash(String, SingleModel | MultiModel)
      @@cameras.transform_values { |rule| CatalogMatching.copy_device_rule(rule, MultiModel) }
    end

    def overall_regex : Regex
      regex(@@overall_pattern)
    end

    # Returns the regular-expression sources used by this parser.
    def self.regex_patterns : Array(String)
      patterns = [@@overall_pattern]
      @@cameras.each_value { |rule| CatalogMatching.append_device_patterns(patterns, rule, MultiModel) }
      patterns
    end

    def call : Hash(String, String)
      result = empty_result
      return result unless overall_regex =~ @user_agent

      CatalogMatching.each_device_match(@@cameras.to_a.reverse_each, MultiModel, @user_agent) do |vendor, device, model|
        result["vendor"] = vendor
        if device.is_a?(MultiModel)
          result["model"] = expand_captures(model.name, model.regex, @user_agent)
        else
          result["device"] = model.name
        end
      end
      result
    end
  end
end
