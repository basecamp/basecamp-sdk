# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions
from basecamp.generated.types import SubscriptionLink


class SubscriptionsService(BaseService):
    def get(
        self, *, recording_id: int, page: int | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get subscription information for a recording.
        `count` is everyone who is subscribed; `subscribers` holds up to 50 of
        them, and `page` reads the rest.

        Args:
            recording_id: The recording id.
            page: Which page of `subscribers` to read, 50 to a page. Defaults to 1. A page past the
                last one has none.
        """
        return self._request(
            OperationInfo(service="subscriptions", operation="get", is_mutation=False, resource_id=recording_id),
            "GET",
            f"/recordings/{recording_id}/subscription.json",
            params=self._compact(page=page),
            operation="GetSubscription",
            request_options=request_options,
        )

    def get_by_link(self, link: SubscriptionLink, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get subscription information for a recording.
        `count` is everyone who is subscribed; `subscribers` holds up to 50 of
        them, and `page` reads the rest.

        Sent to a server-provided Subscription link rather than built from ids: the same
        request ``get`` makes, to the link's URL verbatim (SPEC section 24). The link
        must be an absolute URL on the configured origin (a link Basecamp wrote on its
        app host is moved onto it), in this client's account, ending in
        ``subscription``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Subscription link, as received or rebuilt with ``SubscriptionLink(url)``.
        """
        url = self._link_url(link, kind="Subscription", path_suffix="subscription")
        return self._request(
            OperationInfo(service="subscriptions", operation="get", is_mutation=False),
            "GET",
            url,
            operation="GetSubscription",
            request_options=request_options,
        )

    def subscribe(self, *, recording_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Subscribe the current user to a recording.

        Args:
            recording_id: The recording id.
        """
        return self._request(
            OperationInfo(service="subscriptions", operation="subscribe", is_mutation=True, resource_id=recording_id),
            "POST",
            f"/recordings/{recording_id}/subscription.json",
            operation="Subscribe",
            request_options=request_options,
        )

    def subscribe_by_link(
        self, link: SubscriptionLink, *, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Subscribe the current user to a recording.

        Sent to a server-provided Subscription link rather than built from ids: the same
        request ``subscribe`` makes, to the link's URL verbatim (SPEC section 24). The
        link must be an absolute URL on the configured origin (a link Basecamp wrote on
        its app host is moved onto it), in this client's account, ending in
        ``subscription``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Subscription link, as received or rebuilt with ``SubscriptionLink(url)``.
        """
        url = self._link_url(link, kind="Subscription", path_suffix="subscription")
        return self._request(
            OperationInfo(service="subscriptions", operation="subscribe", is_mutation=True),
            "POST",
            url,
            operation="Subscribe",
            request_options=request_options,
        )

    def update(
        self,
        *,
        recording_id: int,
        subscriptions: list[int] | None = None,
        unsubscriptions: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update subscriptions by adding or removing specific users.

        Args:
            recording_id: The recording id.
            subscriptions: The subscriptions.
            unsubscriptions: The unsubscriptions.
        """
        return self._request(
            OperationInfo(service="subscriptions", operation="update", is_mutation=True, resource_id=recording_id),
            "PUT",
            f"/recordings/{recording_id}/subscription.json",
            json_body=self._compact(subscriptions=subscriptions, unsubscriptions=unsubscriptions),
            operation="UpdateSubscription",
            request_options=request_options,
        )

    def update_by_link(
        self,
        link: SubscriptionLink,
        *,
        subscriptions: list[int] | None = None,
        unsubscriptions: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update subscriptions by adding or removing specific users.

        Sent to a server-provided Subscription link rather than built from ids: the same
        request ``update`` makes, to the link's URL verbatim (SPEC section 24). The link
        must be an absolute URL on the configured origin (a link Basecamp wrote on its
        app host is moved onto it), in this client's account, ending in
        ``subscription``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Subscription link, as received or rebuilt with ``SubscriptionLink(url)``.
            subscriptions: The subscriptions.
            unsubscriptions: The unsubscriptions.
        """
        url = self._link_url(link, kind="Subscription", path_suffix="subscription")
        return self._request(
            OperationInfo(service="subscriptions", operation="update", is_mutation=True),
            "PUT",
            url,
            json_body=self._compact(subscriptions=subscriptions, unsubscriptions=unsubscriptions),
            operation="UpdateSubscription",
            request_options=request_options,
        )

    def unsubscribe(self, *, recording_id: int, request_options: RequestOptions | None = None) -> None:
        """Unsubscribe the current user from a recording.

        Args:
            recording_id: The recording id.
        """
        self._request_void(
            OperationInfo(service="subscriptions", operation="unsubscribe", is_mutation=True, resource_id=recording_id),
            "DELETE",
            f"/recordings/{recording_id}/subscription.json",
            operation="Unsubscribe",
            request_options=request_options,
        )

    def unsubscribe_by_link(self, link: SubscriptionLink, *, request_options: RequestOptions | None = None) -> None:
        """Unsubscribe the current user from a recording.

        Sent to a server-provided Subscription link rather than built from ids: the same
        request ``unsubscribe`` makes, to the link's URL verbatim (SPEC section 24). The
        link must be an absolute URL on the configured origin (a link Basecamp wrote on
        its app host is moved onto it), in this client's account, ending in
        ``subscription``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Subscription link, as received or rebuilt with ``SubscriptionLink(url)``.
        """
        url = self._link_url(link, kind="Subscription", path_suffix="subscription")
        self._request_void(
            OperationInfo(service="subscriptions", operation="unsubscribe", is_mutation=True),
            "DELETE",
            url,
            operation="Unsubscribe",
            request_options=request_options,
        )


class AsyncSubscriptionsService(AsyncBaseService):
    async def get(
        self, *, recording_id: int, page: int | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get subscription information for a recording.
        `count` is everyone who is subscribed; `subscribers` holds up to 50 of
        them, and `page` reads the rest.

        Args:
            recording_id: The recording id.
            page: Which page of `subscribers` to read, 50 to a page. Defaults to 1. A page past the
                last one has none.
        """
        return await self._request(
            OperationInfo(service="subscriptions", operation="get", is_mutation=False, resource_id=recording_id),
            "GET",
            f"/recordings/{recording_id}/subscription.json",
            params=self._compact(page=page),
            operation="GetSubscription",
            request_options=request_options,
        )

    async def get_by_link(
        self, link: SubscriptionLink, *, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get subscription information for a recording.
        `count` is everyone who is subscribed; `subscribers` holds up to 50 of
        them, and `page` reads the rest.

        Sent to a server-provided Subscription link rather than built from ids: the same
        request ``get`` makes, to the link's URL verbatim (SPEC section 24). The link
        must be an absolute URL on the configured origin (a link Basecamp wrote on its
        app host is moved onto it), in this client's account, ending in
        ``subscription``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Subscription link, as received or rebuilt with ``SubscriptionLink(url)``.
        """
        url = self._link_url(link, kind="Subscription", path_suffix="subscription")
        return await self._request(
            OperationInfo(service="subscriptions", operation="get", is_mutation=False),
            "GET",
            url,
            operation="GetSubscription",
            request_options=request_options,
        )

    async def subscribe(self, *, recording_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Subscribe the current user to a recording.

        Args:
            recording_id: The recording id.
        """
        return await self._request(
            OperationInfo(service="subscriptions", operation="subscribe", is_mutation=True, resource_id=recording_id),
            "POST",
            f"/recordings/{recording_id}/subscription.json",
            operation="Subscribe",
            request_options=request_options,
        )

    async def subscribe_by_link(
        self, link: SubscriptionLink, *, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Subscribe the current user to a recording.

        Sent to a server-provided Subscription link rather than built from ids: the same
        request ``subscribe`` makes, to the link's URL verbatim (SPEC section 24). The
        link must be an absolute URL on the configured origin (a link Basecamp wrote on
        its app host is moved onto it), in this client's account, ending in
        ``subscription``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Subscription link, as received or rebuilt with ``SubscriptionLink(url)``.
        """
        url = self._link_url(link, kind="Subscription", path_suffix="subscription")
        return await self._request(
            OperationInfo(service="subscriptions", operation="subscribe", is_mutation=True),
            "POST",
            url,
            operation="Subscribe",
            request_options=request_options,
        )

    async def update(
        self,
        *,
        recording_id: int,
        subscriptions: list[int] | None = None,
        unsubscriptions: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update subscriptions by adding or removing specific users.

        Args:
            recording_id: The recording id.
            subscriptions: The subscriptions.
            unsubscriptions: The unsubscriptions.
        """
        return await self._request(
            OperationInfo(service="subscriptions", operation="update", is_mutation=True, resource_id=recording_id),
            "PUT",
            f"/recordings/{recording_id}/subscription.json",
            json_body=self._compact(subscriptions=subscriptions, unsubscriptions=unsubscriptions),
            operation="UpdateSubscription",
            request_options=request_options,
        )

    async def update_by_link(
        self,
        link: SubscriptionLink,
        *,
        subscriptions: list[int] | None = None,
        unsubscriptions: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update subscriptions by adding or removing specific users.

        Sent to a server-provided Subscription link rather than built from ids: the same
        request ``update`` makes, to the link's URL verbatim (SPEC section 24). The link
        must be an absolute URL on the configured origin (a link Basecamp wrote on its
        app host is moved onto it), in this client's account, ending in
        ``subscription``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Subscription link, as received or rebuilt with ``SubscriptionLink(url)``.
            subscriptions: The subscriptions.
            unsubscriptions: The unsubscriptions.
        """
        url = self._link_url(link, kind="Subscription", path_suffix="subscription")
        return await self._request(
            OperationInfo(service="subscriptions", operation="update", is_mutation=True),
            "PUT",
            url,
            json_body=self._compact(subscriptions=subscriptions, unsubscriptions=unsubscriptions),
            operation="UpdateSubscription",
            request_options=request_options,
        )

    async def unsubscribe(self, *, recording_id: int, request_options: RequestOptions | None = None) -> None:
        """Unsubscribe the current user from a recording.

        Args:
            recording_id: The recording id.
        """
        await self._request_void(
            OperationInfo(service="subscriptions", operation="unsubscribe", is_mutation=True, resource_id=recording_id),
            "DELETE",
            f"/recordings/{recording_id}/subscription.json",
            operation="Unsubscribe",
            request_options=request_options,
        )

    async def unsubscribe_by_link(
        self, link: SubscriptionLink, *, request_options: RequestOptions | None = None
    ) -> None:
        """Unsubscribe the current user from a recording.

        Sent to a server-provided Subscription link rather than built from ids: the same
        request ``unsubscribe`` makes, to the link's URL verbatim (SPEC section 24). The
        link must be an absolute URL on the configured origin (a link Basecamp wrote on
        its app host is moved onto it), in this client's account, ending in
        ``subscription``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Subscription link, as received or rebuilt with ``SubscriptionLink(url)``.
        """
        url = self._link_url(link, kind="Subscription", path_suffix="subscription")
        await self._request_void(
            OperationInfo(service="subscriptions", operation="unsubscribe", is_mutation=True),
            "DELETE",
            url,
            operation="Unsubscribe",
            request_options=request_options,
        )
