package basecamp

import (
	"bytes"
	"context"
	"crypto/md5" //nolint:gosec // Content-MD5 is a checksum the server compares, not a security measure
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"mime"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// AttachmentResponse is an uploaded attachment, as Create answers it. Only
// AttachableSGID is sure to be set: Basecamp answered nothing else before BC3
// #15097, and the other fields are then zero or nil.
type AttachmentResponse struct {
	// AttachableSGID is the signed global ID for embedding the file in rich
	// text. SGID is the same value.
	AttachableSGID string `json:"attachable_sgid"`

	ID   int64  `json:"id,omitempty"`
	SGID string `json:"sgid,omitempty"`
	// StatusURL says whether the preview is still being made.
	StatusURL string `json:"status_url,omitempty"`
	// Caption is the caption written under the file, nil when it has none, as a
	// new upload doesn't.
	Caption     *string `json:"caption,omitempty"`
	ByteSize    int64   `json:"byte_size,omitempty"`
	ContentType string  `json:"content_type,omitempty"`
	// Width and Height are the file's size in pixels, nil when Basecamp doesn't
	// know it.
	Width  *int32 `json:"width,omitempty"`
	Height *int32 `json:"height,omitempty"`
	// Key is Basecamp's storage key for the file.
	Key      string `json:"key,omitempty"`
	Filename string `json:"filename,omitempty"`
	// DownloadURL is the uploaded file. It requires authentication: use
	// AccountClient.DownloadURL.
	DownloadURL string `json:"download_url,omitempty"`
	// Previewable is whether Basecamp shows the file as a preview image, nil
	// when Basecamp didn't say.
	Previewable *bool `json:"previewable,omitempty"`
	// ProcessingPreview is true while Basecamp is still making the preview, so
	// PreviewURL and ThumbnailURL may not show the file yet.
	ProcessingPreview bool `json:"processing_preview,omitempty"`
	// PreviewURL is a full-size preview image of the file.
	PreviewURL string `json:"preview_url,omitempty"`
	// ThumbnailURL is a thumbnail image of the file, sized for a card.
	ThumbnailURL string `json:"thumbnail_url,omitempty"`
}

// UnmarshalJSON decodes through the generated type, whose types.FlexInt reads
// the float-spelled pixel dimensions (1024.0) bc3 can send. Mirrors
// RichTextAttachment.UnmarshalJSON.
func (a *AttachmentResponse) UnmarshalJSON(data []byte) error {
	var ga generated.CreateAttachmentResponseContent
	if err := json.Unmarshal(data, &ga); err != nil {
		return err
	}
	*a = attachmentResponseFromGenerated(ga)
	return nil
}

func attachmentResponseFromGenerated(ga generated.CreateAttachmentResponseContent) AttachmentResponse {
	a := AttachmentResponse{
		AttachableSGID:    deref(ga.AttachableSgid),
		ID:                deref(ga.Id),
		SGID:              deref(ga.Sgid),
		StatusURL:         deref(ga.StatusUrl),
		Caption:           ga.Caption,
		ByteSize:          deref(ga.ByteSize),
		ContentType:       deref(ga.ContentType),
		Key:               deref(ga.Key),
		Filename:          deref(ga.Filename),
		DownloadURL:       deref(ga.DownloadUrl),
		Previewable:       ga.Previewable,
		ProcessingPreview: deref(ga.ProcessingPreview),
		PreviewURL:        deref(ga.PreviewUrl),
		ThumbnailURL:      deref(ga.ThumbnailUrl),
	}
	if ga.Width != nil {
		w := int32(*ga.Width)
		a.Width = &w
	}
	if ga.Height != nil {
		h := int32(*ga.Height)
		a.Height = &h
	}
	return a
}

// AttachmentsService handles attachment upload operations.
type AttachmentsService struct {
	client *AccountClient
}

// NewAttachmentsService creates a new AttachmentsService.
func NewAttachmentsService(client *AccountClient) *AttachmentsService {
	return &AttachmentsService{client: client}
}

// Create uploads a file and returns the attachment, whose AttachableSGID embeds it in rich text.
// filename is the name of the file, contentType is the MIME type (e.g., "image/png"),
// and data is the raw file content.
func (s *AttachmentsService) Create(ctx context.Context, filename, contentType string, data io.Reader) (result *AttachmentResponse, err error) {
	op := OperationInfo{
		Service: "Attachments", Operation: "Create",
		ResourceType: "attachment", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if filename == "" {
		err = ErrUsage("filename is required")
		return nil, err
	}
	if contentType == "" {
		err = ErrUsage("content type is required")
		return nil, err
	}

	// Read all data to get content length
	body, err := io.ReadAll(data)
	if err != nil {
		err = fmt.Errorf("failed to read file data: %w", err)
		return nil, err
	}

	if len(body) == 0 {
		err = ErrUsage("file data is required")
		return nil, err
	}

	params := &generated.CreateAttachmentParams{
		Name: filename,
	}

	resp, err := s.client.parent.gen.CreateAttachmentWithBodyWithResponse(ctx, s.client.accountID, params, contentType, bytes.NewReader(body))
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON201 == nil {
		err = fmt.Errorf("unexpected empty response")
		return nil, err
	}

	attachment := attachmentResponseFromGenerated(*resp.JSON201)
	return &attachment, nil
}

// CreateFromBody uploads a file from a RequestBody — bytes, a file or a stream
// factory — without reading it into memory, and returns the attachment, whose
// AttachableSGID embeds it in rich text. The body's ContentType is the upload's MIME
// type; its OnProgress, when set, reports the upload's progress (SPEC §13
// "Bodies").
func (s *AttachmentsService) CreateFromBody(ctx context.Context, filename string, body *RequestBody) (result *AttachmentResponse, err error) {
	op := OperationInfo{
		Service: "Attachments", Operation: "Create",
		ResourceType: "attachment", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if filename == "" {
		err = ErrUsage("filename is required")
		return nil, err
	}
	if err = body.validate(); err != nil {
		return nil, err
	}
	if body.ContentType == "" {
		err = ErrUsage("content type is required")
		return nil, err
	}

	params := &generated.CreateAttachmentParams{
		Name: filename,
	}

	reader := newRequestBodyReader(body)
	defer func() { _ = reader.Close() }()
	resp, err := s.client.parent.gen.CreateAttachmentWithBodyWithResponse(ctx, s.client.accountID, params, body.ContentType, reader)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON201 == nil {
		err = fmt.Errorf("unexpected empty response")
		return nil, err
	}

	attachment := attachmentResponseFromGenerated(*resp.JSON201)
	return &attachment, nil
}

// DirectUploadBlob describes the file a direct upload will receive.
type DirectUploadBlob struct {
	Filename    string `json:"filename"`
	ByteSize    int64  `json:"byte_size"`
	ContentType string `json:"content_type"`
}

// DirectUploadTarget is where bc3 says to send a direct upload's file: the URL
// on the host the direct upload was created on, and the headers to send. Upload
// never follows URL; it PUTs by sgid on the client's own origin (SPEC §18
// "Attachment Uploads").
type DirectUploadTarget struct {
	URL     string            `json:"url"`
	Headers map[string]string `json:"headers,omitempty"`
}

// DirectUpload is an attachment awaiting its file, as CreateDirectUpload
// answers it.
type DirectUpload struct {
	ID               int64              `json:"id"`
	AttachableSGID   string             `json:"attachable_sgid"`
	Filename         string             `json:"filename,omitempty"`
	ContentType      string             `json:"content_type,omitempty"`
	ByteSize         int64              `json:"byte_size,omitempty"`
	Previewable      *bool              `json:"previewable,omitempty"`
	PreviewStatusURL string             `json:"preview_status_url,omitempty"`
	DirectUpload     DirectUploadTarget `json:"direct_upload"`
}

func directUploadFromGenerated(g generated.CreateDirectUploadResponseContent) DirectUpload {
	return DirectUpload{
		ID:               g.Id,
		AttachableSGID:   g.AttachableSgid,
		Filename:         deref(g.Filename),
		ContentType:      deref(g.ContentType),
		ByteSize:         deref(g.ByteSize),
		Previewable:      g.Previewable,
		PreviewStatusURL: deref(g.PreviewStatusUrl),
		DirectUpload: DirectUploadTarget{
			URL:     g.DirectUpload.Url,
			Headers: map[string]string(g.DirectUpload.Headers),
		},
	}
}

// CreateDirectUpload makes an attachment awaiting its file and returns its
// attachable_sgid (one POST). Send the bytes with UploadDirectUpload, or use
// Upload, which does both.
func (s *AttachmentsService) CreateDirectUpload(ctx context.Context, blob *DirectUploadBlob) (result *DirectUpload, err error) {
	op := OperationInfo{
		Service: "Attachments", Operation: "CreateDirectUpload",
		ResourceType: "attachment", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if blob == nil {
		err = ErrUsage("direct upload blob is required")
		return nil, err
	}
	if blob.Filename == "" {
		err = ErrUsage("filename is required")
		return nil, err
	}
	if blob.ContentType == "" {
		err = ErrUsage("content type is required")
		return nil, err
	}

	body := generated.CreateDirectUploadJSONRequestBody{
		Blob: generated.DirectUploadBlob{
			Filename:    blob.Filename,
			ByteSize:    blob.ByteSize,
			ContentType: blob.ContentType,
		},
	}
	resp, err := s.client.parent.gen.CreateDirectUploadWithResponse(ctx, s.client.accountID, body)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON200 == nil {
		err = fmt.Errorf("unexpected empty response")
		return nil, err
	}
	upload := directUploadFromGenerated(*resp.JSON200)
	return &upload, nil
}

// UploadDirectUpload PUTs a direct upload's bytes to its sgid route on the
// client's own origin (one PUT). contentType is the file's MIME type. Empty
// data is a zero-byte file.
//
// It computes no Content-MD5: bc3 answers a repeat PUT to a direct upload that
// already holds its file with 204 only when the request's Content-MD5 names
// that file (403 otherwise), so a caller resending one sets the header itself,
// in the request options' Header (WithRequestOptions). Upload does this for you.
func (s *AttachmentsService) UploadDirectUpload(ctx context.Context, attachableSGID, contentType string, data []byte) error {
	if data == nil {
		data = []byte{}
	}
	return s.UploadDirectUploadFromBody(ctx, attachableSGID, BytesBody(contentType, data))
}

// UploadDirectUploadFromBody PUTs a direct upload's bytes from a RequestBody —
// bytes, a file or a stream factory — without reading it into memory. The
// body's ContentType is the file's MIME type; its OnProgress, when set,
// reports the upload's progress (SPEC §13 "Bodies").
func (s *AttachmentsService) UploadDirectUploadFromBody(ctx context.Context, attachableSGID string, body *RequestBody) (err error) {
	op := OperationInfo{
		Service: "Attachments", Operation: "UploadDirectUpload",
		ResourceType: "attachment", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if attachableSGID == "" {
		err = ErrUsage("attachable sgid is required")
		return err
	}
	if err = body.validateSource(); err != nil {
		return err
	}
	if body.ContentType == "" {
		err = ErrUsage("content type is required")
		return err
	}

	reader := newRequestBodyReader(body)
	defer func() { _ = reader.Close() }()
	resp, err := s.client.parent.gen.UploadDirectUploadWithBodyWithResponse(ctx, s.client.accountID, attachableSGID, body.ContentType, reader)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// UploadOptions are Upload's optional settings.
type UploadOptions struct {
	// Filename names the file. Defaults to the base name of a file source's
	// Path; required for a bytes or stream source.
	Filename string
	// ContentType is the file's MIME type. Defaults to the source's
	// ContentType, else the type Filename's extension names, else
	// application/octet-stream (bc3 sniffs the type itself).
	ContentType string
	// OnProgress, when set, is told how many bytes of the PUT have been sent
	// and the total. It is called at least once, with sent == total, when the
	// PUT succeeds. Defaults to the source's OnProgress.
	OnProgress func(sent, total int64)
}

// UploadedAttachment is a file Upload has sent: an attachment whose
// AttachableSGID can be embedded in rich text (see RichTextTag).
type UploadedAttachment struct {
	AttachableSGID   string `json:"attachable_sgid"`
	Filename         string `json:"filename"`
	ContentType      string `json:"content_type"`
	ByteSize         int64  `json:"byte_size"`
	Previewable      *bool  `json:"previewable,omitempty"`
	PreviewStatusURL string `json:"preview_status_url,omitempty"`
}

var attachmentAttrEscaper = strings.NewReplacer(
	"&", "&amp;",
	"<", "&lt;",
	">", "&gt;",
	"\"", "&quot;",
	"'", "&#39;",
)

// RichTextTag renders the attachment as rich text:
// <bc-attachment sgid="…"></bc-attachment>, with caption="…" when caption is
// non-empty. Attribute values are escaped for an HTML attribute.
func (a *UploadedAttachment) RichTextTag(caption string) string {
	captionAttr := ""
	if caption != "" {
		captionAttr = ` caption="` + attachmentAttrEscaper.Replace(caption) + `"`
	}
	return `<bc-attachment sgid="` + attachmentAttrEscaper.Replace(a.AttachableSGID) + `"` + captionAttr + `></bc-attachment>`
}

// The hints Upload supplies when bc3 sends none (SPEC §18 "Attachment
// Uploads"), word for word in every SDK.
const (
	uploadStorageLimitHint = "The account has reached its storage limit. Free up space or upgrade before uploading."
	uploadNotFoundHint     = "This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. Start a new upload."
	uploadForbiddenHint    = "This direct upload already holds a file, or you can't upload to it. Start a new upload."
)

// withUploadHint sets hint on err when it is a *Error of the given status
// carrying no hint of its own, keeping its code.
func withUploadHint(err error, status int, hint string) error {
	var apiErr *Error
	if errors.As(err, &apiErr) && apiErr.HTTPStatus == status && apiErr.Hint == "" {
		apiErr.Hint = hint
	}
	return err
}

// Upload sends a file as an attachment: CreateDirectUpload, then
// UploadDirectUpload for the sgid the create answered, PUT on the client's own
// origin (never the create's direct_upload.url). Request options in ctx
// (WithRequestOptions) reach both requests, and hooks see each under its own
// operation.
//
// source is a RequestBody: BytesBody, FileBody, or StreamBody with a known
// length; a stream of unknown length is a usage error before any request.
// Zero bytes is a file like any other: send it as BytesBody (nil or empty) or
// an empty file. A stream's Length of 0 means unknown, so a zero-length stream
// is refused like any other of unknown length, without being opened. The body
// is not modified. The PUT resends from byte zero on a retry, which a
// file or a stream factory supports.
//
// The PUT carries Content-MD5 (RFC 1864), hashed from the source before the
// create, so a source that cannot be read fails before anything is staged; the
// hash reads the file or calls Open once more, and reports no progress. bc3
// answers a repeat PUT 204 only when its Content-MD5 names the file it stored,
// which is what makes the retry (and a caller's resend after a lost answer)
// safe. Every RequestBody source can be read again (Open must yield the same
// bytes on each call), so every upload carries it. The header goes only to the
// PUT, on a copy of ctx's request options with any caller Content-MD5
// replaced; the create gets ctx's options as they are.
func (s *AttachmentsService) Upload(ctx context.Context, source *RequestBody, opts *UploadOptions) (*UploadedAttachment, error) {
	if opts == nil {
		opts = &UploadOptions{}
	}
	if err := source.validateSource(); err != nil {
		return nil, err
	}

	body := *source
	filename := opts.Filename
	if filename == "" && body.Path != "" {
		filename = filepath.Base(body.Path)
	}
	if filename == "" {
		return nil, ErrUsage("filename is required for a bytes or stream upload")
	}

	var size int64
	switch {
	case body.Bytes != nil:
		size = int64(len(body.Bytes))
	case body.Path != "":
		info, err := os.Stat(body.Path)
		if err != nil {
			return nil, err
		}
		if info.IsDir() {
			return nil, ErrUsage("upload path is a directory")
		}
		size = info.Size()
	case body.Length > 0:
		size = body.Length
	default:
		return nil, ErrUsage("a stream upload needs its exact length")
	}
	body.Length = size
	if size == 0 {
		// Sent as empty bytes, so the PUT carries Content-Length: 0 rather
		// than an empty chunked body.
		body.Bytes, body.Path, body.Open = []byte{}, "", nil
	}

	contentType := opts.ContentType
	if contentType == "" {
		contentType = body.ContentType
	}
	if contentType == "" {
		contentType = contentTypeForFilename(filename)
	}
	body.ContentType = contentType

	onProgress := opts.OnProgress
	if onProgress == nil {
		onProgress = source.OnProgress
	}
	var lastSent int64 = -1
	if onProgress != nil {
		body.OnProgress = func(sent, total int64) {
			lastSent = sent
			onProgress(sent, total)
		}
	}

	// Hashed before the create, once per upload, from the source itself.
	contentMD5, err := requestBodyContentMD5(&body)
	if err != nil {
		return nil, err
	}

	created, err := s.CreateDirectUpload(ctx, &DirectUploadBlob{
		Filename:    filename,
		ByteSize:    size,
		ContentType: contentType,
	})
	if err != nil {
		return nil, withUploadHint(err, http.StatusInsufficientStorage, uploadStorageLimitHint)
	}
	if created.AttachableSGID == "" {
		return nil, ErrAPI(http.StatusOK, "direct upload response has no attachable_sgid")
	}

	if err := s.UploadDirectUploadFromBody(withContentMD5(ctx, contentMD5), created.AttachableSGID, &body); err != nil {
		err = withUploadHint(err, http.StatusNotFound, uploadNotFoundHint)
		return nil, withUploadHint(err, http.StatusForbidden, uploadForbiddenHint)
	}
	if onProgress != nil && lastSent != size {
		onProgress(size, size)
	}

	return &UploadedAttachment{
		AttachableSGID:   created.AttachableSGID,
		Filename:         firstNonEmpty(created.Filename, filename),
		ContentType:      firstNonEmpty(created.ContentType, contentType),
		ByteSize:         firstPositive(created.ByteSize, size),
		Previewable:      created.Previewable,
		PreviewStatusURL: created.PreviewStatusURL,
	}, nil
}

// contentMD5 is the Content-MD5 (RFC 1864) of what r yields: the padded
// standard base64 of its 16-byte MD5, computed as r is read.
func contentMD5(r io.Reader) (string, error) {
	h := md5.New() //nolint:gosec // a checksum, not security
	if _, err := io.Copy(h, r); err != nil {
		return "", err
	}
	return base64.StdEncoding.EncodeToString(h.Sum(nil)), nil
}

// requestBodyContentMD5 hashes body's source from its start, without its
// OnProgress, so the hashing pass reports nothing.
func requestBodyContentMD5(body *RequestBody) (string, error) {
	quiet := *body
	quiet.OnProgress = nil
	rc, err := quiet.Reader()
	if err != nil {
		return "", err
	}
	defer func() { _ = rc.Close() }()
	return contentMD5(rc)
}

// withContentMD5 is ctx carrying a copy of its request options whose Header
// has Content-MD5 set, after dropping any header of that name in whatever
// case. ctx's own options are not changed.
func withContentMD5(ctx context.Context, value string) context.Context {
	opts, _ := RequestOptionsFromContext(ctx)
	header := make(http.Header, len(opts.Header)+1)
	for name, values := range opts.Header {
		if !strings.EqualFold(name, "Content-MD5") {
			header[name] = values
		}
	}
	header.Set("Content-MD5", value)
	opts.Header = header
	return WithRequestOptions(ctx, opts)
}

// contentTypeForFilename is the MIME type filename's extension names, without
// parameters, else application/octet-stream.
func contentTypeForFilename(filename string) string {
	if t := mime.TypeByExtension(filepath.Ext(filename)); t != "" {
		if mediaType, _, err := mime.ParseMediaType(t); err == nil {
			return mediaType
		}
	}
	return "application/octet-stream"
}

func firstPositive(a, b int64) int64 {
	if a > 0 {
		return a
	}
	return b
}
