package basecamp

import "context"

// pageParityCase pairs a page sibling with its walking method: both run
// against a one-page server answering body.
type pageParityCase struct {
	name       string
	body       string
	walk, page func(ctx context.Context, ac *AccountClient) error
}

// continuationKey carries the continuation a pageParityCase's page call
// passes; none is "", the first page.
type continuationKey struct{}

func continuationFrom(ctx context.Context) string {
	c, _ := ctx.Value(continuationKey{}).(string)
	return c
}

// pageSiblingParityCases lists every page sibling beyond the two
// TestPageSiblingsShareTheWalksFirstRequest spells out, so that all 72
// link-paginated operations are checked for one request, the walk's first
// request, and the walk's OperationInfo.
var pageSiblingParityCases = []pageParityCase{
	{"MessageTypes.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.MessageTypes().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.MessageTypes().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Campfires.ListChatbots", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Campfires().ListChatbots(ctx, 7, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Campfires().ListChatbotsPage(ctx, 7, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"ClientApprovals.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.ClientApprovals().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.ClientApprovals().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"ClientCorrespondences.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.ClientCorrespondences().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.ClientCorrespondences().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Projects.Directory", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Projects().Directory(ctx, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Projects().DirectoryPage(ctx, nil, continuationFrom(ctx))
			return err
		}},
	{"ClientReplies.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.ClientReplies().List(ctx, 7, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.ClientReplies().ListPage(ctx, 7, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Webhooks.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Webhooks().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Webhooks().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Cards.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error { _, err := ac.Cards().List(ctx, 7, nil); return err },
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Cards().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Everything.CompletedCards", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().CompletedCards(ctx, 0, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().CompletedCardsPage(ctx, 0, nil, continuationFrom(ctx))
			return err
		}},
	{"Everything.NoDueDateCards", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().NoDueDateCards(ctx, 0, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().NoDueDateCardsPage(ctx, 0, nil, continuationFrom(ctx))
			return err
		}},
	{"Everything.NotNowCards", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().NotNowCards(ctx, 0, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().NotNowCardsPage(ctx, 0, nil, continuationFrom(ctx))
			return err
		}},
	{"Everything.OpenCards", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().OpenCards(ctx, 0, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().OpenCardsPage(ctx, 0, nil, continuationFrom(ctx))
			return err
		}},
	{"Everything.UnassignedCards", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().UnassignedCards(ctx, 0, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().UnassignedCardsPage(ctx, 0, nil, continuationFrom(ctx))
			return err
		}},
	{"Campfires.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Campfires().List(ctx, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Campfires().ListPage(ctx, nil, continuationFrom(ctx))
			return err
		}},
	{"Campfires.ListLines", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Campfires().ListLines(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Campfires().ListLinesPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Campfires.ListUploads", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Campfires().ListUploads(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Campfires().ListUploadsPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Everything.Checkins", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().Checkins(ctx, 0)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().CheckinsPage(ctx, 0, continuationFrom(ctx))
			return err
		}},
	{"People.Pingable", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.People().Pingable(ctx, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.People().PingablePage(ctx, nil, continuationFrom(ctx))
			return err
		}},
	{"Everything.Comments", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().Comments(ctx, 0)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().CommentsPage(ctx, 0, continuationFrom(ctx))
			return err
		}},
	{"Everything.Files", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().Files(ctx, 0, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().FilesPage(ctx, 0, nil, continuationFrom(ctx))
			return err
		}},
	{"Everything.Forwards", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().Forwards(ctx, 0)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().ForwardsPage(ctx, 0, continuationFrom(ctx))
			return err
		}},
	{"Forwards.ListReplies", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Forwards().ListReplies(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Forwards().ListRepliesPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Forwards.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Forwards().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Forwards().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Messages.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Messages().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Messages().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Everything.Messages", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().Messages(ctx, 0)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().MessagesPage(ctx, 0, continuationFrom(ctx))
			return err
		}},
	{"Bookmarks.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error { _, err := ac.Bookmarks().List(ctx, 0); return err },
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Bookmarks().ListPage(ctx, 0, continuationFrom(ctx))
			return err
		}},
	{"MyAssignments.AssignmentsByProject", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.MyAssignments().AssignmentsByProject(ctx, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.MyAssignments().AssignmentsByProjectPage(ctx, nil, continuationFrom(ctx))
			return err
		}},
	{"MyAssignments.AssigningsByProject", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.MyAssignments().AssigningsByProject(ctx, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.MyAssignments().AssigningsByProjectPage(ctx, nil, continuationFrom(ctx))
			return err
		}},
	{"MyAssignments.OverdueAssignings", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.MyAssignments().OverdueAssignings(ctx, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.MyAssignments().OverdueAssigningsPage(ctx, nil, continuationFrom(ctx))
			return err
		}},
	{"MyAssignments.CompletedAssignings", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.MyAssignments().CompletedAssignings(ctx, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.MyAssignments().CompletedAssigningsPage(ctx, nil, continuationFrom(ctx))
			return err
		}},
	{"MyAssignments.CompletedAssignments", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.MyAssignments().CompletedAssignments(ctx, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.MyAssignments().CompletedAssignmentsPage(ctx, nil, continuationFrom(ctx))
			return err
		}},
	{"Drafts.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error { _, err := ac.Drafts().List(ctx, 0); return err },
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Drafts().ListPage(ctx, 0, continuationFrom(ctx))
			return err
		}},
	{"Checkins.ListQuestionReminders", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Checkins().ListQuestionReminders(ctx, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Checkins().ListQuestionRemindersPage(ctx, nil, continuationFrom(ctx))
			return err
		}},
	{"MyNotifications.BubbleUps", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.MyNotifications().BubbleUps(ctx, 0)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.MyNotifications().BubbleUpsPage(ctx, 0, continuationFrom(ctx))
			return err
		}},
	{"People.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error { _, err := ac.People().List(ctx, nil); return err },
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.People().ListPage(ctx, nil, continuationFrom(ctx))
			return err
		}},
	{"Recordings.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Recordings().List(ctx, RecordingTypeTodo, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Recordings().ListPage(ctx, RecordingTypeTodo, nil, continuationFrom(ctx))
			return err
		}},
	{"Gauges.ListNeedles", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Gauges().ListNeedles(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Gauges().ListNeedlesPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"People.ListProjectPeople", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.People().ListProjectPeople(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.People().ListProjectPeoplePage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Timeline.ProjectTimeline", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Timeline().ProjectTimeline(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Timeline().ProjectTimelinePage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Timesheet.ProjectReport", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Timesheet().ProjectReport(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Timesheet().ProjectReportPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Checkins.ListQuestions", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Checkins().ListQuestions(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Checkins().ListQuestionsPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Checkins.ListAnswers", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Checkins().ListAnswers(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Checkins().ListAnswersPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Checkins.ListAnswerers", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Checkins().ListAnswerers(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Checkins().ListAnswerersPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Checkins.ListAnswersByPerson", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Checkins().ListAnswersByPerson(ctx, 7, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Checkins().ListAnswersByPersonPage(ctx, 7, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Boosts.ListRecording", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Boosts().ListRecording(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Boosts().ListRecordingPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Comments.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Comments().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Comments().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Events.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Events().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Events().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Boosts.ListEvent", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Boosts().ListEvent(ctx, 7, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Boosts().ListEventPage(ctx, 7, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Subtasks.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Subtasks().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Subtasks().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Timesheet.RecordingReport", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Timesheet().RecordingReport(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Timesheet().RecordingReportPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Gauges.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error { _, err := ac.Gauges().List(ctx, nil); return err },
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Gauges().ListPage(ctx, nil, continuationFrom(ctx))
			return err
		}},
	{"Timeline.Progress", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Timeline().Progress(ctx, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Timeline().ProgressPage(ctx, nil, continuationFrom(ctx))
			return err
		}},
	{"Schedules.ListEntries", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Schedules().ListEntries(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Schedules().ListEntriesPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Search.Search", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Search().Search(ctx, "q", nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Search().SearchPage(ctx, "q", nil, continuationFrom(ctx))
			return err
		}},
	{"Templates.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Templates().List(ctx, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Templates().ListPage(ctx, nil, continuationFrom(ctx))
			return err
		}},
	{"TodolistGroups.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.TodolistGroups().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.TodolistGroups().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Todos.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error { _, err := ac.Todos().List(ctx, 7, nil); return err },
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Todos().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Todos.ListInTodoset", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Todos().ListInTodoset(ctx, 7, 8, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Todos().ListInTodosetPage(ctx, 7, 8, nil, continuationFrom(ctx))
			return err
		}},
	{"Everything.CompletedTodos", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().CompletedTodos(ctx, 0, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().CompletedTodosPage(ctx, 0, nil, continuationFrom(ctx))
			return err
		}},
	{"Everything.NoDueDateTodos", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().NoDueDateTodos(ctx, 0, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().NoDueDateTodosPage(ctx, 0, nil, continuationFrom(ctx))
			return err
		}},
	{"Everything.OpenTodos", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().OpenTodos(ctx, 0, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().OpenTodosPage(ctx, 0, nil, continuationFrom(ctx))
			return err
		}},
	{"Everything.UnassignedTodos", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().UnassignedTodos(ctx, 0, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Everything().UnassignedTodosPage(ctx, 0, nil, continuationFrom(ctx))
			return err
		}},
	{"HillCharts.ListVersions", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.HillCharts().ListVersions(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.HillCharts().ListVersionsPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Todolists.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Todolists().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Todolists().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Uploads.ListVersions", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Uploads().ListVersions(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Uploads().ListVersionsPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Documents.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Documents().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Documents().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"CloudFiles.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.CloudFiles().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.CloudFiles().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"GoogleDocuments.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.GoogleDocuments().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.GoogleDocuments().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Uploads.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Uploads().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Uploads().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
	{"Vaults.List", `[]`,
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Vaults().List(ctx, 7, nil)
			return err
		},
		func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Vaults().ListPage(ctx, 7, nil, continuationFrom(ctx))
			return err
		}},
}
