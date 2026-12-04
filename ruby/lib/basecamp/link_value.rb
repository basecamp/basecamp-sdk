# frozen_string_literal: true

module Basecamp
  # The base of every server-provided link value (SPEC.md section 24, "Link
  # Values"). Each kind has its own generated subclass under {Basecamp::Links}
  # (+BookmarkLink+, +UnreadLink+, ...), carrying the kind's name and path
  # suffix as +KIND+ and +PATH_SUFFIX+.
  #
  # A link value holds the URL string exactly as Basecamp sent it, and is
  # constructible from a string a caller persisted, so a link can be stored and
  # acted on later. Constructing one checks nothing: the link sibling that takes
  # it validates it against the client before sending (see {LinkValidation}).
  #
  # Response hashes are unchanged; read a link from one and wrap it:
  #
  # @example
  #   link = Basecamp::Links::BookmarkLink.new(recording["bookmark_url"])
  #   account.bookmarks.bookmark_readable_by_link(link: link)
  #
  # Link values are frozen and compare by kind and URL: a BookmarkLink never
  # equals an UnreadLink with the same string, and a link sibling refuses a link
  # value of another kind. Converting one is explicit:
  # +Basecamp::Links::UnreadLink.new(other.to_s)+.
  class LinkValue
    # @return [String] the link's URL, exactly as constructed
    attr_reader :url

    # @param url [String] the URL string, as received from Basecamp
    # @raise [UsageError] when +url+ is not a String
    def initialize(url)
      @url = url.is_a?(String) ? url.dup.freeze : raise(UsageError.new("#{self.class.name} takes a URL String, not #{url.class}"))
      freeze
    end

    # @return [String] the kind's name, e.g. "Bookmark"
    def self.kind
      self::KIND
    end

    # @return [String] the path segments every link of this kind ends with
    def self.path_suffix
      self::PATH_SUFFIX
    end

    # @return [String] the kind's name
    def kind
      self.class.kind
    end

    # @return [String] the URL string
    def to_s
      @url
    end

    def ==(other)
      other.instance_of?(self.class) && other.url == @url
    end
    alias eql? ==

    def hash
      [ self.class, @url ].hash
    end

    def inspect
      "#<#{self.class.name} #{@url.inspect}>"
    end
  end
end
