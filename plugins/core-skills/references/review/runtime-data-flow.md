# Runtime data-flow

**Transform divergence.** A blanket transform applied to every value — a key-case conversion on
all responses, a trim on all inputs, a default on all fields — mangles the data-driven ones:
maps keyed by identifiers, dates, enums, user text. Two paths writing one store with different
transforms drift apart. A transform that runs on success responses and not on error responses,
or a payload keyed by user-controlled strings passing through a key-case conversion, is the
shape to check. Name a value the transform breaks.

**Untrusted input driving unbounded work.** Decoded or parsed user data — an image, a
spreadsheet, an archive, a long list — needs a size, pixel, row, or depth budget before the
expensive operation. Name the operation, and say what else is stranded when it dies: a stored
original without its derivative, a paid resource without its record.

**The client swallow.** A `catch` that resets to an empty state with no user signal presents a
broken endpoint as "no data". Where the project bans client-side console logging, the absent
log is not the finding; the visible state left wrong is. Say what the user concludes and what
the operator never learns.

**The catch that is too wide.** A catch-all where a specific class fits also eats failures it
was not written for: name the unrelated failure it eats. A dedup catch around one statement is
the recurring case. It is there for the duplicate-key error, and it absorbs the real failures of
the statement's neighbours too.

**The missing failure path, and the one that is correct by design.** An added external, async or
fire-and-forget call with no failure path at all is a finding: an unawaited promise vanishes with
its error. An error that bubbles to a handler that surfaces it is correct. Look for that handler
in the tree before reporting a missing failure path. When you cannot tell whether a handler
surfaces the error, the finding is unconfirmed. Two cases are correct by design and never a
finding: an exception that propagates out of a domain action or service, and request validation
that answers with a 4xx.
