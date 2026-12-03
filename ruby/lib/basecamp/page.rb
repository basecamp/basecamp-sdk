# frozen_string_literal: true

module Basecamp
  # One page of a link-paginated list, read by an operation's page sibling
  # (+list_page+, +person_progress_page+, ...) with exactly one request.
  #
  # Where the walking method (+list+) follows every +Link: rel="next"+ and
  # flattens the collection, a page sibling answers one page and hands back
  # {#next}: the continuation for the page after it. The continuation is a
  # plain String, so a caller can persist it and pass the same string back to
  # the same page sibling later as +continuation:+. It is opaque: its form may
  # change, and nothing but the page sibling of the operation that produced it
  # should read it. See SPEC.md section 8, "Single-Page Reads".
  #
  # Enumerable over {#items}.
  #
  # @example
  #   page = account.projects.list_page
  #   page.each { |project| puts project["name"] }
  #   store[:projects_next] = page.next # a String, or nil on the last page
  #
  #   page = account.projects.list_page(continuation: store[:projects_next]) if store[:projects_next]
  class Page
    include Enumerable

    # @return [Array<Hash>] this page's items, decoded as the walk decodes them
    attr_reader :items

    # @return [String, nil] the continuation for the next page (an absolute
    #   URL string); nil on the last page
    attr_reader :next

    # @return [Integer, nil] the X-Total-Count header; nil when the response
    #   carried none (unlike {ListMeta#total_count}, which reads absent as 0)
    attr_reader :total_count

    # @param items [Array<Hash>] the page's items
    # @param next_continuation [String, nil] the continuation for the next page
    # @param total_count [Integer, nil] X-Total-Count, or nil when absent
    def initialize(items:, next_continuation:, total_count:)
      @items = items
      @next = next_continuation
      @total_count = total_count
      freeze
    end

    # @return [Boolean] whether a next page exists ({#next} is not nil)
    def has_next?
      !@next.nil?
    end

    # Yields each item of this page.
    # @yield [Hash] each item
    # @return [Enumerator, self]
    def each(&block)
      if block
        @items.each(&block)
        self
      else
        enum_for(:each) { @items.size }
      end
    end

    # @return [Integer] the number of items on this page
    def size
      @items.size
    end
  end
end
