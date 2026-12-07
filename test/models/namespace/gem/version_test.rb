require "test_helper"

class Namespace::Gem::VersionTest < ActiveSupport::TestCase
  test "versions" do
    refs = gems.oaken.versions.pluck :ref
    assert_includes refs, "0.9.1"
    assert_includes refs, "1.0.0"
  end

  test "checksum parsing" do
    version = versions.by gems.actionview, ref: "8.1.0"
    assert_equal "b7e8770a5aacd389a3c04916d29609a53459447fcbf747150437136d44c1d1f3", version.checksum
  end

  test "PURL uses the public repository for mirrored gems" do
    version = versions.by(gems.actionview, ref: "8.1.0")
    assert_equal "pkg:gem/actionview@8.1.0?repository_url=https:%2F%2Fexample.com", version.to_purl
  end

  test "PURL includes the scope in the repository URL for scoped gems" do
    version = versions.by(gems.locate("@gemcoop/peak"), ref: "0.1.0")
    assert_equal "pkg:gem/peak@0.1.0?repository_url=https:%2F%2Fexample.com%2F%40gemcoop", version.to_purl
  end

  test "PURL puts the native platform in its own qualifier" do
    version = gems.locate("@gemcoop/peak").versions.build(
      ref: "0.1.0-aarch64-linux", platform: Peak::Platform.find_by!(key: "aarch64-linux"))
    assert_equal "pkg:gem/peak@0.1.0?platform=aarch64-linux&repository_url=https:%2F%2Fexample.com%2F%40gemcoop", version.to_purl
  end

  test "PURL preserves the prerelease when the ref ends with a multi-part platform" do
    version = gems.actionview.versions.build(
      ref: "8.1.0.rc1-aarch64-linux-musl", platform: Peak::Platform.find_by!(key: "aarch64-linux-musl"))
    assert_equal "pkg:gem/actionview@8.1.0.rc1?platform=aarch64-linux-musl&repository_url=https:%2F%2Fexample.com", version.to_purl
  end
end
