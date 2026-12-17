// Hand-written compatibility shim, NOT generated.
//
// The generator emits one public request body for the Todolists PUT —
// UpdateTodolistOrGroupBody, whose `name` is required, the shape the public
// replace demands. com.basecamp.sdk.services.TodolistsService.update needs
// the other shape: a per-field nullable body where null means "leave this
// alone". That type is declared here, in the generated request-body package
// so callers import it from the same place as every other body, alongside its
// Todos sibling.
package com.basecamp.sdk.generated.services

/** Request body for the Todolists update: only the fields set are sent, so a null field is left as it is. */
data class UpdateTodolistBody(
    val name: String? = null,
    val description: String? = null,
    /**
     * true plots the list on the project's hill chart, false takes it off, null leaves it as it is.
     * Set [name] or [description] beside it: Basecamp refuses a body that carries this alone (400).
     */
    val trackTodolist: Boolean? = null
)
