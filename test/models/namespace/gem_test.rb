require "test_helper"

class Namespace::GemTest < ActiveSupport::TestCase
  test "referrants" do
    version = versions.by gems.activesupport, ref: "8.1.1"
    referrant = version.referrants.sole

    assert referrant.eq?
    assert_equal "8.1.1", referrant.ref
    assert_includes gems.activesupport.referrants, referrant
  end

  test "PURL format" do
    assert_equal "pkg:gem/oaken?repository_url=https:%2F%2Fexample.com", gems.locate("oaken").to_purl
    assert_equal "pkg:gem/oaken?repository_url=https:%2F%2Fexample.com%2F%40gemcoop", gems.locate("@gemcoop/oaken").to_purl
  end
end
