class Namespace::Gem::Version < ApplicationRecord
  belongs_to :gem
  belongs_to :index, class_name: "Namespace::Index"
  belongs_to :created_by, class_name: "User"
  belongs_to :platform, class_name: "Peak::Platform"

  has_many :linkings, dependent: :destroy
  has_many :links, through: :linkings

  has_many :nodes, dependent: :destroy
  has_many :references, through: :nodes do
    def line = parts.join(",")

    def parts
      group_by(&:name).map do |name, refs|
        "#{name}:#{refs.map(&:part).join("&")}"
      end
    end
  end
  has_many :referrants, -> { where(ref: _1.ref) }, through: :gem, foreign_key: :ref, primary_key: :ref

  has_object :metadata
  has_one_attached :package

  scope :published_before, -> { where(published_at: .._1) }
  scope :published_after, -> { where(published_at: _1..) }
  scope :latest_first, -> { order(published_at: :desc, ref: :desc) }
  def self.latest_by_ref = order(ref: :desc).first

  def versions_upto_self = index.versions.where(slice(:gem_id)).upto(self)
  scope :upto, -> { published_before(_1.published_at) }

  scope :for,    -> { joins(:gem).where(gem: {name: _1}) }
  scope :system, -> { where(created_by: Peak.system_user) }
  scope :distinct_on_gem, -> { distinct_on(:gem_id).order(:gem_id) }
  def self.latest_for(name) = self.for(name).latest_by_ref

  scope :as_byline, -> { select(:id, :ref, :summary, :published_at, :gem_id, :created_by_id).preload(:gem, :created_by) }
  scope :missing_precompiles, -> { has_extensions.joins(:platform).merge(Peak::Platform.precompile_targeted) }
  scope :has_extensions, -> { where(has_extensions: true) }
  scope :pure, -> { joins(:platform).merge(Peak::Platform.pure) }
  # Platform variants are noise next to a pure ruby release, but all there is for e.g. java-only gems
  def self.preferred = pure.exists? ? pure : all
  scope :pure_first, -> { joins(:platform).order(Arel.sql("peak_platforms.name = 'ruby' DESC")) }

  def self.checksum = Digest::MD5.hexdigest(lines)
  def self.lines = pick(Arel.sql("string_agg(namespace_gem_versions.line, '' ORDER BY namespace_gem_versions.published_at, namespace_gem_versions.ref)"))
  def self.refs = order(:published_at, :ref).pluck(:ref)

  def self.envelopes
    ordering = "namespace_gem_versions.published_at, namespace_gem_versions.ref"
    refs  = "string_agg(namespace_gem_versions.ref, ',' ORDER BY #{ordering})"
    lines = "string_agg(namespace_gem_versions.line, '' ORDER BY #{ordering})"

    joins(:gem)
      .group("namespace_gems.name")
      .order("namespace_gems.name")
      .pluck(Arel.sql("concat_ws(' ', namespace_gems.name, #{refs}, md5(#{lines}))||chr(10)"))
      .join
  end

  def to_param = filename
  def filename = "#{name}.gem"
  def name = "#{gem.name}-#{ref}"
  alias_method :package_name, :filename

  attribute :published_at, default: -> { Time.current }

  # Ref: https://github.com/package-url/purl-spec
  def to_purl
    "#{gem.to_purl}@#{ref.delete_suffix(platform.key)}".tap do
      _1 << "?platform=#{platform.key}" unless platform.pure?
    end
  end

  # Process a Peak::Gem::Upload with broadcasts to the resulting version's `gem` & `index`.
  def process(upload, **)
    self.package = { io: upload.tmpfile, filename: }
    consume(upload.spec, checksum: upload.checksum, **)

    gem.version_uploaded self
    index.version_uploaded self
  end

  # Consume a Peak::Gem::Gemspec, callers are reuired to handle broadcasts to other models, like search indexes, themselves.
  def consume(spec, **)
    self.link_ids = links.unscoped.ids_from(spec.links)
    self.reference_ids = references.unscoped.ids_from(spec.requirement_triples)
    self.platform_id = Peak::Platform.ids_from(spec.platform_key).first

    assign(**spec.slice(:has_extensions, :summary, :ruby, :rubygems, :licenses, :executables).compact_blank, **)
    update! line: compute_line
  end

  def envelope(ref_stamp: nil)
    versions_upto_self => versions
    "#{gem.name} #{ref_stamp || versions.refs.join(",")} #{versions.checksum}\n"
  end

  def compute_line
    "#{ref} #{references.line}#{metadata.line}\n"
  end
end
