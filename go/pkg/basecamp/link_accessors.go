package basecamp

// Typed accessors for the server-provided links the models carry (SPEC §24).
// Each returns the string field next to it as its kind's link value; the field
// itself is unchanged. TestLinkAccessorsCoverModeledMembers holds this set
// equal to the members openapi.json marks with x-basecamp-link.
//
// Card.CompletionURL and the webhook payload's recording URLs stay untyped:
// the spec marks neither (SPEC §24 Known Gaps).

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (c Campfire) BookmarkLink() BookmarkLink {
	return BookmarkLink(c.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (c Campfire) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(c.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (c CampfireLine) BookmarkLink() BookmarkLink {
	return BookmarkLink(c.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (c Card) BookmarkLink() BookmarkLink {
	return BookmarkLink(c.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (c Card) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(c.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (c CardColumn) BookmarkLink() BookmarkLink {
	return BookmarkLink(c.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (c CardTable) BookmarkLink() BookmarkLink {
	return BookmarkLink(c.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (c CardTable) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(c.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (c ClientApproval) BookmarkLink() BookmarkLink {
	return BookmarkLink(c.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (c ClientApproval) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(c.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (c ClientApprovalResponse) BookmarkLink() BookmarkLink {
	return BookmarkLink(c.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (c ClientCorrespondence) BookmarkLink() BookmarkLink {
	return BookmarkLink(c.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (c ClientCorrespondence) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(c.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (c ClientReply) BookmarkLink() BookmarkLink {
	return BookmarkLink(c.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (c CloudFile) BookmarkLink() BookmarkLink {
	return BookmarkLink(c.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (c CloudFile) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(c.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (c Comment) BookmarkLink() BookmarkLink {
	return BookmarkLink(c.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (d Document) BookmarkLink() BookmarkLink {
	return BookmarkLink(d.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (d Document) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(d.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (d Door) BookmarkLink() BookmarkLink {
	return BookmarkLink(d.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (d Door) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(d.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink; empty when absent.
func (f EverythingFile) BookmarkLink() BookmarkLink {
	if f.BookmarkURL == nil {
		return ""
	}
	return BookmarkLink(*f.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink; empty when absent.
func (f EverythingFile) SubscriptionLink() SubscriptionLink {
	if f.SubscriptionURL == nil {
		return ""
	}
	return SubscriptionLink(*f.SubscriptionURL)
}

// StarLink returns StarURL (star_url) as a StarLink.
func (f Folder) StarLink() StarLink {
	return StarLink(f.StarURL)
}

// StarLink returns StarURL (star_url) as a StarLink.
func (f FolderWithProjects) StarLink() StarLink {
	return StarLink(f.StarURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (f Forward) BookmarkLink() BookmarkLink {
	return BookmarkLink(f.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (f Forward) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(f.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (f ForwardReply) BookmarkLink() BookmarkLink {
	return BookmarkLink(f.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (g Gauge) BookmarkLink() BookmarkLink {
	return BookmarkLink(g.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (g GaugeNeedle) BookmarkLink() BookmarkLink {
	return BookmarkLink(g.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (g GaugeNeedle) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(g.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (g GoogleDocument) BookmarkLink() BookmarkLink {
	return BookmarkLink(g.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (g GoogleDocument) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(g.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (h HillChartVersion) BookmarkLink() BookmarkLink {
	return BookmarkLink(h.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (h HillChartVersion) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(h.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (i Inbox) BookmarkLink() BookmarkLink {
	return BookmarkLink(i.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (m Message) BookmarkLink() BookmarkLink {
	return BookmarkLink(m.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (m Message) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(m.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (m MessageBoard) BookmarkLink() BookmarkLink {
	return BookmarkLink(m.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (n Notification) BookmarkLink() BookmarkLink {
	return BookmarkLink(n.BookmarkURL)
}

// BubbleUpLink returns BubbleUpURL (bubble_up_url) as a BubbleUpLink.
func (n Notification) BubbleUpLink() BubbleUpLink {
	return BubbleUpLink(n.BubbleUpURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (n Notification) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(n.SubscriptionURL)
}

// UnreadLink returns UnreadURL (unread_url) as a UnreadLink.
func (n Notification) UnreadLink() UnreadLink {
	return UnreadLink(n.UnreadURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (c Ping) BookmarkLink() BookmarkLink {
	return BookmarkLink(c.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (p Project) BookmarkLink() BookmarkLink {
	return BookmarkLink(p.BookmarkURL)
}

// StarLink returns StarURL (star_url) as a StarLink.
func (p Project) StarLink() StarLink {
	return StarLink(p.StarURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (e ProjectDirectoryEntry) BookmarkLink() BookmarkLink {
	return BookmarkLink(e.BookmarkURL)
}

// StarLink returns StarURL (star_url) as a StarLink.
func (e ProjectDirectoryEntry) StarLink() StarLink {
	return StarLink(e.StarURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (n NavigationPingUnread) BookmarkLink() BookmarkLink {
	return BookmarkLink(n.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (n NavigationPingRecent) BookmarkLink() BookmarkLink {
	return BookmarkLink(n.BookmarkURL)
}

// UnreadLink returns UnreadURL (unread_url) as a UnreadLink.
func (n NavigationPingUnread) UnreadLink() UnreadLink {
	return UnreadLink(n.UnreadURL)
}

// UnreadLink returns UnreadURL (unread_url) as a UnreadLink.
func (n NavigationPingRecent) UnreadLink() UnreadLink {
	return UnreadLink(n.UnreadURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (q Question) BookmarkLink() BookmarkLink {
	return BookmarkLink(q.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (q Question) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(q.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (q QuestionAnswer) BookmarkLink() BookmarkLink {
	return BookmarkLink(q.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (q QuestionAnswer) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(q.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (q Questionnaire) BookmarkLink() BookmarkLink {
	return BookmarkLink(q.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (r Recording) BookmarkLink() BookmarkLink {
	return BookmarkLink(r.BookmarkURL)
}

// BubbleUpLink returns BubbleUpURL (bubble_up_url) as a BubbleUpLink.
func (r Recording) BubbleUpLink() BubbleUpLink {
	return BubbleUpLink(r.BubbleUpURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (r Recording) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(r.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (s Schedule) BookmarkLink() BookmarkLink {
	return BookmarkLink(s.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (s ScheduleEntry) BookmarkLink() BookmarkLink {
	return BookmarkLink(s.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (s ScheduleEntry) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(s.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (sr SearchResult) BookmarkLink() BookmarkLink {
	return BookmarkLink(sr.BookmarkURL)
}

// BubbleUpLink returns BubbleUpURL (bubble_up_url) as a BubbleUpLink.
func (sr SearchResult) BubbleUpLink() BubbleUpLink {
	return BubbleUpLink(sr.BubbleUpURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (sr SearchResult) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(sr.SubscriptionURL)
}

// SubscriptionLink returns URL (url) as a SubscriptionLink.
func (s Subscription) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(s.URL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (s Subtask) BookmarkLink() BookmarkLink {
	return BookmarkLink(s.BookmarkURL)
}

// SubtaskCompletionLink returns CompletionURL (completion_url) as a SubtaskCompletionLink.
func (s Subtask) SubtaskCompletionLink() SubtaskCompletionLink {
	return SubtaskCompletionLink(s.CompletionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink; empty when absent.
func (a TimelineAttachment) BookmarkLink() BookmarkLink {
	if a.BookmarkURL == nil {
		return ""
	}
	return BookmarkLink(*a.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink; empty when absent.
func (a TimelineAttachment) SubscriptionLink() SubscriptionLink {
	if a.SubscriptionURL == nil {
		return ""
	}
	return SubscriptionLink(*a.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (t TimesheetEntry) BookmarkLink() BookmarkLink {
	return BookmarkLink(t.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (t Todo) BookmarkLink() BookmarkLink {
	return BookmarkLink(t.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (t Todo) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(t.SubscriptionURL)
}

// TodoCompletionLink returns CompletionURL (completion_url) as a TodoCompletionLink.
func (t Todo) TodoCompletionLink() TodoCompletionLink {
	return TodoCompletionLink(t.CompletionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (t Todolist) BookmarkLink() BookmarkLink {
	return BookmarkLink(t.BookmarkURL)
}

// BubbleUpLink returns BubbleUpURL (bubble_up_url) as a BubbleUpLink.
func (t Todolist) BubbleUpLink() BubbleUpLink {
	return BubbleUpLink(t.BubbleUpURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (t Todolist) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(t.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (t Todoset) BookmarkLink() BookmarkLink {
	return BookmarkLink(t.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (t Tool) BookmarkLink() BookmarkLink {
	return BookmarkLink(t.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (t Tool) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(t.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (u Upload) BookmarkLink() BookmarkLink {
	return BookmarkLink(u.BookmarkURL)
}

// SubscriptionLink returns SubscriptionURL (subscription_url) as a SubscriptionLink.
func (u Upload) SubscriptionLink() SubscriptionLink {
	return SubscriptionLink(u.SubscriptionURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (v Vault) BookmarkLink() BookmarkLink {
	return BookmarkLink(v.BookmarkURL)
}

// BookmarkLink returns BookmarkURL (bookmark_url) as a BookmarkLink.
func (w Wormhole) BookmarkLink() BookmarkLink {
	return BookmarkLink(w.BookmarkURL)
}
