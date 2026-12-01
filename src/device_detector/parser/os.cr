module DeviceDetector::Parser
  struct OS
    extend Preparation
    include Helper

    Parser.section :os
    @@os = Array(OS).from_yaml(Storage.get(SOURCE.path))
    @@os_index = Hash(String, Array(Int32)).from_yaml(Storage.get(SOURCE.index_path))

    WINDOWS_NT_REGEX    = /Windows NT (\d+\.\d+)/i
    ANDROID_REGEX       = /Android[ ;\/](\d+[.\d]*)/i
    IOS_REGEX           = /(?:CPU OS|iPh(?:one)?[ _]OS|iPhone.+ OS|iOS)[ _\/](\d+(?:[_.]\d+)*)/i
    MACOS_REGEX         = /Mac[ +]OS[ +]?X(?:[ \/,](?:Version )?(\d+(?:[_.]\d+)+))?/i
    GENERIC_LINUX_REGEX = /X11; Linux|Linux (?:x86_64|i686|aarch64|armv7l)/i
    LINUX_DISTRO_HINTS  = /Fedora|Ubuntu|Debian|CentOS|Red Hat|RHEL|Gentoo|Arch Linux|SUSE|Mandriva|Mageia|Mint/i
    ANDROID_TV_HINTS    = /(?:Android(?: UHD)?|Smart)[ _]?TV|AndroidTV|GoogleTV|BRAVIA|wv-atv/i
    WINDOWS_NT_VERSIONS = {
      "10.0" => "10",
      "6.4"  => "10",
      "6.3"  => "8.1",
      "6.2"  => "8",
      "6.1"  => "7",
      "6.0"  => "Vista",
      "5.2"  => "Server 2003",
      "5.1"  => "XP",
      "5.0"  => "2000",
      "4.0"  => "NT",
    }

    def initialize(user_agent : String)
      @user_agent = user_agent
    end

    struct OS
      include YAML::Serializable

      property regex : String
      property name : String
      property version : String?
    end

    # Returns a snapshot of the embedded rules for inspection.
    def os : Array(OS)
      @@os.dup
    end

    # Returns the regular-expression sources used by this parser.
    def self.regex_patterns : Array(String)
      @@os.map(&.regex)
    end

    # Returns a snapshot of the embedded rules for inspection.
    def os_index : Hash(String, Array(Int32))
      @@os_index.clone
    end

    def os_result(name, version = "")
      {"name" => name, "version" => version}
    end

    def windows_nt_os
      return nil unless match = @user_agent.match(WINDOWS_NT_REGEX)

      os_result("Windows", WINDOWS_NT_VERSIONS[match[1]]? || "NT")
    end

    def android_os
      return nil if ANDROID_TV_HINTS =~ @user_agent
      return nil unless match = @user_agent.match(ANDROID_REGEX)

      os_result("Android", match[1]? || "")
    end

    def ios_os
      return nil unless match = @user_agent.match(IOS_REGEX)

      os_result("iOS", (match[1]? || "").tr("_", "."))
    end

    def macos_os
      return nil unless match = @user_agent.match(MACOS_REGEX)

      os_result("Mac", match[1]? || "")
    end

    def generic_linux_os
      return nil unless GENERIC_LINUX_REGEX =~ @user_agent
      return nil if LINUX_DISTRO_HINTS =~ @user_agent

      os_result("GNU/Linux")
    end

    def common_os
      windows_nt_os || android_os || ios_os || macos_os || generic_linux_os
    end

    def detect_os(operating_system, detected_os)
      return false unless regex(operating_system.regex) =~ @user_agent

      detected_os["name"] = expand_captures(operating_system.name, operating_system.regex, @user_agent)
      detected_os["version"] = expand_captures(operating_system.version.to_s, operating_system.regex, @user_agent)

      !detected_os["version"].blank?
    end

    def call
      detected_os = empty_result
      if detected = common_os
        return detected
      end

      CatalogMatching.indexed(@@os, @@os_index, @user_agent, detected_os, reverse: true) do |operating_system, result|
        detect_os(operating_system, result)
      end
    end
  end
end
