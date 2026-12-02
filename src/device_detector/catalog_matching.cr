require "./helper"

module DeviceDetector::Parser
  # Searches typed catalogs while preserving each parser's declared rule order.
  # :nodoc:
  module CatalogMatching
    # An index hit narrows the search only after it yields a decisive match.
    # The accumulator also preserves partial results when no rule is decisive.
    def self.indexed(
      rules : Indexable(T),
      index : Hash(String, Array(Int32)),
      user_agent : String,
      result : Hash(String, String),
      *,
      reverse : Bool = false,
      & : T, Hash(String, String) -> Bool
    ) : Hash(String, String) forall T
      indexes = 0...rules.size
      ordered = reverse ? indexes.reverse_each : indexes.each

      Helper.token_candidates(index, user_agent, reverse: reverse).each do |rule_index|
        next unless rule = rules[rule_index]?

        candidate = result.dup
        next unless yield rule, candidate

        ordered.each do |position|
          break if reverse ? position <= rule_index : position >= rule_index
          return result if yield rules[position], result
        end
        return candidate
      end

      ordered.each do |position|
        break if yield rules[position], result
      end
      result
    end

    def self.versioned_client(
      rules : Enumerable(T),
      user_agent : String,
      result : Hash(String, String),
      *,
      expand_name : Bool = false,
    ) : Hash(String, String) forall T
      rules.each do |rule|
        next unless Helper.regex(rule.regex) =~ user_agent

        result["name"] = expand_name ? Helper.expand_captures(rule.name, rule.regex, user_agent) : rule.name
        result["version"] = Helper.expand_captures(rule.version.to_s, rule.regex, user_agent)
        break
      end

      result
    end

    # A model in a grouped catalog is eligible only after its parent matches.
    def self.device_model(rule, multi_model : M.class, user_agent : String) forall M
      return unless Helper.regex(rule.regex) =~ user_agent
      return rule unless rule.is_a?(M)

      rule.models.find { |model| Helper.regex(model.regex) =~ user_agent }
    end

    def self.each_device_match(
      rules : Enumerable(Tuple(String, T)),
      multi_model : M.class,
      user_agent : String,
      &
    ) : Nil forall T, M
      rules.each do |vendor, rule|
        if model = device_model(rule, multi_model, user_agent)
          yield vendor, rule, model
          break unless vendor.blank?
        end
      end
    end

    def self.vendor_model(
      rules : Enumerable(Tuple(String, T)),
      multi_model : M.class,
      user_agent : String,
      result : Hash(String, String),
    ) : Hash(String, String) forall T, M
      each_device_match(rules, multi_model, user_agent) do |vendor, _rule, model|
        result["vendor"] = vendor
        result["model"] = Helper.expand_captures(model.model, model.regex, user_agent)
      end
      result
    end

    def self.append_device_patterns(patterns : Array(String), rule, multi_model : M.class) : Nil forall M
      patterns << rule.regex
      if rule.is_a?(M)
        rule.models.each { |model| patterns << model.regex }
      end
    end

    # YAML rule structs are values. Only their nested model arrays need copying.
    def self.copy_device_rule(rule : T, multi_model : M.class) : T forall T, M
      if rule.is_a?(M)
        rule.models = rule.models.dup
      end
      rule
    end
  end
end
