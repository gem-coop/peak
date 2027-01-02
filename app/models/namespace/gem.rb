class Namespace::Gem < ApplicationRecord
  include SearchIndex::Indexed

  belongs_to :namespace

  has_many :referrants, class_name: "Version::Reference", foreign_key: :name, primary_key: :name
  has_many :versions, dependent: :destroy
  has_many :platforms, -> { distinct }, through: :versions

  has_object :imports, :server

  scope :alphabetized, -> { order(name: :asc) }

  # Namespace::Gem.locate("oaken") # => @rubygems/oaken
  # Namespace::Gem.locate("@kaspth/oaken") # => @kaspth/oaken
  def self.locate(name)
    *gunk, gem, namespace = name.split("/").reverse
    raise ArgumentError, "too many segments in name" unless gunk.empty?
    Namespace.named(namespace || :@rubygems).gems.named(gem)
  end

  def self.named(name) = find_by!(name:)
  def to_param = name

  def version_uploaded(version) = reindex_later

  def namespaced_name
    "#{namespace.name}/#{name}"
  end

  # Ref: https://github.com/package-url/purl-spec
  def to_purl(version: nil, platform: nil)
    namespace_name = namespace.name
    path = "/#{namespace_name}" unless namespace_name == "@rubygems"
    repository_url = URI::HTTPS.build(host: Peak.host, path:).to_s
    # ECMA-427 leaves colons unescaped in PURL components.
    encoded_repository_url = ERB::Util.url_encode(repository_url).sub("%3A", ":")

    purl = "pkg:gem/#{name}"
    purl << "@#{version}" if version
    purl << "?"
    purl << "platform=#{ERB::Util.url_encode(platform)}&" if platform
    purl << "repository_url=#{encoded_repository_url}"
  end
end
