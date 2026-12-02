module DeviceDetector::Parser
  struct VendorFragment
    extend Preparation
    include Helper

    Parser.section :vendorfragment
    @@fragments = Hash(String, Array(String)).from_yaml(Storage.get(SOURCE.path))

    def initialize(user_agent : String)
      @user_agent = user_agent
    end

    # Returns a snapshot of the embedded rules for inspection.
    def fragments : Hash(String, Array(String))
      @@fragments.clone
    end

    # Returns the regular-expression sources used by this parser.
    def self.regex_patterns : Array(String)
      @@fragments.values.flatten
    end

    def call
      detected_vendor = empty_result
      @@fragments.each do |fragment|
        vendor = fragment[0]
        regexes = fragment[1]
        regexes.each do |regex|
          if self.regex(regex) =~ @user_agent
            detected_vendor.merge!({"vendor" => vendor})
            break
          end
        end
        break unless detected_vendor["vendor"].blank?
      end
      detected_vendor
    end
  end
end
