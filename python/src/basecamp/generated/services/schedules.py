# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class SchedulesService(BaseService):
    def get_entry(self, *, entry_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single schedule entry by id.
        Note: Recurring entries will redirect (302) to their recordable URL.
        Use GetScheduleEntryOccurrence for recurring entries instead.

        Args:
            entry_id: The entry id.
        """
        return self._request(
            OperationInfo(service="schedules", operation="get_entry", is_mutation=False, resource_id=entry_id),
            "GET",
            f"/schedule_entries/{entry_id}.json",
            operation="GetScheduleEntry",
            request_options=request_options,
        )

    def replace_entry(
        self,
        *,
        entry_id: int,
        starts_at: str,
        ends_at: str,
        summary: str | None = None,
        description: str | None = None,
        participant_ids: list[int] | None = None,
        all_day: bool | None = None,
        notify: bool | None = None,
        url: str | None = None,
        highlighted: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Replace a schedule entry with a new complete representation.
        Basecamp keeps every field an entry update leaves out (bc3#15113): an
        omitted field is unchanged, and "", [] or false clears it. The SDK's replace
        sends an unset summary or description as "" and an unset all_day as false
        (explicitClears), so it still replaces those; participant_ids, url and
        highlighted stay off the wire unless set, and are then kept, as they always
        were. starts_at and ends_at are required on replace. A change that moves the
        window so that it ends before it starts is a 422.
        On write, url is the entry's join link; on read the entry's url is its own
        Basecamp API URL, and the join link is join_url. Participants read back as
        people, not ids.
        The SDK's updateEntry sends only the fields its caller set, in this one PUT.
        Recurring entries are unreachable here. ensure_non_recurring_event redirects
        both show and update to the entry's occurrence, so this operation serves
        non-recurring entries only; read a recurring entry through
        GetScheduleEntryOccurrence and change it through
        ReplaceScheduleEntryOccurrence.
        time_zone_name, recurs_until and recurrence_schedule are not modeled. The
        last two are nil on a non-recurring entry, the only kind this route
        serves, and BC3 keeps a stored time_zone_name when the request omits it.
        A drafted entry keeps its current subscribers when the request addresses
        neither subscriptions, notify, nor the participant parameters.

        Args:
            entry_id: The entry id.
            starts_at: The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
                full timestamp otherwise. Same rule as CreateScheduleEntry: send it verbatim, never
                parsed and re-rendered.
            ends_at: The entry's end. See starts_at for the date-vs-timestamp rule.
            summary: The summary.
            description: The description.
            participant_ids: Replaces the entry's participants. Omitting this member preserves the
                current participants; sending an empty array clears them. That guarantee is BC3-side
                and recent: until basecamp/bc3#12425, `Schedules::EntriesController#update` called
                `replace_participants` unconditionally, so any update omitting the key — including
                the shape in BC3's own "Update a schedule entry" doc example — silently removed
                every participant and notified each one. The controller now guards on the request
                actually addressing participants.
            all_day: Whether the entry occupies whole days rather than a time range. Omitting it
                keeps it. `schedule_entries.all_day` is NOT NULL with a `false` default, and the
                SDK's replace sends an unset one as false, which turns an all-day entry into a
                midnight-to-midnight timed one. Sending an explicit null is worse than omitting it:
                the column rejects NULL, so BC3 raises rather than falling back to the default. The
                same is true of highlighted.
            notify: The notify.
            url: The entry's join link — a video-call URL or similar, up to 2500 characters,
                validated as a URL when present. Omitting this member preserves the current join
                link; sending an empty string clears it. Read it back as `join_url`, never as `url`:
                the entry's `url` is its own Basecamp API URL, written by a partial that renders
                before this one, so BC3 emits the join link under a non-colliding key. Echoing the
                response's `url` into this member would write the API URL into the join link.
            highlighted: Whether the entry is highlighted on the schedule. Omitting this member
                preserves the current highlight; sending false removes it. Preserved on omission
                because until basecamp/bc3#12502 the field was writable but never returned, so no
                caller could resend it.
        """
        any_member_set = any(
            v is not None
            for v in (summary, starts_at, ends_at, description, participant_ids, all_day, notify, url, highlighted)
        )
        if any_member_set and summary is None:
            summary = ""
        if any_member_set and description is None:
            description = ""
        if any_member_set and all_day is None:
            all_day = False
        return self._replace_entry_partial(
            entry_id=entry_id,
            summary=summary,
            starts_at=starts_at,
            ends_at=ends_at,
            description=description,
            participant_ids=participant_ids,
            all_day=all_day,
            notify=notify,
            url=url,
            highlighted=highlighted,
            request_options=request_options,
        )

    def _replace_entry_partial(
        self,
        *,
        entry_id: int,
        summary: str | None = None,
        starts_at: str | None = None,
        ends_at: str | None = None,
        description: str | None = None,
        participant_ids: list[int] | None = None,
        all_day: bool | None = None,
        notify: bool | None = None,
        url: str | None = None,
        highlighted: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Send exactly the members given, as replace_entry does after its clears.

        Not public API. No member is filled with a clear and none is required, so
        an unset member stays off the wire and Basecamp keeps it (bc3#15113). The
        SDK's update and edit composites send their one PUT through this. Reports
        the same hook identity and operation as replace_entry.
        """
        return self._request(
            OperationInfo(service="schedules", operation="replace_entry", is_mutation=True, resource_id=entry_id),
            "PUT",
            f"/schedule_entries/{entry_id}.json",
            json_body=self._compact(
                summary=summary,
                starts_at=starts_at,
                ends_at=ends_at,
                description=description,
                participant_ids=participant_ids,
                all_day=all_day,
                notify=notify,
                url=url,
                highlighted=highlighted,
            ),
            operation="ReplaceScheduleEntry",
            request_options=request_options,
        )

    def get_entry_occurrence(
        self, *, entry_id: int, date: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a specific occurrence of a recurring schedule entry.

        Change it with ReplaceScheduleEntryOccurrence.

        Args:
            entry_id: The entry id.
            date: The date.
        """
        return self._request(
            OperationInfo(
                service="schedules", operation="get_entry_occurrence", is_mutation=False, resource_id=entry_id
            ),
            "GET",
            f"/schedule_entries/{entry_id}/occurrences/{self._path_segment(date)}.json",
            operation="GetScheduleEntryOccurrence",
            request_options=request_options,
        )

    def replace_entry_occurrence(
        self,
        *,
        entry_id: int,
        date: str,
        starts_at: str,
        ends_at: str,
        summary: str | None = None,
        description: str | None = None,
        participant_ids: list[int] | None = None,
        all_day: bool | None = None,
        url: str | None = None,
        highlighted: bool | None = None,
        apply_edits_to_future: bool | None = None,
        recurrence_schedule: dict | None = None,
        recurs_until: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Change one date of a recurring schedule entry, or that date and every one after it; Basecamp clears what the request leaves out, so read the occurrence first, and use the returned entry, whose id can differ.

        This is how a recurring entry is changed: ReplaceScheduleEntry serves
        entries that don't recur. The date is the one an occurrence falls on, and
        404 answers one that has no occurrence. An entry that doesn't recur, which
        is what is left of a series once a change leaves it one occurrence, answers
        with a redirect the SDK doesn't follow; change it with ReplaceScheduleEntry.

        **Send everything the changed occurrence should have.** starts_at and
        ends_at are required, and Basecamp clears every other member the request
        leaves out: the participants, the description, the join link and the
        highlight included. Read them first with GetScheduleEntryOccurrence.

        A change splits the series, so the occurrences before it keep their details.

        By default it changes this occurrence alone, which becomes an entry of its
        own that doesn't recur. The original entry stops the day before it, and a new
        recurring entry carries the series on from the next occurrence.

        With `apply_edits_to_future` it changes this occurrence and every one after
        it. The original entry stops the day before it, and a new entry carries the
        series on with the change. Later occurrences that no longer fall on the new
        schedule are trashed, or archived when they have comments.

        The answer is the entry the changed occurrence now belongs to. Its id differs
        from the one addressed, except for a change to the first occurrence, which
        changes the original entry itself. An occurrence's comments move with it.

        The SDK sends this once and never resends it, not after a 429 or a lost
        answer either. A change that was saved has already split the series, so the
        same request again answers 404 or a redirect, or can split it once more.
        After a lost answer, read the schedule before trying again.

        Args:
            entry_id: The entry id.
            date: The date the occurrence falls on now, before the change.
            starts_at: The occurrence's new start, as a bare date for an all-day entry or a full
                timestamp otherwise. Same rule as CreateScheduleEntry: send it verbatim.
            ends_at: The occurrence's new end. See starts_at for the date-vs-timestamp rule.
            summary: Left out, it is cleared, and the entry reads back as "Untitled".
            description: Left out, it is cleared.
            participant_ids: The people taking part. Left out, everyone is removed. They are
                subscribed to what the change applies to; with apply_edits_to_future they become its
                only subscribers.
            all_day: Whether it occupies whole days rather than a time range. Left out, it is false.
            url: The join link, read back as `join_url`, never as `url`. Left out, it is cleared.
            highlighted: Whether it is highlighted on the schedule. Left out, it is false.
            apply_edits_to_future: Apply the change to every later occurrence too. Defaults to this
                one alone. Send recurrence_schedule with it, or the series stops recurring here.
            recurrence_schedule: The recurrence pattern a schedule entry is created with, or that a
                series takes on from a changed occurrence. ReplaceScheduleEntryOccurrence uses it
                only with apply_edits_to_future. BC3 permits exactly these five keys
                (`Schedules::Entries::BaseController#base_schedule_entry_params`). The time of day,
                start date, duration and end date are derived from starts_at, ends_at and
                recurs_until; they appear only in the response. BC3 discards an invalid pattern, or
                one with fewer than two occurrences before recurs_until, and still answers with
                success and a non-recurring entry. Check the response's recurrence_schedule.
            recurs_until: The date the recurrence ends, as `YYYY-MM-DD`. Used only with
                recurrence_schedule. Left out, the series recurs indefinitely, also when it had an
                end date before.
        """
        return self._request(
            OperationInfo(
                service="schedules", operation="replace_entry_occurrence", is_mutation=True, resource_id=entry_id
            ),
            "PUT",
            f"/schedule_entries/{entry_id}/occurrences/{self._path_segment(date)}.json",
            json_body=self._compact(
                summary=summary,
                starts_at=starts_at,
                ends_at=ends_at,
                description=description,
                participant_ids=participant_ids,
                all_day=all_day,
                url=url,
                highlighted=highlighted,
                apply_edits_to_future=apply_edits_to_future,
                recurrence_schedule=recurrence_schedule,
                recurs_until=recurs_until,
            ),
            operation="ReplaceScheduleEntryOccurrence",
            request_options=request_options,
        )

    def get(self, *, schedule_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a schedule.

        Args:
            schedule_id: The schedule id.
        """
        return self._request(
            OperationInfo(service="schedules", operation="get", is_mutation=False, resource_id=schedule_id),
            "GET",
            f"/schedules/{schedule_id}.json",
            operation="GetSchedule",
            request_options=request_options,
        )

    def update_settings(
        self, *, schedule_id: int, include_due_assignments: bool, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Update schedule settings.

        Args:
            schedule_id: The schedule id.
            include_due_assignments: The include due assignments.
        """
        return self._request(
            OperationInfo(service="schedules", operation="update_settings", is_mutation=True, resource_id=schedule_id),
            "PUT",
            f"/schedules/{schedule_id}.json",
            json_body=self._compact(include_due_assignments=include_due_assignments),
            operation="UpdateScheduleSettings",
            request_options=request_options,
        )

    def list_entries(
        self,
        *,
        schedule_id: int,
        status: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List entries on a schedule.

        Args:
            schedule_id: The schedule id.
            status: active|archived|trashed
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="schedules", operation="list_entries", is_mutation=False, resource_id=schedule_id),
            f"/schedules/{schedule_id}/entries.json",
            params=self._compact(status=status, page=page),
            max_items=max_items,
            operation="ListScheduleEntries",
            request_options=request_options,
        )

    def list_entries_page(
        self,
        *,
        schedule_id: int,
        status: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List entries on a schedule.

        Single-page read of ``list_entries``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            schedule_id: The schedule id.
            status: active|archived|trashed
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        return self._request_page(
            OperationInfo(service="schedules", operation="list_entries", is_mutation=False, resource_id=schedule_id),
            f"/schedules/{schedule_id}/entries.json",
            params=self._compact(status=status, page=page),
            continuation=continuation,
            operation="ListScheduleEntries",
            request_options=request_options,
        )

    def create_entry(
        self,
        *,
        schedule_id: int,
        summary: str,
        starts_at: str,
        ends_at: str,
        description: str | None = None,
        participant_ids: list[int] | None = None,
        all_day: bool | None = None,
        notify: bool | None = None,
        url: str | None = None,
        highlighted: bool | None = None,
        status: str | None = None,
        subscriptions: list[int] | None = None,
        visible_to_clients: bool | None = None,
        recurrence_schedule: dict | None = None,
        recurs_until: str | None = None,
        time_zone_name: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new schedule entry.

        Args:
            schedule_id: The schedule id.
            summary: The summary.
            starts_at: The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
                full timestamp ("2026-06-01T09:00:00Z") otherwise — the same two forms the response
                renders, and the same two ReplaceScheduleEntry accepts. Create and replace share one
                permit list: `Schedules::Entries::BaseController#base_schedule_entry_params` is what
                both `new_schedule_entry_params` and `update_schedule_entry_params` call, and
                Schedule::Entry does no format-specific parsing of either bound, so whatever one
                operation takes the other takes too. Treat the value as opaque and send it verbatim.
                Parsing it into a date-time type and re-rendering rewrites an all-day entry's bounds
                into midnight timestamps, which is why every SDK models it as a string.
            ends_at: The entry's end. See starts_at for the date-vs-timestamp rule.
            description: The description.
            participant_ids: The participant ids.
            all_day: The all day.
            notify: The notify.
            url: The entry's join link — a video-call URL or similar, up to 2500 characters,
                validated as a URL when present. A scheme-less value is normalized to `https://`.
                Spell it `url` on the way in and read it back as `join_url`: the response key `url`
                is the entry's own Basecamp API URL, written by a partial that renders before this
                field, so BC3 emits the join link under a non-colliding name. Sending `join_url`
                instead is silently dropped by strong parameters — the create succeeds with no join
                link. Accepted on create since long before it was documented:
                `Schedules::Entries::BaseController#base_schedule_entry_params` permits it and
                `new_schedule_entry_params` passes it through unchanged for API requests. Modeling
                it only on ReplaceScheduleEntry forced callers into a three-request
                read-modify-write for a field the create already took — and create is the notifying
                write, so participants learned about a video call before its link existed.
            highlighted: Whether the entry is highlighted on the schedule. Defaults to false. Do not
                send an explicit null: `schedule_entries.highlighted` is NOT NULL, so BC3 raises
                rather than falling back to the default. Omit it instead — every SDK's request
                compactor already drops unset members.
            status: Publication state at creation — `active|drafted`, defaulting to `active` for an
                API create. A top-level parameter, not part of the entry's attributes: `status` is a
                Recording column, so `wrap_parameters` leaves it outside the `schedule_entry`
                envelope and `Recording::StatusParam#status_param` reads it directly. On create it
                accepts `drafted`, `active`, `archived` or `trashed` and raises
                `ActionController::BadRequest` — a 400, not a 422 — for anything else; the two
                documented values are the two worth sending. Unlike messages and documents,
                schedule-entry drafts are not listed by GetMyDrafts.
            subscriptions: The subscriptions.
            visible_to_clients: The visible to clients.
            recurrence_schedule: The recurrence pattern a schedule entry is created with, or that a
                series takes on from a changed occurrence. ReplaceScheduleEntryOccurrence uses it
                only with apply_edits_to_future. BC3 permits exactly these five keys
                (`Schedules::Entries::BaseController#base_schedule_entry_params`). The time of day,
                start date, duration and end date are derived from starts_at, ends_at and
                recurs_until; they appear only in the response. BC3 discards an invalid pattern, or
                one with fewer than two occurrences before recurs_until, and still answers with
                success and a non-recurring entry. Check the response's recurrence_schedule.
            recurs_until: The date the recurrence ends, as `YYYY-MM-DD`. Omit it to recur
                indefinitely. A top-level parameter beside recurrence_schedule, not a member of it;
                it reads back as `recurrence_schedule.end_date`.
            time_zone_name: The time zone a recurring timed entry recurs in, so its occurrences keep
                their wall-clock time across daylight-saving changes. A Rails name ("Central Time
                (US & Canada)") or an IANA identifier ("America/Chicago"), which BC3 maps to the
                matching Rails zone. Defaults to the creator's time zone. It anchors the recurrence,
                not the bounds: starts_at and ends_at are instants on an API request whatever this
                says, and the zone decides which local hour and minute recurrence_schedule repeats.
                BC3 clears it on an all-day entry, stores it with no effect the API shows on a timed
                one-off, and a name it doesn't recognize is dropped without an error, falling back
                to the default (`Schedule::Entry::Recurrable#time_zone_name=` through
                `TimeZoneIdentifier.normalize`, then
                `Schedules::EntriesController#new_schedule_entry`). Permitted by
                `Schedules::Entries::BaseController#base_schedule_entry_params` but not yet in BC3's
                API docs, and not in the response: read the zone's effect back from
                recurrence_schedule.hour and minute.
        """
        return self._request(
            OperationInfo(service="schedules", operation="create_entry", is_mutation=True, resource_id=schedule_id),
            "POST",
            f"/schedules/{schedule_id}/entries.json",
            json_body=self._compact(
                summary=summary,
                starts_at=starts_at,
                ends_at=ends_at,
                description=description,
                participant_ids=participant_ids,
                all_day=all_day,
                notify=notify,
                url=url,
                highlighted=highlighted,
                status=status,
                subscriptions=subscriptions,
                visible_to_clients=visible_to_clients,
                recurrence_schedule=recurrence_schedule,
                recurs_until=recurs_until,
                time_zone_name=time_zone_name,
            ),
            operation="CreateScheduleEntry",
            request_options=request_options,
        )


class AsyncSchedulesService(AsyncBaseService):
    async def get_entry(self, *, entry_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single schedule entry by id.
        Note: Recurring entries will redirect (302) to their recordable URL.
        Use GetScheduleEntryOccurrence for recurring entries instead.

        Args:
            entry_id: The entry id.
        """
        return await self._request(
            OperationInfo(service="schedules", operation="get_entry", is_mutation=False, resource_id=entry_id),
            "GET",
            f"/schedule_entries/{entry_id}.json",
            operation="GetScheduleEntry",
            request_options=request_options,
        )

    async def replace_entry(
        self,
        *,
        entry_id: int,
        starts_at: str,
        ends_at: str,
        summary: str | None = None,
        description: str | None = None,
        participant_ids: list[int] | None = None,
        all_day: bool | None = None,
        notify: bool | None = None,
        url: str | None = None,
        highlighted: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Replace a schedule entry with a new complete representation.
        Basecamp keeps every field an entry update leaves out (bc3#15113): an
        omitted field is unchanged, and "", [] or false clears it. The SDK's replace
        sends an unset summary or description as "" and an unset all_day as false
        (explicitClears), so it still replaces those; participant_ids, url and
        highlighted stay off the wire unless set, and are then kept, as they always
        were. starts_at and ends_at are required on replace. A change that moves the
        window so that it ends before it starts is a 422.
        On write, url is the entry's join link; on read the entry's url is its own
        Basecamp API URL, and the join link is join_url. Participants read back as
        people, not ids.
        The SDK's updateEntry sends only the fields its caller set, in this one PUT.
        Recurring entries are unreachable here. ensure_non_recurring_event redirects
        both show and update to the entry's occurrence, so this operation serves
        non-recurring entries only; read a recurring entry through
        GetScheduleEntryOccurrence and change it through
        ReplaceScheduleEntryOccurrence.
        time_zone_name, recurs_until and recurrence_schedule are not modeled. The
        last two are nil on a non-recurring entry, the only kind this route
        serves, and BC3 keeps a stored time_zone_name when the request omits it.
        A drafted entry keeps its current subscribers when the request addresses
        neither subscriptions, notify, nor the participant parameters.

        Args:
            entry_id: The entry id.
            starts_at: The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
                full timestamp otherwise. Same rule as CreateScheduleEntry: send it verbatim, never
                parsed and re-rendered.
            ends_at: The entry's end. See starts_at for the date-vs-timestamp rule.
            summary: The summary.
            description: The description.
            participant_ids: Replaces the entry's participants. Omitting this member preserves the
                current participants; sending an empty array clears them. That guarantee is BC3-side
                and recent: until basecamp/bc3#12425, `Schedules::EntriesController#update` called
                `replace_participants` unconditionally, so any update omitting the key — including
                the shape in BC3's own "Update a schedule entry" doc example — silently removed
                every participant and notified each one. The controller now guards on the request
                actually addressing participants.
            all_day: Whether the entry occupies whole days rather than a time range. Omitting it
                keeps it. `schedule_entries.all_day` is NOT NULL with a `false` default, and the
                SDK's replace sends an unset one as false, which turns an all-day entry into a
                midnight-to-midnight timed one. Sending an explicit null is worse than omitting it:
                the column rejects NULL, so BC3 raises rather than falling back to the default. The
                same is true of highlighted.
            notify: The notify.
            url: The entry's join link — a video-call URL or similar, up to 2500 characters,
                validated as a URL when present. Omitting this member preserves the current join
                link; sending an empty string clears it. Read it back as `join_url`, never as `url`:
                the entry's `url` is its own Basecamp API URL, written by a partial that renders
                before this one, so BC3 emits the join link under a non-colliding key. Echoing the
                response's `url` into this member would write the API URL into the join link.
            highlighted: Whether the entry is highlighted on the schedule. Omitting this member
                preserves the current highlight; sending false removes it. Preserved on omission
                because until basecamp/bc3#12502 the field was writable but never returned, so no
                caller could resend it.
        """
        any_member_set = any(
            v is not None
            for v in (summary, starts_at, ends_at, description, participant_ids, all_day, notify, url, highlighted)
        )
        if any_member_set and summary is None:
            summary = ""
        if any_member_set and description is None:
            description = ""
        if any_member_set and all_day is None:
            all_day = False
        return await self._replace_entry_partial(
            entry_id=entry_id,
            summary=summary,
            starts_at=starts_at,
            ends_at=ends_at,
            description=description,
            participant_ids=participant_ids,
            all_day=all_day,
            notify=notify,
            url=url,
            highlighted=highlighted,
            request_options=request_options,
        )

    async def _replace_entry_partial(
        self,
        *,
        entry_id: int,
        summary: str | None = None,
        starts_at: str | None = None,
        ends_at: str | None = None,
        description: str | None = None,
        participant_ids: list[int] | None = None,
        all_day: bool | None = None,
        notify: bool | None = None,
        url: str | None = None,
        highlighted: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Send exactly the members given, as replace_entry does after its clears.

        Not public API. No member is filled with a clear and none is required, so
        an unset member stays off the wire and Basecamp keeps it (bc3#15113). The
        SDK's update and edit composites send their one PUT through this. Reports
        the same hook identity and operation as replace_entry.
        """
        return await self._request(
            OperationInfo(service="schedules", operation="replace_entry", is_mutation=True, resource_id=entry_id),
            "PUT",
            f"/schedule_entries/{entry_id}.json",
            json_body=self._compact(
                summary=summary,
                starts_at=starts_at,
                ends_at=ends_at,
                description=description,
                participant_ids=participant_ids,
                all_day=all_day,
                notify=notify,
                url=url,
                highlighted=highlighted,
            ),
            operation="ReplaceScheduleEntry",
            request_options=request_options,
        )

    async def get_entry_occurrence(
        self, *, entry_id: int, date: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a specific occurrence of a recurring schedule entry.

        Change it with ReplaceScheduleEntryOccurrence.

        Args:
            entry_id: The entry id.
            date: The date.
        """
        return await self._request(
            OperationInfo(
                service="schedules", operation="get_entry_occurrence", is_mutation=False, resource_id=entry_id
            ),
            "GET",
            f"/schedule_entries/{entry_id}/occurrences/{self._path_segment(date)}.json",
            operation="GetScheduleEntryOccurrence",
            request_options=request_options,
        )

    async def replace_entry_occurrence(
        self,
        *,
        entry_id: int,
        date: str,
        starts_at: str,
        ends_at: str,
        summary: str | None = None,
        description: str | None = None,
        participant_ids: list[int] | None = None,
        all_day: bool | None = None,
        url: str | None = None,
        highlighted: bool | None = None,
        apply_edits_to_future: bool | None = None,
        recurrence_schedule: dict | None = None,
        recurs_until: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Change one date of a recurring schedule entry, or that date and every one after it; Basecamp clears what the request leaves out, so read the occurrence first, and use the returned entry, whose id can differ.

        This is how a recurring entry is changed: ReplaceScheduleEntry serves
        entries that don't recur. The date is the one an occurrence falls on, and
        404 answers one that has no occurrence. An entry that doesn't recur, which
        is what is left of a series once a change leaves it one occurrence, answers
        with a redirect the SDK doesn't follow; change it with ReplaceScheduleEntry.

        **Send everything the changed occurrence should have.** starts_at and
        ends_at are required, and Basecamp clears every other member the request
        leaves out: the participants, the description, the join link and the
        highlight included. Read them first with GetScheduleEntryOccurrence.

        A change splits the series, so the occurrences before it keep their details.

        By default it changes this occurrence alone, which becomes an entry of its
        own that doesn't recur. The original entry stops the day before it, and a new
        recurring entry carries the series on from the next occurrence.

        With `apply_edits_to_future` it changes this occurrence and every one after
        it. The original entry stops the day before it, and a new entry carries the
        series on with the change. Later occurrences that no longer fall on the new
        schedule are trashed, or archived when they have comments.

        The answer is the entry the changed occurrence now belongs to. Its id differs
        from the one addressed, except for a change to the first occurrence, which
        changes the original entry itself. An occurrence's comments move with it.

        The SDK sends this once and never resends it, not after a 429 or a lost
        answer either. A change that was saved has already split the series, so the
        same request again answers 404 or a redirect, or can split it once more.
        After a lost answer, read the schedule before trying again.

        Args:
            entry_id: The entry id.
            date: The date the occurrence falls on now, before the change.
            starts_at: The occurrence's new start, as a bare date for an all-day entry or a full
                timestamp otherwise. Same rule as CreateScheduleEntry: send it verbatim.
            ends_at: The occurrence's new end. See starts_at for the date-vs-timestamp rule.
            summary: Left out, it is cleared, and the entry reads back as "Untitled".
            description: Left out, it is cleared.
            participant_ids: The people taking part. Left out, everyone is removed. They are
                subscribed to what the change applies to; with apply_edits_to_future they become its
                only subscribers.
            all_day: Whether it occupies whole days rather than a time range. Left out, it is false.
            url: The join link, read back as `join_url`, never as `url`. Left out, it is cleared.
            highlighted: Whether it is highlighted on the schedule. Left out, it is false.
            apply_edits_to_future: Apply the change to every later occurrence too. Defaults to this
                one alone. Send recurrence_schedule with it, or the series stops recurring here.
            recurrence_schedule: The recurrence pattern a schedule entry is created with, or that a
                series takes on from a changed occurrence. ReplaceScheduleEntryOccurrence uses it
                only with apply_edits_to_future. BC3 permits exactly these five keys
                (`Schedules::Entries::BaseController#base_schedule_entry_params`). The time of day,
                start date, duration and end date are derived from starts_at, ends_at and
                recurs_until; they appear only in the response. BC3 discards an invalid pattern, or
                one with fewer than two occurrences before recurs_until, and still answers with
                success and a non-recurring entry. Check the response's recurrence_schedule.
            recurs_until: The date the recurrence ends, as `YYYY-MM-DD`. Used only with
                recurrence_schedule. Left out, the series recurs indefinitely, also when it had an
                end date before.
        """
        return await self._request(
            OperationInfo(
                service="schedules", operation="replace_entry_occurrence", is_mutation=True, resource_id=entry_id
            ),
            "PUT",
            f"/schedule_entries/{entry_id}/occurrences/{self._path_segment(date)}.json",
            json_body=self._compact(
                summary=summary,
                starts_at=starts_at,
                ends_at=ends_at,
                description=description,
                participant_ids=participant_ids,
                all_day=all_day,
                url=url,
                highlighted=highlighted,
                apply_edits_to_future=apply_edits_to_future,
                recurrence_schedule=recurrence_schedule,
                recurs_until=recurs_until,
            ),
            operation="ReplaceScheduleEntryOccurrence",
            request_options=request_options,
        )

    async def get(self, *, schedule_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a schedule.

        Args:
            schedule_id: The schedule id.
        """
        return await self._request(
            OperationInfo(service="schedules", operation="get", is_mutation=False, resource_id=schedule_id),
            "GET",
            f"/schedules/{schedule_id}.json",
            operation="GetSchedule",
            request_options=request_options,
        )

    async def update_settings(
        self, *, schedule_id: int, include_due_assignments: bool, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Update schedule settings.

        Args:
            schedule_id: The schedule id.
            include_due_assignments: The include due assignments.
        """
        return await self._request(
            OperationInfo(service="schedules", operation="update_settings", is_mutation=True, resource_id=schedule_id),
            "PUT",
            f"/schedules/{schedule_id}.json",
            json_body=self._compact(include_due_assignments=include_due_assignments),
            operation="UpdateScheduleSettings",
            request_options=request_options,
        )

    async def list_entries(
        self,
        *,
        schedule_id: int,
        status: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List entries on a schedule.

        Args:
            schedule_id: The schedule id.
            status: active|archived|trashed
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="schedules", operation="list_entries", is_mutation=False, resource_id=schedule_id),
            f"/schedules/{schedule_id}/entries.json",
            params=self._compact(status=status, page=page),
            max_items=max_items,
            operation="ListScheduleEntries",
            request_options=request_options,
        )

    async def list_entries_page(
        self,
        *,
        schedule_id: int,
        status: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List entries on a schedule.

        Single-page read of ``list_entries``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            schedule_id: The schedule id.
            status: active|archived|trashed
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(service="schedules", operation="list_entries", is_mutation=False, resource_id=schedule_id),
            f"/schedules/{schedule_id}/entries.json",
            params=self._compact(status=status, page=page),
            continuation=continuation,
            operation="ListScheduleEntries",
            request_options=request_options,
        )

    async def create_entry(
        self,
        *,
        schedule_id: int,
        summary: str,
        starts_at: str,
        ends_at: str,
        description: str | None = None,
        participant_ids: list[int] | None = None,
        all_day: bool | None = None,
        notify: bool | None = None,
        url: str | None = None,
        highlighted: bool | None = None,
        status: str | None = None,
        subscriptions: list[int] | None = None,
        visible_to_clients: bool | None = None,
        recurrence_schedule: dict | None = None,
        recurs_until: str | None = None,
        time_zone_name: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new schedule entry.

        Args:
            schedule_id: The schedule id.
            summary: The summary.
            starts_at: The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
                full timestamp ("2026-06-01T09:00:00Z") otherwise — the same two forms the response
                renders, and the same two ReplaceScheduleEntry accepts. Create and replace share one
                permit list: `Schedules::Entries::BaseController#base_schedule_entry_params` is what
                both `new_schedule_entry_params` and `update_schedule_entry_params` call, and
                Schedule::Entry does no format-specific parsing of either bound, so whatever one
                operation takes the other takes too. Treat the value as opaque and send it verbatim.
                Parsing it into a date-time type and re-rendering rewrites an all-day entry's bounds
                into midnight timestamps, which is why every SDK models it as a string.
            ends_at: The entry's end. See starts_at for the date-vs-timestamp rule.
            description: The description.
            participant_ids: The participant ids.
            all_day: The all day.
            notify: The notify.
            url: The entry's join link — a video-call URL or similar, up to 2500 characters,
                validated as a URL when present. A scheme-less value is normalized to `https://`.
                Spell it `url` on the way in and read it back as `join_url`: the response key `url`
                is the entry's own Basecamp API URL, written by a partial that renders before this
                field, so BC3 emits the join link under a non-colliding name. Sending `join_url`
                instead is silently dropped by strong parameters — the create succeeds with no join
                link. Accepted on create since long before it was documented:
                `Schedules::Entries::BaseController#base_schedule_entry_params` permits it and
                `new_schedule_entry_params` passes it through unchanged for API requests. Modeling
                it only on ReplaceScheduleEntry forced callers into a three-request
                read-modify-write for a field the create already took — and create is the notifying
                write, so participants learned about a video call before its link existed.
            highlighted: Whether the entry is highlighted on the schedule. Defaults to false. Do not
                send an explicit null: `schedule_entries.highlighted` is NOT NULL, so BC3 raises
                rather than falling back to the default. Omit it instead — every SDK's request
                compactor already drops unset members.
            status: Publication state at creation — `active|drafted`, defaulting to `active` for an
                API create. A top-level parameter, not part of the entry's attributes: `status` is a
                Recording column, so `wrap_parameters` leaves it outside the `schedule_entry`
                envelope and `Recording::StatusParam#status_param` reads it directly. On create it
                accepts `drafted`, `active`, `archived` or `trashed` and raises
                `ActionController::BadRequest` — a 400, not a 422 — for anything else; the two
                documented values are the two worth sending. Unlike messages and documents,
                schedule-entry drafts are not listed by GetMyDrafts.
            subscriptions: The subscriptions.
            visible_to_clients: The visible to clients.
            recurrence_schedule: The recurrence pattern a schedule entry is created with, or that a
                series takes on from a changed occurrence. ReplaceScheduleEntryOccurrence uses it
                only with apply_edits_to_future. BC3 permits exactly these five keys
                (`Schedules::Entries::BaseController#base_schedule_entry_params`). The time of day,
                start date, duration and end date are derived from starts_at, ends_at and
                recurs_until; they appear only in the response. BC3 discards an invalid pattern, or
                one with fewer than two occurrences before recurs_until, and still answers with
                success and a non-recurring entry. Check the response's recurrence_schedule.
            recurs_until: The date the recurrence ends, as `YYYY-MM-DD`. Omit it to recur
                indefinitely. A top-level parameter beside recurrence_schedule, not a member of it;
                it reads back as `recurrence_schedule.end_date`.
            time_zone_name: The time zone a recurring timed entry recurs in, so its occurrences keep
                their wall-clock time across daylight-saving changes. A Rails name ("Central Time
                (US & Canada)") or an IANA identifier ("America/Chicago"), which BC3 maps to the
                matching Rails zone. Defaults to the creator's time zone. It anchors the recurrence,
                not the bounds: starts_at and ends_at are instants on an API request whatever this
                says, and the zone decides which local hour and minute recurrence_schedule repeats.
                BC3 clears it on an all-day entry, stores it with no effect the API shows on a timed
                one-off, and a name it doesn't recognize is dropped without an error, falling back
                to the default (`Schedule::Entry::Recurrable#time_zone_name=` through
                `TimeZoneIdentifier.normalize`, then
                `Schedules::EntriesController#new_schedule_entry`). Permitted by
                `Schedules::Entries::BaseController#base_schedule_entry_params` but not yet in BC3's
                API docs, and not in the response: read the zone's effect back from
                recurrence_schedule.hour and minute.
        """
        return await self._request(
            OperationInfo(service="schedules", operation="create_entry", is_mutation=True, resource_id=schedule_id),
            "POST",
            f"/schedules/{schedule_id}/entries.json",
            json_body=self._compact(
                summary=summary,
                starts_at=starts_at,
                ends_at=ends_at,
                description=description,
                participant_ids=participant_ids,
                all_day=all_day,
                notify=notify,
                url=url,
                highlighted=highlighted,
                status=status,
                subscriptions=subscriptions,
                visible_to_clients=visible_to_clients,
                recurrence_schedule=recurrence_schedule,
                recurs_until=recurs_until,
                time_zone_name=time_zone_name,
            ),
            operation="CreateScheduleEntry",
            request_options=request_options,
        )
