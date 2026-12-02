require "compress/zip"
require "digest/sha256"
require "file_utils"
require "./rule_indexes"

module DeviceDetector
  # Stages and validates a complete catalog before replacing the local snapshot.
  module RegexCatalogUpdate
    def self.install(archive_path : String, destination : String) : Nil
      staging = File.tempname(".regexes-", nil, dir: File.dirname(destination))
      Dir.mkdir(staging, 0o700)
      incoming = File.join(staging, "incoming")
      previous = File.join(staging, "previous")

      begin
        Dir.mkdir(incoming)
        extract(archive_path, incoming)
        validate_sources(incoming)
        RuleIndexes.generate(incoming).each do |path, contents|
          target = File.join(incoming, path)
          Dir.mkdir_p(File.dirname(target))
          File.write(target, contents)
        end
        publish(incoming, destination, previous)
      ensure
        # If both publication and restoration fail, keep the backup available.
        FileUtils.rm_rf(staging) unless Dir.exists?(previous)
      end
    end

    private def self.extract(archive_path : String, directory : String) : Nil
      Compress::Zip::File.open(archive_path) do |zip|
        zip.entries.each do |entry|
          next unless entry.filename.ends_with?(".yml")
          next unless relative = entry.filename.split("/regexes/", 2)[1]?

          segments = relative.split('/')
          if relative.includes?('\\') || segments.any?(&.in?("", ".", ".."))
            raise "Invalid catalog path: #{entry.filename}"
          end

          path = File.join(directory, relative)
          raise "Duplicate catalog file: #{relative}" if File.exists?(path)

          Dir.mkdir_p(File.dirname(path))
          File.open(path, "w") { |file| entry.open { |input| IO.copy(input, file) } }
        end
      end
    end

    private def self.validate_sources(directory : String) : Nil
      RuleCatalog::SOURCES.each_value do |source|
        path = File.join(directory, source.path)
        raise "Missing catalog: #{source.path}" unless File.file?(path)

        YAML.parse(File.read(path))
      end
    end

    private def self.publish(incoming : String, destination : String, previous : String) : Nil
      lock_name = "device-detector-regexes-#{Digest::SHA256.hexdigest(destination)}.lock"
      File.open(File.join(Dir.tempdir, lock_name), "a", 0o600) do |lock|
        lock.flock_exclusive do
          File.rename(destination, previous) if Dir.exists?(destination)

          begin
            File.rename(incoming, destination)
          rescue error
            if Dir.exists?(previous)
              begin
                File.rename(previous, destination)
              rescue ex
                raise "Catalog update failed (#{error.message}) and the previous snapshot could not be restored " \
                      "(#{ex.message}). Previous snapshot: #{previous}"
              end
            end
            raise error
          end

          FileUtils.rm_rf(previous)
        end
      end
    end
  end
end
