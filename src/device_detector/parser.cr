require "yaml"
require "./storage"
require "./helper"
require "./catalog_matching"
require "./result_schema"
require "./rule_catalog"

module DeviceDetector::Parser
  # Binds a parser to its result contract and the corresponding embedded source.
  # :nodoc:
  macro section(name)
    ::DeviceDetector::ResultSchema.declare_section({{ name }})
    private SOURCE = ::DeviceDetector::RuleCatalog::SOURCES[{{ name }}]
  end

  # Derives individual parser preparation from its complete pattern list.
  # :nodoc:
  module Preparation
    def prepare : Nil
      Helper.prepare_regexes(regex_patterns)
    end
  end
end

require "./parser/*"
