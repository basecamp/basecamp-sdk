// Generated from OpenAPI x-basecamp-* extensions. Do not edit by hand.

export interface RetryConfig {
  maxAttempts: number;
  baseDelayMs: number;
  backoff: "exponential" | "linear" | "constant";
  retryOn: number[];
}

export interface PaginationConfig {
  style: "link" | "cursor";
  totalCountHeader?: string;
  maxPageSize?: number;
  key?: string;
}

export interface IdempotentConfig {
  keySupported?: boolean;
  keyHeader?: string;
  natural?: boolean;
}

export interface OperationMetadata {
  retry?: RetryConfig;
  pagination?: PaginationConfig;
  idempotent?: IdempotentConfig;
}

export interface MetadataOutput {
  $schema: string;
  version: string;
  operations: Record<string, OperationMetadata>;
}

const metadata: MetadataOutput = {
  "$schema": "https://basecamp.com/schemas/sdk-metadata.json",
  "version": "1.0.0",
  "operations": {
    "GetAccount": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateAccountLogo": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "RemoveAccountLogo": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "UpdateAccountName": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "CreateAttachment": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 2000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateDirectUpload": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 2000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UploadDirectUpload": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 2000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListProjectAutocompletables": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListPingAutocompletables": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetBoost": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateBoost": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteBoost": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "SetCardColumnColor": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "EnableCardColumnOnHold": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DisableCardColumnOnHold": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "UpdateWormhole": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteWormhole": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "CreateWormhole": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListMessageTypes": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateMessageType": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetMessageType": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateMessageType": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteMessageType": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListChatbots": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateChatbot": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetChatbot": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateChatbot": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteChatbot": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListClientApprovals": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "ListClientCorrespondences": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "ListClientReplies": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetClientReply": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListDoors": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateDoor": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateTool": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateTemplatification": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetTemplatification": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "StarBucket": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "UnstarBucket": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "UpdateTodolistGroup": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListTodosetTodos": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateTodosetTodo": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateCloudFile": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateGoogleDocument": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListWebhooks": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateWebhook": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "JoinProject": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetCalendar": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateCalendar": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetCard": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateCard": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "AssignCard": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "MoveCard": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "RepositionCardStep": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateCardStep": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetCardColumn": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateCardColumn": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListCards": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateCard": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "SubscribeToCardColumn": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "UnsubscribeFromCardColumn": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetCardStep": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateCardStep": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "SetCardStepCompletion": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetCardTable": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateCardColumn": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "MoveCardColumn": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetEverythingCompletedCards": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 5
      }
    },
    "GetEverythingNoDueDateCards": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 5
      }
    },
    "GetEverythingNotNowCards": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 5
      }
    },
    "GetEverythingOpenCards": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 5
      }
    },
    "GetEverythingOverdueCards": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetEverythingUnassignedCards": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 5
      }
    },
    "ListCampfires": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetCampfire": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListCampfireLines": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateCampfireLine": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetCampfireLine": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateCampfireLine": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteCampfireLine": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListCampfireUploads": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateCampfireUpload": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 2000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetEverythingCheckins": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "ListPings": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreatePing": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListPingablePeople": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetPing": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetClientApproval": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetClientCorrespondence": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetCloudFile": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateCloudFile": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetEverythingComments": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetComment": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateComment": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetDoor": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateDoor": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteDoor": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetTool": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateTool": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteTool": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetDocument": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ReplaceDocument": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "CreateEmbed": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetEmbed": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "PollEvents": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "cursor",
        "key": "events",
        "maxPageSize": 100
      }
    },
    "CreateStreamTicket": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetEverythingFiles": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetFiling": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetEverythingForwards": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetGaugeNeedle": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateGaugeNeedle": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DestroyGaugeNeedle": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetGoogleDocument": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateGoogleDocument": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetHome": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "PollInbox": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "cursor",
        "key": "items",
        "maxPageSize": 100
      }
    },
    "GetForward": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListForwardReplies": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetForwardReply": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetInbox": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListForwards": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateDevice": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetDevice": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateDevice": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteDevice": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "CreateReply": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListLineupMarkers": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateLineupMarker": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateLineupMarker": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteLineupMarker": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetMessageBoard": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListMessages": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateMessage": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetEverythingMessages": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetMessage": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateMessage": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListMyAssigningsByProject": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link"
      }
    },
    "ListMyCompletedAssignings": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 100
      }
    },
    "ListMyOverdueAssignings": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "maxPageSize": 128
      }
    },
    "GetMyAssignments": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListMyAssignmentsByProject": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link"
      }
    },
    "GetMyCompletedAssignments": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListMyCompletedAssignments": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 100
      }
    },
    "GetMyDueAssignments": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateMyAvatar": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteMyAvatar": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListMyBookmarks": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "BookmarkReadable": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListMyDrafts": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetNavigationAssignments": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetNavigationPings": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetMyNote": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateMyNote": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetMyNotificationSettings": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "EnableMyNotifications": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "UpdateMyNotificationSettings": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DisableMyNotifications": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "SnoozeMyNotifications": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetMyPreferences": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateMyPreferences": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "PrioritizeAssignment": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeprioritizeAssignment": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ReorderUpNext": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetMyProfile": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateMyProfile": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetQuestionReminders": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "maxPageSize": 50
      }
    },
    "GetMyNotifications": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetBubbleUps": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "ListRecentProjects": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetMyUpcomingSchedule": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetMatchingPingGroups": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetTimeZoneSuggestion": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetMyUnreads": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "MarkAsRead": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "MarkReadableUnread": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "MarkReadableRead": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListPeople": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetPerson": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetOutOfOffice": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "EnableOutOfOffice": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "DisableOutOfOffice": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListProjects": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateProject": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListProjectsDirectory": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "maxPageSize": 100
      }
    },
    "ListRecordings": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetProject": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateProject": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "TrashProject": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "EnableProjectClients": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DisableProjectClients": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ToggleGauge": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListGaugeNeedles": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateGaugeNeedle": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateProjectLogo": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "RemoveProjectLogo": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListProjectPeople": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "UpdateProjectClientAccess": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "UpdateProjectAccess": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "RecordProjectVisit": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "UnarchiveProject": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ArchiveProject": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetProjectTimeline": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetProjectTimesheet": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "UpdateProjectWallpaper": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "RemoveProjectWallpaper": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetAnswer": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateAnswer": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetQuestionnaire": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListQuestions": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateQuestion": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetQuestion": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateQuestion": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListAnswers": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateAnswer": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListQuestionAnswerers": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "maxPageSize": 50
      }
    },
    "GetAnswersByPerson": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "maxPageSize": 50
      }
    },
    "UpdateQuestionNotificationSettings": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "PauseQuestion": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ResumeQuestion": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "PinMessage": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UnpinMessage": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetRecording": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListBacklinks": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetBookmark": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateBookmark": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteBookmark": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListRecordingBoosts": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateRecordingBoost": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetBubbleUp": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateBubbleUp": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteBubbleUp": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "SetClientVisibility": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListComments": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateComment": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CopyRecording": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListEvents": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "ListEventBoosts": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateEventBoost": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "MoveRecordingToVault": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "MoveRecording": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "SpotlightRecording": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "UnspotlightRecording": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "UnarchiveRecording": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ArchiveRecording": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "TrashRecording": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetSubscription": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "Subscribe": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "UpdateSubscription": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "Unsubscribe": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListSubtasks": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateSubtask": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetRecordingTimesheet": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateTimesheetEntry": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "EnableTool": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "RepositionTool": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DisableTool": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListGauges": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetProgressReport": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetUpcomingSchedule": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetTimesheetReport": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListAssignablePeople": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetAssignedTodos": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetOverdueTodos": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetPersonProgress": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50,
        "key": "events"
      }
    },
    "GetScheduleEntry": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ReplaceScheduleEntry": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetScheduleEntryOccurrence": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ReplaceScheduleEntryOccurrence": {
      "retry": {
        "maxAttempts": 1,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetSchedule": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateScheduleSettings": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListScheduleEntries": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateScheduleEntry": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "Search": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "GetSearchMetadata": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListFolders": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateFolder": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetFolder": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateFolder": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteFolder": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetSubtask": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateSubtask": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteSubtask": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "CompleteSubtask": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "UncompleteSubtask": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "RepositionSubtask": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetTemplateLibraryCardTables": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateTemplateLibraryCardTable": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateTemplateLibraryCopy": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetTemplateLibraryCopy": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetTemplateLibraryTodolists": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateTemplateLibraryTodolist": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListTemplates": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateTemplate": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetTemplate": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateTemplate": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteTemplate": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "CreateProjectFromTemplate": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetProjectConstruction": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetTimesheetEntry": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateTimesheetEntry": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DestroyTimesheetEntry": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "RepositionTodolistGroup": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetTodolistOrGroup": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateTodolistOrGroup": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListTodolistGroups": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateTodolistGroup": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UngroupTodolistGroup": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListTodos": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateTodo": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetEverythingCompletedTodos": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 5
      }
    },
    "GetEverythingNoDueDateTodos": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 5
      }
    },
    "GetEverythingOpenTodos": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 5
      }
    },
    "GetEverythingOverdueTodos": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetEverythingUnassignedTodos": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 5
      }
    },
    "GetTodo": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ReplaceTodo": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "CompleteTodo": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "UncompleteTodo": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "RepositionTodo": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "RepositionTodolist": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetTodoset": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetHillChart": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateHillChartSettings": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListHillChartVersions": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateHillChartVersion": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetHillChartVersion": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListTodolists": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateTodolist": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "CreateLinkPreview": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "GetUpload": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateUpload": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListUploadVersions": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateUploadVersion": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetVault": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateVault": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "ListCloudFiles": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "ListDocuments": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateDocument": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListGoogleDocuments": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "ListUploads": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateUpload": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "ListVaults": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "pagination": {
        "style": "link",
        "totalCountHeader": "X-Total-Count",
        "maxPageSize": 50
      }
    },
    "CreateVault": {
      "retry": {
        "maxAttempts": 2,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "GetWebhook": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      }
    },
    "UpdateWebhook": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    },
    "DeleteWebhook": {
      "retry": {
        "maxAttempts": 3,
        "baseDelayMs": 1000,
        "backoff": "exponential",
        "retryOn": [
          429,
          503
        ]
      },
      "idempotent": {
        "natural": true
      }
    }
  }
};

export default metadata;

