module DeviceDetector
  {% begin %}
    {% manifest = read_file("#{__DIR__}/../../shard.yml") %}
    {% version_field = manifest.match(/^version:[ \t]*(["']?)([0-9][0-9A-Za-z.+-]*)\1[ \t]*(?:#[^\r\n]*)?\r?$/m) %}
    {% raise "Expected a top-level version in shard.yml" unless version_field %}

    VERSION = {{ version_field[2] }}
  {% end %}
end
