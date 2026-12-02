require "spec"
require "set"

private module SourceDependencies
  SOURCES = File.expand_path("../src", __DIR__)

  def self.read : Hash(String, Array(String))
    Dir.glob(File.join(SOURCES, "**", "*.cr")).to_h do |path|
      dependencies = [] of String
      File.each_line(path) do |line|
        if directive = line.match(/^\s*require\s+"([^"\n]+)"/)
          dependencies << directive[1]
        end
      end
      {path, dependencies}
    end
  end

  def self.local_path?(dependency : String) : Bool
    dependency.starts_with?('.')
  end

  def self.resolve(from : String, dependency : String) : Array(String)
    source = File.expand_path(dependency, File.dirname(from))
    source += ".cr" unless source.ends_with?(".cr")
    dependency.includes?('*') ? Dir.glob(source) : [source]
  end

  def self.cli?(path : String) : Bool
    path.starts_with?(File.join(SOURCES, "device_detector", "cli") + "/") ||
      path == File.join(SOURCES, "device_detector_cli.cr")
  end
end

describe "Source dependencies" do
  it "keeps runtime requirements acyclic and within src" do
    requirements = SourceDependencies.read
    graph = requirements.transform_values { |_| [] of String }
    requirements.each do |path, dependencies|
      dependencies.select { |dependency| SourceDependencies.local_path?(dependency) }.each do |dependency|
        targets = SourceDependencies.resolve(path, dependency)
        targets.should_not be_empty, "#{path} requires #{dependency}"
        targets.each do |target|
          graph.has_key?(target).should be_true, "#{path} requires #{target} outside src"
          graph[path] << target
        end
      end
    end

    graph.each do |source, dependencies|
      seen = Set(String).new
      pending = dependencies.dup
      until pending.empty?
        target = pending.pop
        target.should_not eq(source), "cyclic require at #{source}"
        pending.concat(graph[target]) if seen.add?(target)
      end
    end
  end

  it "keeps command, serialization, and network dependencies out of the library" do
    SourceDependencies.read.each do |path, dependencies|
      next if SourceDependencies.cli?(path)

      dependencies.each do |dependency|
        if SourceDependencies.local_path?(dependency)
          SourceDependencies.resolve(path, dependency).each do |target|
            SourceDependencies.cli?(target).should be_false, "#{path} requires the CLI"
          end
        else
          dependency.in?("json", "option_parser", "http/client").should be_false, "#{path} requires #{dependency}"
        end
      end
    end
  end
end
