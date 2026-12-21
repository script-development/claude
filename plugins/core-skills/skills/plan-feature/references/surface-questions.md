# Security and cost surface: the seven questions

Seven rows of questions about what a change does outside its happy path: untrusted input, external
calls, endpoints, the audit log, state machines, conventions and client state. Architecture tests
do not cover these. They check the shape of the code, not where untrusted bytes flow, what a
retry costs, or what the user sees when a side effect fails.

`/core-skills:plan-feature` answers the rows that apply while planning. The answers go on the planning
page under What can go wrong, and the risks that remain go into the PR body under Risk and revert.
A review can hold the finished diff against the same rows.

The rows are questions, not fields to fill in. Filling in a form trains for the past; answering a
question carries over to the next feature. The rows got their shape after two agentic features
passed every reviewer of the time with high marks, then collected blockers in human review on
exactly these surfaces. The worked example under each row shows what a strong answer reads like.
Each names the kind of file or rule to cite; substitute the repo's own.

A row that does not apply is left out. Check its "N/A acceptable when" line first: a change that
reaches an LLM, costs money or crosses a boundary rarely qualifies.

---

## Row 1 — Untrusted input → LLM prompt

Questions:

- Which user-controlled fields reach an LLM context (prompt-building calls, MCP tool arguments, vision endpoints)?
- For each, which framework tags wrap it in the prompt template — *including* outer wrappers an attacker-controlled body could close-and-replace, not just the immediate inner wrapper?
- Does the sanitizer at the callsite escape **every** framework tag wrapping the field, on every call?

*Strong answer:* "`record.description` reaches the Researcher prompt inside `<record><description>...</description></record>`. Both `description` and `record` are listed in the prompt-injection guard's framework-tag constant (`app/Agent/PromptInjectionGuard.php`), and `sanitize()` escapes all framework tags on every call — not a per-call tag argument. Every agent prompt shares the const, so adding a new framework tag auto-protects every callsite."

*N/A acceptable when:* feature reaches no LLM / agent / vision endpoint.

---

## Row 2 — External mutation

Questions:

