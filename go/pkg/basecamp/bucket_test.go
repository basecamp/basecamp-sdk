package basecamp

import (
	"encoding/json"
	"testing"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

const letoExperimentURL = "https://3.basecamp.com/195539477/buckets/2085958500"

// Both bucket shapes the spec has carry the project's web page, and an answer
// from before Basecamp sent it reads as an empty one.
func TestBucketFromGenerated(t *testing.T) {
	want := Bucket{ID: 2085958500, Name: "The Leto Experiment", Type: "Project", AppURL: letoExperimentURL}

	if got := *bucketFromGenerated(generated.TodoBucket{Id: want.ID, Name: want.Name, Type: want.Type, AppUrl: ptr(want.AppURL)}); got != want {
		t.Errorf("TodoBucket: got %+v, want %+v", got, want)
	}
	if got := *bucketFromGenerated(generated.RecordingBucket{Id: want.ID, Name: want.Name, Type: want.Type, AppUrl: ptr(want.AppURL)}); got != want {
		t.Errorf("RecordingBucket: got %+v, want %+v", got, want)
	}

	want.AppURL = ""
	if got := *bucketFromGenerated(generated.TodoBucket{Id: want.ID, Name: want.Name, Type: want.Type}); got != want {
		t.Errorf("without a web page: got %+v, want %+v", got, want)
	}
}

func TestWebhookDeliveryCarriesTheProjectsWebPage(t *testing.T) {
	var gw generated.Webhook
	if err := json.Unmarshal(loadWebhooksFixture(t, "get.json"), &gw); err != nil {
		t.Fatal(err)
	}
	body := webhookFromGenerated(gw).RecentDeliveries[0].Request.Body
	if got := body.Recording.Bucket.AppURL; got != letoExperimentURL {
		t.Errorf("a stored delivery's project page: got %q, want %q", got, letoExperimentURL)
	}

	var event WebhookEvent
	if err := json.Unmarshal(loadWebhooksFixture(t, "event-todo-created.json"), &event); err != nil {
		t.Fatal(err)
	}
	if got := event.Recording.Bucket.AppURL; got != letoExperimentURL {
		t.Errorf("a received event's project page: got %q, want %q", got, letoExperimentURL)
	}
}
