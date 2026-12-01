require "./spec_helper"
require "../src/device_detector/cli/command"
require "json"

CLI_PIXEL_USER_AGENT = "Mozilla/5.0 (Linux; Android 13; Pixel 7 Build/TQ3A) " \
                       "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 " \
                       "Mobile Safari/537.36"
CLI_BOT_USER_AGENT = "Mozilla/5.0 (compatible; Googlebot/2.1; +https://www.google.com/bot.html)"

private class FailOnceOutput < IO::Memory
  @fail_next_write = true

  def write(slice : Bytes) : Nil
    if @fail_next_write
      @fail_next_write = false
      raise IO::Error.new("output is unavailable")
    end

    super
  end
end

private def run_cli(arguments : Array(String), input_text = "")
  input = IO::Memory.new(input_text)
  output = IO::Memory.new
  error = IO::Memory.new
  command = DeviceDetector::CLI::Command.new(input: input, output: output, error: error)
  status = command.run(arguments)

  {status: status, output: output.to_s, error: error.to_s}
end

private def json_lines(output : String) : Array(JSON::Any)
  output.lines.map { |line| JSON.parse(line) }
end

describe DeviceDetector::CLI::Command do
  it "parses one User-Agent passed as an argument" do
    result = run_cli([CLI_PIXEL_USER_AGENT])

    result[:status].should eq(0)
    result[:error].should be_empty

    records = json_lines(result[:output])
    records.size.should eq(1)
    record = records.first
    record["user_agent"].as_s.should eq(CLI_PIXEL_USER_AGENT)
    record["traffic_type"].as_s.should eq("human")
    record["browser"]["name"].as_s.should eq("Chrome Mobile")
    record["browser_engine"]["name"].as_s.should eq("Blink")
    record["os"]["name"].as_s.should eq("Android")
    record["mobile"]["vendor"].as_s.should eq("Google")
    record["mobile"]["model"].as_s.should eq("Pixel 7")
    record.as_h.has_key?("bot").should be_false
  end

  it "parses newline-delimited stdin in parallel and preserves input order" do
    input = "\n#{CLI_BOT_USER_AGENT}\r\n#{CLI_PIXEL_USER_AGENT}\n"
    result = run_cli(["--workers", "2"], input)

    result[:status].should eq(0)
    result[:error].should be_empty

    records = json_lines(result[:output])
    records.map(&.["user_agent"].as_s).should eq([CLI_BOT_USER_AGENT, CLI_PIXEL_USER_AGENT])
    records[0]["traffic_type"].as_s.should eq("bot")
    records[0]["bot"]["name"].as_s.should eq("Googlebot")
    records[1]["traffic_type"].as_s.should eq("human")
    records[1]["mobile"]["model"].as_s.should eq("Pixel 7")
  end

  it "splits newlines inside positional arguments" do
    result = run_cli(["--workers=2", "#{CLI_BOT_USER_AGENT}\n#{CLI_PIXEL_USER_AGENT}"])

    result[:status].should eq(0)
    json_lines(result[:output]).map(&.["user_agent"].as_s).should eq([
      CLI_BOT_USER_AGENT,
      CLI_PIXEL_USER_AGENT,
    ])
  end

  it "emits the same JSONL for serial and parallel batches with mixed input" do
    arguments = ["--", CLI_BOT_USER_AGENT, "-", CLI_PIXEL_USER_AGENT]
    serial = run_cli(["--workers=1"] + arguments, "\n  curl/8.0  \r\n")
    parallel = run_cli(["--workers=4"] + arguments, "\n  curl/8.0  \r\n")

    serial[:status].should eq(0)
    json_lines(serial[:output]).map(&.["user_agent"].as_s).should eq([
      CLI_BOT_USER_AGENT, "curl/8.0", CLI_PIXEL_USER_AGENT,
    ])
    parallel.should eq(serial)
  end

  it "finishes a failed parallel batch and can run the same command again" do
    output = FailOnceOutput.new
    error = IO::Memory.new
    command = DeviceDetector::CLI::Command.new(input: IO::Memory.new, output: output, error: error)
    arguments = ["--workers=2"] + Array.new(80) { |index| "curl/8.#{index}" }

    command.run(arguments).should eq(1)
    error.to_s.should contain("output is unavailable")
    command.run(["--workers=2", "curl/9.0", CLI_BOT_USER_AGENT]).should eq(0)
    json_lines(output.to_s).map(&.["user_agent"].as_s).should eq(["curl/9.0", CLI_BOT_USER_AGENT])
  end

  it "reuses one CLI execution context across command instances" do
    3.times do
      run_cli(["--workers=2", "curl/9.0", CLI_BOT_USER_AGENT])[:status].should eq(0)
    end

    contexts = 0
    Fiber::ExecutionContext.each do |context|
      if context.is_a?(Fiber::ExecutionContext::Parallel) && context.name == "device-detector-cli"
        contexts += 1
      end
    end
    contexts.should eq(1)
  end

  it "keeps overlapping batches independent on the same scheduler" do
    batches = Channel(Tuple(Array(String), String, Int32)).new(2)
    2.times do |batch|
      spawn do
        input = Array.new(12) { |index| "curl/8.#{batch}.#{index}" }
        result = run_cli(["--workers=2"] + input)
        batches.send({input, result[:output], result[:status]})
      end
    end

    2.times do
      select
      when batch = batches.receive
        input, output, status = batch
        status.should eq(0)
        json_lines(output).map(&.["user_agent"].as_s).should eq(input)
      when timeout(10.seconds)
        fail("Parallel CLI batch did not finish")
      end
    end
  end

  it "reports invalid worker counts" do
    result = run_cli(["--workers", "0", CLI_PIXEL_USER_AGENT])

    result[:status].should eq(2)
    result[:output].should be_empty
    result[:error].should contain("--workers must be a positive integer")
  end

  it "reports empty input" do
    result = run_cli([] of String)

    result[:status].should eq(1)
    result[:output].should be_empty
    result[:error].should contain("No User-Agent input")
  end

  it "prints help without reading input" do
    result = run_cli(["--help"])

    result[:status].should eq(0)
    result[:output].should contain("Usage: device-detector")
    result[:output].should contain("--workers")
    result[:error].should be_empty
  end

  it "prints the shard version" do
    version = YAML.parse(File.read(File.join(__DIR__, "../shard.yml")))["version"].as_s
    result = run_cli(["--version"])

    result[:status].should eq(0)
    result[:output].strip.should eq("device-detector #{version}")
    DeviceDetector::VERSION.should eq(version)
    result[:error].should be_empty
  end
end
