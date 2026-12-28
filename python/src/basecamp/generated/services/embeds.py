# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class EmbedsService(BaseService):
    def create(self, *, url: str, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Create an embed for a URL, or return the one Basecamp already has for it.

        Answers `200 OK` with the embed either way. A new embed's status is
        `pending`; get it about once a second until its status is `active` or
        `not_found`.

        Answers `422` (`{"error": "Basecamp can't embed this URL. Link to it
        instead."}`) for a URL no provider embeds. Past 100 new embeds in an hour,
        creating another answers `429` (`{"error": "Too many new embeds. Try again
        later."}`) with no Retry-After; asking for an embed Basecamp already has
        still works. That 429 is a verdict for the rest of the hour, not
        throttling, so this operation declares `retryOn: [503]` and the 429
        surfaces on the first attempt.

        Args:
            url: The URL of the content to embed.
        """
        return self._request(
            OperationInfo(service="embeds", operation="create", is_mutation=True),
            "POST",
            "/embeds.json",
            json_body=self._compact(url=url),
            operation="CreateEmbed",
            request_options=request_options,
        )

    def get(self, *, sgid: str, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get an embed by its sgid.

        Answers `404 Not Found` for an sgid that does not name an embed.

        Args:
            sgid: An embed's signed global id, an opaque string.
        """
        return self._request(
            OperationInfo(service="embeds", operation="get", is_mutation=False),
            "GET",
            f"/embeds/{self._path_segment(sgid)}.json",
            operation="GetEmbed",
            request_options=request_options,
        )

    def create_link_preview(self, *, url: str, request_options: RequestOptions | None = None) -> dict[str, Any] | None:
        """Get a web page's title, description and picture, or nothing if it has none.

        To show a pasted link as a card. A page has no preview when it can't be
        read, or gives no title or no description. For content that plays in place,
        such as a video, see CreateEmbed.

        Past 50 previews in an hour, asking for another answers `429` with no
        Retry-After. That is a verdict for the rest of the hour, not throttling, so
        this operation declares `retryOn: [503]` and the 429 surfaces on the first
        attempt.

        Args:
            url: The address of the page.
        """
        return self._request(
            OperationInfo(service="embeds", operation="create_link_preview", is_mutation=True),
            "POST",
            "/unfurl_link.json",
            json_body=self._compact(url=url),
            operation="CreateLinkPreview",
            request_options=request_options,
            may_be_empty=True,
        )


class AsyncEmbedsService(AsyncBaseService):
    async def create(self, *, url: str, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Create an embed for a URL, or return the one Basecamp already has for it.

        Answers `200 OK` with the embed either way. A new embed's status is
        `pending`; get it about once a second until its status is `active` or
        `not_found`.

        Answers `422` (`{"error": "Basecamp can't embed this URL. Link to it
        instead."}`) for a URL no provider embeds. Past 100 new embeds in an hour,
        creating another answers `429` (`{"error": "Too many new embeds. Try again
        later."}`) with no Retry-After; asking for an embed Basecamp already has
        still works. That 429 is a verdict for the rest of the hour, not
        throttling, so this operation declares `retryOn: [503]` and the 429
        surfaces on the first attempt.

        Args:
            url: The URL of the content to embed.
        """
        return await self._request(
            OperationInfo(service="embeds", operation="create", is_mutation=True),
            "POST",
            "/embeds.json",
            json_body=self._compact(url=url),
            operation="CreateEmbed",
            request_options=request_options,
        )

    async def get(self, *, sgid: str, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get an embed by its sgid.

        Answers `404 Not Found` for an sgid that does not name an embed.

        Args:
            sgid: An embed's signed global id, an opaque string.
        """
        return await self._request(
            OperationInfo(service="embeds", operation="get", is_mutation=False),
            "GET",
            f"/embeds/{self._path_segment(sgid)}.json",
            operation="GetEmbed",
            request_options=request_options,
        )

    async def create_link_preview(
        self, *, url: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any] | None:
        """Get a web page's title, description and picture, or nothing if it has none.

        To show a pasted link as a card. A page has no preview when it can't be
        read, or gives no title or no description. For content that plays in place,
        such as a video, see CreateEmbed.

        Past 50 previews in an hour, asking for another answers `429` with no
        Retry-After. That is a verdict for the rest of the hour, not throttling, so
        this operation declares `retryOn: [503]` and the 429 surfaces on the first
        attempt.

        Args:
            url: The address of the page.
        """
        return await self._request(
            OperationInfo(service="embeds", operation="create_link_preview", is_mutation=True),
            "POST",
            "/unfurl_link.json",
            json_body=self._compact(url=url),
            operation="CreateLinkPreview",
            request_options=request_options,
            may_be_empty=True,
        )
