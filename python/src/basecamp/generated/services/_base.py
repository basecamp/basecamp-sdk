from __future__ import annotations

import time
from typing import TYPE_CHECKING, Any
from urllib.parse import quote

from basecamp import _consistency, _security
from basecamp._decoding import decoded_array, decoded_envelope_array, decoded_object
from basecamp._pagination import (
    require_unless_continuation,
    ListMeta,
    ListResult,
    Page,
    answered_url,
    first_page_params,
    next_page_url,
    parse_next_link,
    parse_optional_total_count,
    parse_total_count,
    selects_single_page,
    validate_continuation,
)
from basecamp._links import validate_link as _validate_link
from basecamp.errors import ApiError, UsageError

# Normalizes Person-shaped objects in API responses: the BC3 API conflates real
# Person records (numeric id) with system actors like LocalPerson (symbolic id:
# "basecamp", "campfire"), and serializes person ids as strings in some payloads.
#
# Imported rather than written here, and the WALK is imported, not just the id
# rule. Both halves used to be copied into this file and its async twin, and a
# copy drifts: which people the walk finds (an object carrying `personable_type`,
# AND the `creator`/`participants` of any object, at any depth) is as much of the
# reference's behaviour as what it does when it finds one. Both of Go's passes,
# the grammar, and why the two files must not hold their own versions are all
# documented at `basecamp._person_id.normalize_person_ids`.
from basecamp._person_id import normalize_person_ids as _normalize_person_ids
from basecamp._person_id import embedded_people_url as _embedded_people_url

# Then Go's typed decode of `Person.id` (`types.FlexibleInt64`), at exactly the
# sites the generator derived for this operation, on the same body. Documented
# at `basecamp._person_id.decode_person_id_sites`.
from basecamp._person_id import decode_person_id_sites as _decode_person_id_sites
from basecamp.generated.services._person_id_sites import PERSON_ID_SITES as _PERSON_ID_SITES
from basecamp.hooks import OperationInfo, OperationResult, safe_hook
from basecamp.request_options import RequestOptions
from basecamp.executor import RequestBody

if TYPE_CHECKING:
    pass


def _embedded_people(response: object) -> bool:
    """Whether ``response`` answered one of the reference's two positional
    normalization surfaces (gauges, notifications). Read off the request URL the
    response actually answered, so a followed pagination page is judged by the
    page it fetched. See ``basecamp._person_id.EMBEDDED_PEOPLE_PATHS``."""
    # `httpx.Response.request` RAISES `RuntimeError` when the response was built
    # without one, rather than being absent, so `getattr`'s default never fires
    # for it. A response with no request has no URL to judge, which is "not a
    # reference surface".
    try:
        request = response.request  # type: ignore[attr-defined]
    except (AttributeError, RuntimeError):
        return False
    url = getattr(request, "url", None)
    return _embedded_people_url(str(url)) if url is not None else False


def _raw_payload(
    content: bytes | None, content_type: str | None, body: RequestBody | None
) -> tuple[bytes | RequestBody, str]:
    """Resolve a raw upload's ``content=``/``body=`` pair (SPEC section 13 "Bodies").

    Exactly one is given. Bytes need ``content_type``; a RequestBody carries its
    own, and a ``content_type`` given beside it must agree with it.
    """
    if (content is None) == (body is None):
        raise UsageError("pass exactly one of content= (bytes) or body= (a RequestBody)")
    if body is not None:
        if not isinstance(body, RequestBody):
            raise UsageError(f"body must be a RequestBody, got {type(body).__name__}")
        if content_type is not None and body.content_type is not None and content_type != body.content_type:
            raise UsageError("content_type disagrees with the RequestBody's content_type")
        resolved = content_type or body.content_type
        if not resolved:
            raise UsageError("a RequestBody upload needs a content_type")
        return body, resolved
    if not content_type:
        raise UsageError("content_type is required with content=")
    return content, content_type  # type: ignore[return-value]


