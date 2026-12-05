# frozen_string_literal: true

require "cgi/escape"

module Basecamp
  # What {Services::AttachmentsExtensions#upload} answers: the staged
  # attachment, ready to embed once its PUT has answered (SPEC §18
  # "Attachment Uploads").
  #
  # @!attribute [r] attachable_sgid
  #   @return [String] the sgid rich text embeds the attachment by
  # @!attribute [r] filename
  #   @return [String]
  # @!attribute [r] content_type
  #   @return [String]
  # @!attribute [r] byte_size
  #   @return [Integer]
  # @!attribute [r] previewable
  #   @return [Boolean, nil]
  # @!attribute [r] preview_status_url
  #   @return [String, nil]
  UploadedAttachment = Data.define(:attachable_sgid, :filename, :content_type, :byte_size, :previewable,
    :preview_status_url) do
    # The tag rich text embeds the attachment with. Each attribute value is
    # escaped for an HTML attribute (& < > " ').
    # @param caption [String, nil]
    # @return [String]
    def rich_text_tag(caption = nil)
      caption_attribute = caption.nil? ? "" : %( caption="#{CGI.escapeHTML(caption.to_s)}")
      %(<bc-attachment sgid="#{CGI.escapeHTML(attachable_sgid.to_s)}"#{caption_attribute}></bc-attachment>)
    end
  end
end
