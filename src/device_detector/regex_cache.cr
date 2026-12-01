require "sync"

module DeviceDetector
  # Compiles each (pattern, options) pair once per fallback thread or once in a
  # published snapshot. All parsers address the same snapshot.
  # :nodoc:
  module RegexCache
    DEFAULT_OPTIONS = Regex::Options::IGNORE_CASE

    private alias Key = Tuple(String, Regex::Options)
    private alias Entries = Hash(Key, Regex)

    @@prepared = Atomic(Entries?).new(nil)
    @@prepare_lock = Sync::Mutex.new

    private module Fallback
      # This macro generates a thread-local accessor.
      thread_local(entries : Hash(Tuple(String, Regex::Options), Regex)) { Entries.new } # ameba:disable Lint/UselessAssign
    end

    def self.prepare(patterns : Enumerable(String), options : Regex::Options = DEFAULT_OPTIONS) : Nil
      @@prepare_lock.synchronize do
        current = @@prepared.get(:acquire)
        updated = nil

        patterns.each do |pattern|
          key = {pattern, options}
          next if (updated || current).try(&.has_key?(key))

          entries = updated ||= current.try(&.dup) || Entries.new
          entries[key] = Regex.new(pattern, options)
        end

        @@prepared.set(updated, :release) if updated
      end
    end

    def self.fetch(pattern : String, options : Regex::Options = DEFAULT_OPTIONS) : Regex
      key = {pattern, options}
      if compiled = @@prepared.get(:acquire).try(&.[key]?)
        return compiled
      end

      Fallback.entries[key] ||= Regex.new(pattern, options)
    end
  end
end
