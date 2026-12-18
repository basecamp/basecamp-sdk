# frozen_string_literal: true

module Basecamp
  # A direct upload whose PUT failed: what a caller needs to send its bytes
  # again with {Services::AttachmentsService#upload_direct_upload}. The upload
  # composite sends the PUT once (SPEC §18 "Attachment Uploads"), so an error
  # it raises from the PUT carries one of these as {Error#pending_upload}.
  #
  # bc3 answers a repeat PUT 204 only when its Content-MD5 names the file it
  # already stored, so a resend must carry the header: {#request_options}
  # adds it to the caller's own options.
  #
  # @example Resend after a 503
  #   begin
  #     account.attachments.upload(Pathname.new("report.pdf"))
  #   rescue Basecamp::ApiError => e
  #     pending = e.pending_upload or raise
  #     account.attachments.upload_direct_upload(attachable_sgid: pending.attachable_sgid,
  #       data: Pathname.new("report.pdf").binread, content_type: pending.content_type,
  #       request_options: pending.request_options)
  #   end
  #
  # @!attribute [r] attachable_sgid
  #   @return [String] the direct upload the bytes go to
  # @!attribute [r] content_type
  #   @return [String] the content type the PUT sent
  # @!attribute [r] content_md5
  #   @return [String, nil] the bytes' Content-MD5 (RFC 1864), or nil when the
  #     source was a stream the SDK could read only once, which went without it
  PendingUpload = Data.define(:attachable_sgid, :content_type, :content_md5) do
    # +base+ with Content-MD5 added, after dropping any header of that name in
    # whatever case, so the resend carries exactly one. +base+ itself is not
    # changed; its values and configure ride along. Without a Content-MD5,
    # +base+ is returned as it is.
    # @param base [RequestOptions, nil] the caller's options for the resend
    # @return [RequestOptions, nil]
    def request_options(base = nil)
      RequestOptions.check!(base)
      if content_md5.nil?
        base
      else
        base ||= RequestOptions.new
        headers = base.headers.reject { |name, _| name.casecmp?("content-md5") }
        RequestOptions.new(values: base.values, headers: headers.merge("Content-MD5" => content_md5),
          configure: base.configure, freshness: base.freshness)
      end
    end
  end
end
