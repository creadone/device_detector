require "baked_file_system"

module DeviceDetector
  # Reads the embedded rule snapshot through independent file cursors.
  struct Storage
    extend BakedFileSystem

    INSTANCE = new

    def self.instance
      INSTANCE
    end

    bake_folder "./regexes"

    private ALIAS_PREFIXES = {"/client", "/device"}

    def self.get(path : String) : String
      file = find_file(path) || raise "Embedded regex file not found: #{path}"
      file.gets_to_end
    end

    def self.get?(path : String) : BakedFileSystem::BakedFile?
      find_file(path)
    end

    def self.find_file(path : String) : BakedFileSystem::BakedFile?
      path = path.strip
      path = "/" + path unless path.starts_with?("/")

      if file = embedded_file?(path)
        return open_reader(file, path)
      end

      ALIAS_PREFIXES.each do |prefix|
        if file = embedded_file?(prefix + path)
          return open_reader(file, path)
        end
      end

      nil
    end

    def self.files : Array(BakedFileSystem::BakedFile)
      readers = @@files.map { |file| open_reader(file, file.path) }
      ALIAS_PREFIXES.each do |prefix|
        @@files.each do |file|
          next unless file.path.starts_with?(prefix + "/")

          readers << open_reader(file, file.path[prefix.size..])
        end
      end
      readers
    end

    private def self.embedded_file?(path : String) : BakedFileSystem::BakedFile?
      @@files.find { |file| file.path == path }
    end

    private def self.open_reader(file : BakedFileSystem::BakedFile, path : String) : BakedFileSystem::BakedFile
      BakedFileSystem::BakedFile.new(path, file.size, file.compressed?, file.to_slice)
    end
  end
end
