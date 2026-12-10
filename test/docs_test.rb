# frozen_string_literal: true

require 'test_helper'
require_relative '../tasks/llms'

class DocsTest < Minitest::Test
  def test_llms_full_is_up_to_date
    assert LlmsFull.up_to_date?, 'llms-full.txt is stale; run `bundle exec rake docs:llms`'
  end

  def test_rbs_signatures_parse
    require 'rbs'
    source = File.read(File.join(LlmsFull::ROOT, 'sig/followability.rbs'))

    RBS::Parser.parse_signature(source)
  end

  def test_rbs_lists_every_action_and_its_bang_variant
    source = File.read(File.join(LlmsFull::ROOT, 'sig/followability.rbs'))

    Followability::Model::Actions::ACTIONS.each do |action|
      assert_includes source, "def #{action}: ", "sig is missing #{action}"
      assert_includes source, "def #{action}!: ", "sig is missing #{action}!"
    end
  end

  def test_relative_links_in_docs_resolve
    files = ['README.md', 'llms.txt', *Dir[File.join(LlmsFull::ROOT, 'docs/**/*.md')]]
    files.each do |file|
      path = File.expand_path(file, LlmsFull::ROOT)
      File.read(path).scan(/\]\(([^)#\s]+)(?:#[^)]*)?\)/).flatten.each do |link|
        next if link.start_with?('http', 'mailto:')

        assert File.exist?(File.expand_path(link, File.dirname(path))), "#{file}: broken link #{link}"
      end
    end
  end
end
