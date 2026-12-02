require "./result_schema"

module DeviceDetector
  class Response
    class NotImplementedException < Exception; end

    NotEmplementedException = NotImplementedException

    alias SectionResult = ResultSchema::Section
    alias InputStructure = Array(SectionResult)

    def initialize(@results : InputStructure)
    end

    def raw
      @results
    end

    macro method_missing(m)
      method_name = {{ m.name.stringify }}
      raise NotImplementedException.new("Method #{method_name} not implemented yet.")
    end

    {% begin %}
      ENTITIES = {{ ResultSchema::SECTIONS }}
    {% end %}

    private def section_fields?(name : String) : ResultSchema::Fields?
      @results.each do |result|
        if fields = result[name]?
          return fields
        end
      end
      nil
    end

    {% for entity_name, keys in ResultSchema::SECTIONS %}
      {% class_name = entity_name.stringify.camelcase %}

      class {{ class_name.id }}
        def initialize(@section : ResultSchema::Fields)
        end

        {% for key, index in keys %}
          def {{ key.id }}? : Bool
            @section.has_key?({{ key }}) && !@section[{{ key }}].try &.blank?
          end

          def {{ key.id }} : String?
            @section[{{ key }}]?
          end
        {% end %}
      end

      def {{ entity_name.id }}? : Bool
        return false unless fields = section_fields?({{ entity_name.stringify }})

        !fields[{{ keys.first }}]?.try(&.blank?)
      end

      def {{ entity_name.id }} : {{ class_name.id }}
        fields = section_fields?({{ entity_name.stringify }}) || ResultSchema::Fields.new
        {{ class_name.id }}.new(fields)
      end

      # Old API support
      {% for key, index in keys %}
        def {{ entity_name.id }}_{{ key.id }}
          {{ entity_name.id }}.{{ key.id }}
        end
      {% end %}
    {% end %}

    # Old API support
    def camera_model
      camera.device
    end

    def mobile_device?
      mobile?
    end

    def mobile_device
      mobile
    end

    def mobile_device_vendor
      mobile.vendor
    end

    def mobile_device_type
      mobile.type
    end

    def mobile_device_model
      mobile.model
    end

    # `to.click` related method
    def traffic_type
      if library? || bot?
        "bot"
      else
        "human"
      end
    end
  end
end
