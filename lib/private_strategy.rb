# frozen_string_literal: true

require "download_strategy"
require "json"
require "net/http"
require "uri"

# Custom Homebrew download strategy for GitHub Release assets in a private repository.
# Automatically uses HOMEBREW_GITHUB_API_TOKEN (or GH_TOKEN / GITHUB_TOKEN) when set,
# and falls back to a standard unauthenticated download if no token is present (for
# example, if the release repository is later made public).
class GitHubPrivateRepositoryReleaseDownloadStrategy < CurlDownloadStrategy
  def initialize(url, name, version, **meta)
    super
    parse_url_pattern
    set_github_token
  end

  def parse_url_pattern
    url_pattern = %r{https://github\.com/([^/]+)/([^/]+)/releases/download/([^/]+)/(\S+)}
    raise CurlDownloadStrategyError, "Invalid GitHub release URL: #{@url}" unless @url =~ url_pattern

    @owner = Regexp.last_match(1)
    @repo = Regexp.last_match(2)
    @tag = Regexp.last_match(3)
    @filename = Regexp.last_match(4)
  end

  def download_url
    return @url if @github_token.nil? || @github_token.empty?

    "https://api.github.com/repos/#{@owner}/#{@repo}/releases/assets/#{asset_id}"
  end

  private

  def _fetch(url:, resolved_url:, timeout:)
    if @github_token.nil? || @github_token.empty?
      curl_download @url, to: temporary_path, timeout: timeout
      return
    end

    curl_download download_url,
                  "--header", "Accept: application/octet-stream",
                  "--header", "Authorization: Bearer #{@github_token}",
                  to: temporary_path,
                  timeout: timeout
  end

  def asset_id
    @asset_id ||= resolve_asset_id
  end

  def resolve_asset_id
    release = fetch_release_metadata
    assets = release.fetch("assets", []).select { |a| a["name"] == @filename }
    raise CurlDownloadStrategyError, "Asset '#{@filename}' not found in #{@owner}/#{@repo} #{@tag}." if assets.empty?

    assets.first["id"]
  end

  def fetch_release_metadata
    uri = URI("https://api.github.com/repos/#{@owner}/#{@repo}/releases/tags/#{@tag}")
    req = Net::HTTP::Get.new(uri)
    req["Accept"] = "application/vnd.github+json"
    req["User-Agent"] = "homebrew-unimate"
    req["Authorization"] = "Bearer #{@github_token}"

    res = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |http| http.request(req) }
    unless res.is_a?(Net::HTTPSuccess)
      raise CurlDownloadStrategyError,
            "Failed to query GitHub release #{@tag} (HTTP #{res.code}). " \
            "Ensure HOMEBREW_GITHUB_API_TOKEN has 'repo' access to #{@owner}/#{@repo}."
    end

    JSON.parse(res.body)
  end

  def set_github_token
    @github_token = ENV["HOMEBREW_GITHUB_API_TOKEN"] || ENV["GH_TOKEN"] || ENV["GITHUB_TOKEN"]
  end
end