class BaseService:
    """Base class for sync service classes."""

    def __init__(self, client) -> None:
        self._client = client
        self._account_id = client.account_id
        self._hooks = client.hooks

    def _request(
        self,
        info: OperationInfo,
        method: str,
        path: str,
        *,
        json_body: dict | None = None,
        params: dict | None = None,
        operation: str | None = None,
        request_options: RequestOptions | None = None,
        may_be_empty: bool = False,
    ) -> dict:
        start = time.monotonic()
        safe_hook(self._hooks.on_operation_start, info)
        try:
            if method == "GET":
                response = self._client.http.get(
                    self._client.account_path(path),
                    params=params,
                    operation=operation,
                    info=info,
                    request_options=request_options,
                )
            elif method == "POST":
                response = self._client.http.post(
                    self._client.account_path(path),
                    json_body=json_body,
                    operation=operation,
                    info=info,
                    request_options=request_options,
                )
            elif method == "PUT":
                response = self._client.http.put(
                    self._client.account_path(path),
                    json_body=json_body,
                    operation=operation,
                    info=info,
                    request_options=request_options,
                )
            elif method == "DELETE":
                response = self._client.http.delete(
                    self._client.account_path(path), operation=operation, info=info, request_options=request_options
                )
            else:
                raise ValueError(f"Unsupported method: {method}")
            try:
                result = None if may_be_empty and not response.content else response.json()
                _normalize_person_ids(result, embedded_people=_embedded_people(response))
                _decode_person_id_sites(result, _PERSON_ID_SITES, operation)
            except Exception as e:
                # SPEC section 13: a keyed create's answer that fails to decode
                # carries the key its request sent, keeping its type.
                _consistency.carry_key(e, response)
                raise
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms))
            return result
        except BaseException as e:  # cancellation and interrupts end the operation too
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms, error=e))
            raise

    def _request_list(
        self,
        info: OperationInfo,
        path: str,
        *,
        params: dict | None = None,
        operation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Fetch a complete, unpaginated array in a single request.

        Unlike ``_request_paginated`` this never follows ``Link`` headers: the
        endpoint returns the whole collection at once (e.g. the overdue todo/card
        feeds, sorted oldest-first). Matches the plain full-array decode the other
        SDKs use for these routes.
        """
        start = time.monotonic()
        safe_hook(self._hooks.on_operation_start, info)
        try:
            response = self._client.http.get(
                self._client.account_path(path),
                params=params,
                operation=operation,
                info=info,
                request_options=request_options,
            )
            _security.check_body_size(response.content, _security.MAX_RESPONSE_BODY_BYTES)
            try:
                body = response.json()
            except Exception as e:
                raise ApiError(f"Failed to parse list response: {_security.truncate(str(e))}") from e

            items = decoded_array(body, "the list response body")
            _normalize_person_ids(items, embedded_people=_embedded_people(response))
            _decode_person_id_sites(items, _PERSON_ID_SITES, operation)
            # Unpaginated feeds return the whole collection in a single response,
            # so the total count is simply the array length. This is authoritative
            # regardless of X-Total-Count (absent, present-and-equal, or present-
            # but-invalid), which is why we do not consult the header here.
            total_count = len(items)
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms))
            return ListResult(items, ListMeta(total_count=total_count, truncated=False))
        except BaseException as e:  # cancellation and interrupts end the operation too
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms, error=e))
            raise

    def _request_void(
        self,
        info: OperationInfo,
        method: str,
        path: str,
        *,
        json_body: dict | None = None,
        params: dict | None = None,
        operation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        if params is not None and method != "DELETE":
            raise ValueError(f"query parameters on a void {method} are not supported")
        start = time.monotonic()
        safe_hook(self._hooks.on_operation_start, info)
        try:
            if method == "POST":
                self._client.http.post(
                    self._client.account_path(path),
                    json_body=json_body,
                    operation=operation,
                    info=info,
                    request_options=request_options,
                )
            elif method == "PUT":
                self._client.http.put(
                    self._client.account_path(path),
                    json_body=json_body,
                    operation=operation,
                    info=info,
                    request_options=request_options,
                )
            elif method == "DELETE":
                self._client.http.delete(
                    self._client.account_path(path),
                    params=params,
                    operation=operation,
                    info=info,
                    request_options=request_options,
                )
            else:
                raise ValueError(f"Unsupported method: {method}")
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms))
        except BaseException as e:  # cancellation and interrupts end the operation too
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms, error=e))
            raise

    def _request_multipart_void(
        self,
        info: OperationInfo,
        method: str,
        path: str,
        *,
        field: str,
        content: bytes,
        filename: str,
        content_type: str,
        params: dict | None = None,
        operation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        start = time.monotonic()
        safe_hook(self._hooks.on_operation_start, info)
        try:
            self._client.http.request_multipart(
                method,
                self._client.account_path(path),
                field=field,
                content=content,
                filename=filename,
                content_type=content_type,
                params=params,
                operation=operation,
                info=info,
                request_options=request_options,
            )
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms))
        except BaseException as e:  # cancellation and interrupts end the operation too
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms, error=e))
            raise

    def _request_raw(
        self,
        info: OperationInfo,
        path: str,
        *,
        content: bytes | None = None,
        content_type: str | None = None,
        body: RequestBody | None = None,
        params: dict | None = None,
        operation: str | None = None,
        request_options: RequestOptions | None = None,
        method: str = "POST",
    ) -> dict:
        start = time.monotonic()
        safe_hook(self._hooks.on_operation_start, info)
        try:
            payload, payload_type = _raw_payload(content, content_type, body)
            response = self._client.http.post_raw(
                self._client.account_path(path),
                content=payload,
                content_type=payload_type,
                params=params,
                operation=operation,
                info=info,
                request_options=request_options,
                method=method,
            )
            try:
                result = response.json()
                _normalize_person_ids(result, embedded_people=_embedded_people(response))
                _decode_person_id_sites(result, _PERSON_ID_SITES, operation)
            except Exception as e:
                # SPEC section 13: a keyed create's answer that fails to decode
                # carries the key its request sent, keeping its type.
                _consistency.carry_key(e, response)
                raise
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms))
            return result
        except BaseException as e:  # cancellation and interrupts end the operation too
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms, error=e))
            raise

    def _request_raw_void(
        self,
        info: OperationInfo,
        method: str,
        path: str,
        *,
        content: bytes | None = None,
        content_type: str | None = None,
        body: RequestBody | None = None,
        params: dict | None = None,
        operation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """A raw-body upload whose answer carries no body (a 204), e.g. a PUT of a file."""
        start = time.monotonic()
        safe_hook(self._hooks.on_operation_start, info)
        try:
            payload, payload_type = _raw_payload(content, content_type, body)
            self._client.http.post_raw(
                self._client.account_path(path),
                content=payload,
                content_type=payload_type,
                params=params,
                operation=operation,
                info=info,
                request_options=request_options,
                method=method,
            )
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms))
        except BaseException as e:  # cancellation and interrupts end the operation too
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms, error=e))
            raise

    def _request_paginated(
        self,
        info: OperationInfo,
        path: str,
        *,
        params: dict | None = None,
        max_items: int | None = None,
        operation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        start = time.monotonic()
        safe_hook(self._hooks.on_operation_start, info)
        try:
            result = self._paginate(
                path,
                params=params,
                max_items=max_items,
                operation=operation,
                info=info,
                request_options=request_options,
            )
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms))
            return result
        except BaseException as e:  # cancellation and interrupts end the operation too
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms, error=e))
            raise

    def _request_paginated_key(
        self,
        info: OperationInfo,
        path: str,
        key: str,
        *,
        params: dict | None = None,
        max_items: int | None = None,
        operation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        start = time.monotonic()
        safe_hook(self._hooks.on_operation_start, info)
        try:
            result = self._paginate_key(
                path,
                key,
                params=params,
                max_items=max_items,
                operation=operation,
                info=info,
                request_options=request_options,
            )
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms))
            return result
        except BaseException as e:  # cancellation and interrupts end the operation too
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms, error=e))
            raise

    def _request_paginated_wrapped(
        self,
        info: OperationInfo,
        path: str,
        key: str,
        *,
        params: dict | None = None,
        max_items: int | None = None,
        operation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict:
        start = time.monotonic()
        safe_hook(self._hooks.on_operation_start, info)
        try:
            result = self._paginate_wrapped(
                path,
                key,
                params=params,
                max_items=max_items,
                operation=operation,
                info=info,
                request_options=request_options,
            )
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms))
            return result
        except BaseException as e:  # cancellation and interrupts end the operation too
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms, error=e))
            raise

    def _require_unless_continuation(self, continuation: str | None, **required: object) -> None:
        require_unless_continuation(continuation, **required)

    def _first_page_url(self, path: str) -> str:
        """The absolute URL of a list's first page: the request a walk and its page read share."""
        return self._client.http._build_url(self._client.account_path(path))

    def _get_page(
        self,
        url: str,
        *,
        params: dict | None = None,
        operation: str | None = None,
        info: OperationInfo | None = None,
        request_options: RequestOptions | None = None,
    ) -> Any:
        """GET one page of a link-paginated list, size-checked: every page request a walk or page read sends."""
        response = self._client.http.get(
            url, params=params, operation=operation, info=info, request_options=request_options
        )
        _security.check_body_size(response.content, _security.MAX_RESPONSE_BODY_BYTES)
        return response

    def _read_page(
        self,
        path: str,
        *,
        params: dict | None,
        continuation: str | None,
        operation: str | None,
        info: OperationInfo | None = None,
        request_options: RequestOptions | None = None,
    ) -> tuple[Any, str, bool, Any]:
        """Send the one request of a page read (SPEC section 8, Single-Page Reads).

        No continuation: the walk's own first request, ``params`` included (a
        positive ``page`` starts the reads there; any other ``page`` pins
        nothing and is not sent). A continuation: validated
        against the configured origin before anything is sent, then fetched
        verbatim with ``params`` ignored, since it already carries the query of
        the walk it continues.

        Returns the response, the URL it answered, whether it was a followed
        (continuation) page, and the parsed, person-normalized body.
        """
        if continuation:
            validate_continuation(continuation, self._client.config.base_url, self._first_page_url(path))
            url, params = continuation, None
        else:
            url = self._first_page_url(path)
            params = first_page_params(params)
        response = self._get_page(url, params=params, operation=operation, info=info, request_options=request_options)
        try:
            body = response.json()
            _normalize_person_ids(body, embedded_people=_embedded_people(response))
        except Exception as e:
            raise ApiError(f"Failed to parse paginated response: {_security.truncate(str(e))}") from e
        return response, url, bool(continuation), body

    def _request_page(
        self,
        info: OperationInfo,
        path: str,
        *,
        params: dict | None = None,
        continuation: str | None = None,
        operation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """One page of a bare-array link-paginated list: exactly one request, no Link following."""
        start = time.monotonic()
        safe_hook(self._hooks.on_operation_start, info)
        try:
            response, url, followed, body = self._read_page(
                path,
                params=params,
                continuation=continuation,
                operation=operation,
                info=info,
                request_options=request_options,
            )
            items = decoded_array(body, "the paginated response body")
            _decode_person_id_sites(items, _PERSON_ID_SITES, operation, followed_page=followed)
            result: Page[Any] = Page(
                items=items,
                next=next_page_url(response.headers.get("link"), answered_url(response, url), url),
                total_count=parse_optional_total_count(dict(response.headers)),
            )
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms))
            return result
        except Exception as e:
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms, error=e))
            raise

    def _request_page_wrapped(
        self,
        info: OperationInfo,
        path: str,
        key: str,
        *,
        params: dict | None = None,
        continuation: str | None = None,
        operation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict:
        """One page of a wrapped link-paginated list: this response's wrapper fields, ``key`` as a Page."""
        start = time.monotonic()
        safe_hook(self._hooks.on_operation_start, info)
        try:
            response, url, followed, body = self._read_page(
                path,
                params=params,
                continuation=continuation,
                operation=operation,
                info=info,
                request_options=request_options,
            )
            # The whole body is decoded, followed page or not: unlike a walk,
            # which keeps page 1's wrapper, a page read returns THIS response's
            # wrapper fields.
            _decode_person_id_sites(body, _PERSON_ID_SITES, operation, followed_page=followed)
            data = decoded_object(body, "the paginated response body")
            wrapper = {k: v for k, v in data.items() if k != key}
            wrapper[key] = Page(
                items=list(decoded_envelope_array(data, key, f"the {key!r} list")),
                next=next_page_url(response.headers.get("link"), answered_url(response, url), url),
                total_count=parse_optional_total_count(dict(response.headers)),
            )
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms))
            return wrapper
        except Exception as e:
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self._hooks.on_operation_end, info, OperationResult(duration_ms=duration_ms, error=e))
            raise

    def _paginate(
        self,
        path: str,
        *,
        params: dict | None = None,
        max_items: int | None = None,
        operation: str | None = None,
        info: OperationInfo | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        if max_items is not None and max_items <= 0:
            max_items = None  # Non-positive caps disable the cap, matching the other SDKs.
        base_url = self._first_page_url(path)
        url = base_url
        all_items: list = []
        total_count = 0
        truncated = False

        for page in range(1, self._client.config.max_pages + 1):
            safe_hook(self._hooks.on_paginate, url, page)
            response = self._get_page(
                url,
                params=first_page_params(params) if page == 1 else None,
                operation=operation,
                info=info,
                request_options=request_options,
            )

            if page == 1:
                total_count = parse_total_count(dict(response.headers))

            try:
                items = response.json()
                _normalize_person_ids(items, embedded_people=_embedded_people(response))
            except Exception as e:
                raise ApiError(f"Failed to parse paginated response (page {page}): {_security.truncate(str(e))}") from e

            page_items = decoded_array(items, f"the paginated response body (page {page})")
            # Page 1 is Go's `Parse<Op>Response`, decoded whole. A followed page
            # is raw items trimmed to the cap before any is decoded
            # (`client.go:604-631`), so an item past the cap is never read.
            kept = page_items if page == 1 or not max_items else page_items[: max_items - len(all_items)]
            _decode_person_id_sites(kept, _PERSON_ID_SITES, operation, followed_page=page > 1)
            all_items.extend(page_items)

            # SPEC section 8: a positive `page` selects exactly that page. The
            # follow loop stops here after a single request; a next link still
            # means more items existed, which is what `truncated` reports.
            if selects_single_page(params):
                truncated = (max_items is not None and len(all_items) > max_items) or (
                    parse_next_link(response.headers.get("link")) is not None
                )
                if max_items:
                    all_items = all_items[:max_items]
                break

            if max_items and len(all_items) >= max_items:
                truncated = len(all_items) > max_items or parse_next_link(response.headers.get("link")) is not None
                all_items = all_items[:max_items]
                break

            next_url = next_page_url(response.headers.get("link"), answered_url(response, url), url)
            if not next_url:
                break

            url = next_url
        else:
            truncated = True

        return ListResult(all_items, ListMeta(total_count=total_count, truncated=truncated))

    def _paginate_key(
        self,
        path: str,
        key: str,
        *,
        params: dict | None = None,
        max_items: int | None = None,
        operation: str | None = None,
        info: OperationInfo | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        if max_items is not None and max_items <= 0:
            max_items = None  # Non-positive caps disable the cap, matching the other SDKs.
        base_url = self._first_page_url(path)
        url = base_url
        all_items: list = []
        total_count = 0
        truncated = False

        for page in range(1, self._client.config.max_pages + 1):
            safe_hook(self._hooks.on_paginate, url, page)
            response = self._get_page(
                url,
                params=first_page_params(params) if page == 1 else None,
                operation=operation,
                info=info,
                request_options=request_options,
            )

            if page == 1:
                total_count = parse_total_count(dict(response.headers))

            try:
                data = response.json()
                _normalize_person_ids(data, embedded_people=_embedded_people(response))
            except Exception as e:
                raise ApiError(f"Failed to parse paginated response (page {page}): {_security.truncate(str(e))}") from e
            # A followed page reads only its items (see `_paginate_wrapped`).
            _decode_person_id_sites(
                data, _PERSON_ID_SITES, operation, followed_page=page > 1, only_under=key if page > 1 else None
            )

            envelope = decoded_object(data, f"the paginated response body (page {page})")
            all_items.extend(decoded_envelope_array(envelope, key, f"the {key!r} list (page {page})"))

            # SPEC section 8: a positive `page` selects exactly that page. The
            # follow loop stops here after a single request; a next link still
            # means more items existed, which is what `truncated` reports.
            if selects_single_page(params):
                truncated = (max_items is not None and len(all_items) > max_items) or (
                    parse_next_link(response.headers.get("link")) is not None
                )
                if max_items:
                    all_items = all_items[:max_items]
                break

            if max_items and len(all_items) >= max_items:
                truncated = len(all_items) > max_items or parse_next_link(response.headers.get("link")) is not None
                all_items = all_items[:max_items]
                break

            next_url = next_page_url(response.headers.get("link"), answered_url(response, url), url)
            if not next_url:
                break

            url = next_url
        else:
            truncated = True

        return ListResult(all_items, ListMeta(total_count=total_count, truncated=truncated))

    def _paginate_wrapped(
        self,
        path: str,
        key: str,
        *,
        params: dict | None = None,
        max_items: int | None = None,
        operation: str | None = None,
        info: OperationInfo | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict:
        if max_items is not None and max_items <= 0:
            max_items = None  # Non-positive caps disable the cap, matching the other SDKs.
        base_url = self._first_page_url(path)

        safe_hook(self._hooks.on_paginate, base_url, 1)
        first_response = self._get_page(
            base_url, params=first_page_params(params), operation=operation, info=info, request_options=request_options
        )

        total_count = parse_total_count(dict(first_response.headers))

        try:
            first_data = first_response.json()
            _normalize_person_ids(first_data, embedded_people=_embedded_people(first_response))
        except Exception as e:
            raise ApiError(f"Failed to parse paginated response (page 1): {_security.truncate(str(e))}") from e
        _decode_person_id_sites(first_data, _PERSON_ID_SITES, operation)

        first_data = decoded_object(first_data, "the paginated response body (page 1)")
        wrapper = {k: v for k, v in first_data.items() if k != key}
        all_items = list(decoded_envelope_array(first_data, key, f"the {key!r} list (page 1)"))

        link_header = first_response.headers.get("link")
        answered = answered_url(first_response, base_url)
        next_link = parse_next_link(link_header)
        url = base_url
        page = 1

        # SPEC section 8: a positive `page` selects exactly that page, so the
        # follow loop never runs and `truncated` below reports the next link
        # this call deliberately did not follow.
        single_page = selects_single_page(params)

        while not single_page and next_link and page < self._client.config.max_pages:
            if max_items and len(all_items) >= max_items:
                break

            page += 1
            next_url = next_page_url(link_header, answered, url)
            if next_url is None:
                break

            safe_hook(self._hooks.on_paginate, next_url, page)
            response = self._get_page(next_url, operation=operation, info=info, request_options=request_options)

            try:
                data = response.json()
                _normalize_person_ids(data, embedded_people=_embedded_people(response))
            except Exception as e:
                raise ApiError(f"Failed to parse paginated response (page {page}): {_security.truncate(str(e))}") from e
            # Go reads a followed page as `struct{ Events []json.RawMessage }` and
            # decodes every event before trimming, never the page's other members
            # (`timeline.go:444-457`): only the sites under the items key.
            _decode_person_id_sites(data, _PERSON_ID_SITES, operation, followed_page=True, only_under=key)

            envelope = decoded_object(data, f"the paginated response body (page {page})")
            all_items.extend(decoded_envelope_array(envelope, key, f"the {key!r} list (page {page})"))
            link_header = response.headers.get("link")
            answered = answered_url(response, next_url)
            next_link = parse_next_link(link_header)
            url = next_url

        truncated = next_link is not None
        if max_items and len(all_items) >= max_items:
            truncated = len(all_items) > max_items or next_link is not None
            all_items = all_items[:max_items]

        wrapper[key] = ListResult(all_items, ListMeta(total_count=total_count, truncated=truncated))
        return wrapper

    def _link_url(self, link: object, *, kind: str, path_suffix: str) -> str:
        """Validate a server-provided link for a link sibling (SPEC section 24).

        Returns the URL to send, the link itself (moved onto the configured
        origin when Basecamp wrote it on a web origin); raises ``UsageError``
        before any request and before the operation's hooks otherwise. The
        sibling then sends it through the same ``_request``/``_request_void``
        path its id-addressed method uses: an absolute URL passes
        ``account_path`` untouched.
        """
        return _validate_link(
            link,
            kind=kind,
            path_suffix=path_suffix,
            base_url=self._client.config.base_url,
            account_id=self._client.account_id,
            web_origins=self._client.config.web_origins,
            development_hosts=self._client.config.development_http_hosts,
        )

    def _compact(self, **kwargs: Any) -> dict:
        return {k: v for k, v in kwargs.items() if v is not None}

    @staticmethod
    def _path_segment(value: object) -> str:
        return quote(str(value), safe="")

    def _bucket_path(self, project_id: int | str, path: str) -> str:
        return f"/buckets/{project_id}{path}"