- For each external mutation (HTTP, queue, file write, billing call), is there a timeout threaded into construction or per-call? Cite the arch test (e.g. the repo's external-HTTP timeout test) that pins it.
- Walk all three partial-failure shapes and name the compensating action *or* idempotency mechanism for each:
  - (a) **local-then-external throws** — local row committed, external never created
  - (b) **external-then-local rolls back** — external created, local rolled back
  - (c) **concurrent collision wins-loses** — second caller's local insert hits a unique violation *after* the external resource was created
- For multi-instance external state (multiple billing subscriptions per customer, multiple webhook subscriptions per app, multipart upload parts), is the cleanup an explicit loop or a single-instance shorthand?

*Strong answer:* "The billing provider's `cancelNow()` runs outside the DB transaction; idempotent via the provider's `status === 'canceled'` short-circuit on retry. Multi-subscription cleanup: `$tenant->subscriptions()->whereNotNull('provider_id')->where('status', '!=', 'canceled')->each(fn($sub) => $sub->cancelNow())`. Timeout: the billing client is on the allowlist of `tests/Arch/ExternalHttpTimeoutTest.php`. Partial-failure (a) is impossible — the provider is the first call. (b) is idempotent on retry. (c) doesn't apply — tenant id is the key."

*N/A acceptable when:* no new external mutation; reusing an already-compliant client without adding new methods or new mutation sites.

---

## Row 3 — Endpoint surface

Questions:

The row covers every surface a client can hit: REST routes **and** broadcast channels. A WebSocket subscription is an endpoint with a long-lived response.

- For each new route, is the authorization gate the **doing-the-work** permission (not `viewAny` for writes, not `update` for deletes, not a coarser permission than the operation justifies)?
- For each broadcast channel this feature adds or **widens**: who can subscribe (the channel-authorization gate, e.g. `routes/channels.php`), and does that audience match the REST permission for the same data? A client-side filter is rendering, not authorization — a member without read permission on the data must not receive its payloads over the wire. A past channel merge was closed over exactly this, after all the code was written.
- What is the fan-out cost — egress scales as subscribers × payload. Name the multiplier the change introduces and any server-side interest filter that bounds it.
- When a channel is renamed, merged, or removed: what is the transition window for already-open tabs? Removing every old registration in one deploy leaves open clients silently stale.
- Is the rate limit a **named** limiter registration (e.g. `RateLimiter::for()`) with a per-user or per-tenant cap, not the framework default (`throttle:120,1` or equivalent)?
- For endpoints that consume paid external resources, what's the per-user/per-tenant spend cap?
- For endpoints that accept redirect-bound `state` parameters (OAuth callbacks, install flows), is the state an **opaque random token** with payload stored server-side? `tenantId|userId|salt`-shaped states leak identifiers through referrer logs, browser history, and proxy logs.
- For each guard this feature adds or edits (middleware, route binding, ability check, tenant-linkage check), what does it do when the thing it checks is **absent** — no bound route model, a null tenant, a token without a project link? A guard that runs its ability check and skips the linkage check when the binding is missing fails open. Name the branch that throws.
- For endpoints that find-or-overwrite a row keyed by an externally-controllable identifier (installation_id, customer_id, subdomain, webhook payload id), where's the `if ($existing->tenant_id !== null && $existing->tenant_id !== $current) throw` guard? Unconditional overwrite is a cross-tenant takeover vector.

*Strong answer:* "`POST /api/records/{record}/summarise` — auth: `update` on `Record` (`viewAny` would let anyone with read access pay for a summary). Rate limit: named `summarise-record` limiter at 5/min/user. Spend cap: 20 sessions/tenant/day via the Action's precondition. No redirect-bound state — flow is intra-app. Cross-tenant guard N/A — record is scope-bound by route, not externally-supplied."

*N/A acceptable when:* feature exposes no new routes, edits no guard, all routes are intra-tenant reads, no OAuth/install/webhook callback is added, and no broadcast channel is added, widened, renamed, or removed.

---

## Row 4 — Audit-log fidelity

Questions:

- **When** is the audit row written — at press-time, outcome-time, or both? (A press where the downstream call throws and leaves no outcome row also leaves no audit trail unless the press itself is logged.)
- **What** does it snapshot — which fields, captured from where? Snapshots must be taken at action-time, not by re-querying referenced rows at log-time (the user may have been deleted, the field may have changed).
- **Which outcomes** does it record — does the logger enumerate failure / expiry / terminate / timeout, or hard-code `status: 'success'` regardless of caller?
- **Write volume** — how many audit rows (and broadcasts) does one call write, and what bounds it? A per-row logging loop inside a transaction scales with the collection it iterates, not with the request. Name the bound, or the bulk-write shape that replaces the loop.
- **Variant parity** — if a singular Action exists for this operation, does every variant (bulk, scheduled, cascade-induced) share the same audit hook, or carry a documented exception? `DeleteRecordAction` calls the logger; `BulkDeleteRecordsAction` must too.

*Strong answer:* "Press audit: `SummariseRecordAction::execute` writes an audit row immediately on press, snapshotting `user.first_name + last_name + email + role + permission_set_id` into `actor_snapshot` from `$actor`, not re-queried. Outcome audit: `HandleSessionWebhookAction::handleOutcome` writes a second row with `status ∈ {success, failed, max_iterations, terminated, expired}` — the logger signature accepts the outcome enum, no hard-coded success. Variant parity: N/A — summarise is per-record, no bulk variant."

*N/A acceptable when:* feature writes no audit-relevant rows (no deletes, no role changes, no AI/PII writes, no tenant mutations).

---

## Row 5 — State-machine walkthrough

Questions:

- Which state machines does this feature introduce (partial unique index with status column, queue retry policy with finite max, multi-stage external mutation, server-side payload-drop guard, broadcast-too-large guard)?
- For each, walk both the happy path and every failure mode (terminal-state-reached, retry-exhausted, partial-rollback, concurrent-race, payload-too-large, rate-limited-by-server). Where does each failure mode resolve?
- List every side effect the feature emits outside the primary DB write — broadcasts, cache bumps / hash stamps, un-awaited promises, fire-and-forget dispatches. For each: does it fire **inside** or **after** the transaction? An inside-transaction broadcast publishes state a rollback revokes; `ShouldDispatchAfterCommit` defers and **discards on rollback** — name which behaviour you rely on. A snapshot captured before the transaction goes stale inside it (one past plan's pre-transaction status snapshot suppressed the dependent broadcast under a concurrent move).
- What happens when the enclosing action **retries**? A retried transaction must not turn a delete into a silent no-op or double-fire a side effect (one past plan added a retry budget and made `$model->delete()` a silent no-op on attempt 2+).
- When the side effect itself fails, who observes that — the user, an operator log, or nobody? "Nobody" is acceptable only as a written best-effort decision, on the planning page and then under Decisions in the PR body (a documented best-effort visit-write decision once deflected a blocking review finding); an un-awaited promise whose rejection vanishes is not a decision.
- Does any failure mode produce **silent UX degradation** — a user seeing stale / dropped / capped state with no signal? An operator-only log breadcrumb does not count. If yes, what client-facing surface communicates degradation?

*Strong answer:* "Sessions: `unique(['record_id', 'in_flight'])` where `in_flight` is nullable, set to `true` on insert and `NULL` on completion — a second run after completion succeeds because the completed row's `in_flight` is NULL. Webhook retries: max 3 with 30s/60s/120s backoff, dead-letter logged to `webhook_failures` + an operator-log warning. Broadcast drops: the payload-size guard over 10KB → drops + emits a `refresh-required` sentinel on a small fallback channel; the page's subscription composable listens and re-fetches. No silent staleness path."

*N/A acceptable when:* feature adds no state machines (no partial unique indexes, no finite retries, no multi-stage external mutations, no server-side drop guards) **and** emits no side effects outside the primary DB write (no broadcasts, cache bumps, or un-awaited dispatches).

---

## Row 6 — Convention enforcement level

Questions:

- For each new structural rule this plan introduces ("every new X must do Y", "all classes in Z must inherit from W", "no method on this client may skip the timeout convention", "callers must remember to call `validateRelationsLoaded`"), what enforces it at CI time?
- Name the level on the Enforcement Escalation Ladder:
  - **L1** — architecture test (`tests/Arch/*.php` or the repo's equivalent)
  - **L2** — static-analysis rule (a repo-local rule, or the shared rule package the repo's standing rule for convention enforcement names for cross-repo rules)
  - **L3** — runtime assertion at construction or first use
  - **L4** — code review only (acceptable only when explicitly chosen with a stated trade-off)
- For each new method on an existing convention-bearing class (an external API client, a managed-agents client, an Action base), which conventions of the host class must it inherit, and where does the inheritance get enforced?

*Strong answer:* "New convention introduced: 'every method on `<Vendor>ApiClient` calls `->timeout()` per request.' Enforcement: L1, `tests/Arch/ExternalHttpTimeoutTest.php` extends its allowlist to include the new class. New methods on `<Vendor>AppService`: inherit `final readonly` + `#[Config]` credentials + per-call timeout; inheritance pinned by the existing `ServicesTest.php` arch coverage (already L1). No L4 reliance — the repo's standing rule for convention escalation names the shared static-analysis rule package as the lever if this drifts later."

*N/A acceptable when:* feature introduces no new structural rules and no new methods on existing convention-bearing classes.

---

## Row 7 — Client-side state

The rows above are written for the backend. This row is the client half: every place a page or
store replaces state it did not compute itself, and every element the user must reach. Frontend
files carry a large share of review findings on a typical branch, and none of the other six rows
asks about them.

Questions:

- **In-flight ordering** — which requests can be re-issued before the previous answer lands (a search box, a preview, a page fetch, a filter change)? For each, what discards a response that is no longer the latest? Hand-rolled counters are the shape that keeps coming back; a shared latest-request composable is the seam. A plain `await` then assign is the defect.
- **Re-entry and self-write** — which watchers, realtime handlers or mount-time primes write into state a user gesture is also writing? Name the mask — a pending-guard, a self-write ref cleared on the next tick — or the buffer that keeps an in-flight change from being reverted. Cite the repo's own convention for this if it has one.
- **Failure leaves visible state right** — for each `catch`, what does the user see after it runs? A swallowed error is a defect when the visible state the request was going to change is left wrong: the spinner is not cleared, the list stays half-replaced, the previous item is still shown, or a disabled control is never re-enabled. Name the state that is reset on the failure path.
- **Reachable and named** — for each new interactive element: is it a native control, or a `div` with a role? Does a new dialog, checkbox or icon-only control carry an accessible name? Which component owns the page's `h1`, and does it render on every breakpoint? Name the arch or a11y gate that covers your element, or the reason none does.

*Strong answer:* "Palette search: the latest-request composable wraps `searchRecords`; a response whose ticket is not current is dropped before `results` is assigned, and clearing the query bumps the ticket so a late response cannot repopulate an empty box. Failure: the catch resets `results` to `[]` and `searchFailed` to `true`, rendering the existing alert row; no spinner survives it. Re-entry: the `keydown` listener registered on mount is removed on unmount. Reachable: the trigger is the design system's icon button with a label; the dialog carries `aria-labelledby` on its heading; the page `h1` stays with the shell component, unchanged. Proof: `CommandPalette.spec.ts` 'should ignore a search response that resolves after the query changed'."

*N/A acceptable when:* the feature touches no component, no store, and no composable. A backend-only plan writes `N/A — no client change`; a plan whose Approach lists a component file cannot.

---

## Proof: every answer ends with the test that would catch it

Each answer ends with a **Proof** line: the spec file and case name that fails if the answer is
wrong. "Covered by the existing suite" is not a proof; name the case. A mock that replays the
answer cannot fail: a unit test whose transaction mock invokes the closure once cannot prove retry
safety, and a cache-prefix test on an in-memory driver cannot prove isolation. A test that exists
but cannot fail is the largest single theme in review findings, ahead of every defect it was
written to catch. The Proof lines become checks under Done when, and the build writes those tests.

## Answers that only look like answers

Each of these reads like an answer and does not answer the row's questions:

- **"Defense in depth handles this"** without the specific defense for this surface. Name the file,
  the function, the constant.
- **"The sanitizer will catch it"**, unless the answer shows that the sanitizer's tag list holds
  every tag that wraps the field at every call site. One constant of framework tags, escaped on
  every call, is the shape to look for. A tag argument per call is the failure.
- **"The config has a timeout value."** Only "construction passes the timeout into the SDK, and a
  test pins it" answers the row. A timeout that is declared and not passed to the client is a gap.
- **"The audit log already records everything"**, unless the answer says when it is written, what
  it snapshots and which outcomes it records. A logger that hard-codes `status: 'success'` fails
  the third question however many callers it has.
- **Only the happy path of a partial failure.** Row 2 asks for all three shapes. The failures are
  the point of the row.
- **"We always do that"** or **"it is a convention"** under Row 6. The question is which level of
  enforcement holds it. A convention that only people remember is the weakest level: say so with
  its tradeoff, or move it to a gate.
- **A signal only an operator sees.** Under Row 5, "the log will record it" is not a signal to the
  user, who cannot read the log. Name the surface the user sees: a toast, a marker, a flag that
  asks for a refresh.
- **Row 7 left out for a change that touches the client.** A change that lists a component, a store
  or a composable has client state.
- **Row 1 left out for a change that reaches an LLM.** Search the change for prompt-building calls,
  LLM SDK namespaces, agent clients, vision endpoints and MCP tool arguments first.
- **Paraphrasing the questions back.**
