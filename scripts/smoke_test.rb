# Smoke test for the built site.
#
# Checks that the pages that matter exist in _site/ and look like real pages,
# so a theme or plugin update that quietly breaks the layout or drops pages
# fails CI instead of being deployed.
#
# Usage: build the site first, then
#   bundle exec ruby scripts/smoke_test.rb

require "jekyll"

SITE_DIR = File.expand_path("../_site", __dir__)
failures = []

def built_path(url)
  path = File.join(SITE_DIR, url)
  return File.join(path, "index.html") if url.end_with?("/")
  # Extensionless permalinks (e.g. /:title) are written as name.html
  File.extname(url).empty? ? "#{path}.html" : path
end

def read_page(url, failures)
  path = built_path(url)
  unless File.file?(path)
    failures << "#{url}: missing (expected #{path.delete_prefix(SITE_DIR)})"
    return nil
  end
  body = File.read(path)
  failures << "#{url}: empty" if body.strip.empty?
  body
end

def check_html(url, body, failures)
  return unless body
  failures << "#{url}: no <title>" unless body.match?(%r{<title>[^<]+</title>})
  failures << "#{url}: unrendered Liquid in output" if body.match?(/\{\{|\{%/)
end

# Key pages
%w[/ /archive/ /about/ /404.html /tv/ /engineering-manager-bookshelf].each do |url|
  check_html(url, read_page(url, failures), failures)
end

home = read_page("/", failures)
if home
  count = home.scan('<article class="post"').size
  failures << "/: expected 5 posts on the home page, found #{count}" unless count == 5
end
failures << "/page2/: pagination page missing" unless File.file?(built_path("/page2/"))

feed = read_page("/feed.xml", failures)
failures << "/feed.xml: not an Atom feed" if feed && !feed.include?("<feed")
failures << "/feed.xml: has no entries" if feed && !feed.include?("<entry>")

sitemap = read_page("/sitemap.xml", failures)
failures << "/sitemap.xml: not a sitemap" if sitemap && !sitemap.include?("<urlset")

# Every published post. Ask Jekyll for the URLs so permalinks are honoured.
site = Jekyll::Site.new(Jekyll.configuration("quiet" => true, "source" => File.expand_path("..", __dir__)))
site.reset
site.read
posts = site.posts.docs
failures << "no posts found" if posts.empty?

posts.each do |post|
  url = post.url
  body = read_page(url, failures)
  next unless body
  check_html(url, body, failures)
  failures << "#{url}: no post title" unless body.match?(%r{<h1 class="post-title">[^<]+</h1>})
  failures << "#{url}: no post content" unless body.include?('class="post-content"')
  failures << "#{url}: not in sitemap" if sitemap && !sitemap.include?(url)
end

if failures.empty?
  puts "Smoke test passed: key pages, feed, sitemap and #{posts.size} posts look fine."
else
  puts "Smoke test found #{failures.size} problem(s):"
  failures.each { |f| puts "  - #{f}" }
  exit 1
end
