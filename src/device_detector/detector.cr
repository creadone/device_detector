require "./setting"
require "./response"

module DeviceDetector
  # Runs the selected parser stack against a single User-Agent.
  struct Detector
    alias Result = Response::SectionResult

    def initialize(@user_agent : String)
    end

    # Runs parsers in stack order. Each parser exposes `new(String)`, `kind`, and `call`.
    def parse(stack) : Response
      result = [] of Result

      stack.each do |parser|
        detector = parser.new(@user_agent)
        result.push({detector.kind => detector.call})
      end

      Response.new(result)
    end

    def call : Response
      full
    end

    def full : Response
      parse(Setting::FULL)
    end

    def lite : Response
      parse(Setting::LITE)
    end
  end
end
