// Hand-written companion type, NOT generated.
//
// The spec renamed the UpdateDocument wire operation to ReplaceDocument, so
// the generator now emits ReplaceDocumentBody and no longer declares
// UpdateDocumentBody. The name is re-declared here in the generated package —
// alongside the UpdateTodoBody and UpdateTodolistBody shims that arrived the
// same way — as the request body of the hand-written
// com.basecamp.sdk.services.DocumentsService.update, which sends only the
// fields set, so a null field is left as it is.
//
// This is NOT a deprecated alias for the old operation: ReplaceDocument ships
// without one (the ReplaceTodo precedent, #375), and the two types differ in
// meaning: null here keeps the field, where the generated replace sends an
// unset field as cleared.
package com.basecamp.sdk.generated.services

/** Request body for the Documents update: only the fields set are sent, so a null field is left as it is. */
data class UpdateDocumentBody(
    val title: String? = null,
    val content: String? = null
)
