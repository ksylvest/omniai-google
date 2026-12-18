# Changelog

## 3.29.0

### Added

- `Model::GEMINI_HELIUM` (`"gemini-helium"`, GA 2026-12-18), Google's successor to Hydrogen. `GEMINI_FLASH`, `GEMINI_PRO` and `DEFAULT_MODEL` are unchanged.

  Google's notes: thinking levels `minimal` / `low` / `medium` / `high` (default) / `xhigh`, with `thinkingBudget` returning 400. One 1,048,576-token window shared by input, thinking and output, at most 65,536 output tokens per synchronous request. Implicit caching only (≥4,096 tokens); explicit `cachedContents` is unsupported, so `cache:` falls back uncached as on Hydrogen. `temperature` / `top_p` / `top_k` are ignored. PDFs default to rendered page images only, without extracted text. On Vertex it is served at `global` and `us` only, and Google limits it to verified enterprise customers.

  Verified live through the gem on Vertex `us` (2026-12-18): text, usage, streaming, a tool round trip and a response schema, each answered by `gemini-helium`. `effort: "minimal"` and `"xhigh"` both return 200, and on one prompt used 156 and 391 thinking tokens. `cache: :system` gets one 400 `INVALID_ARGUMENT` create ("does not support explicit context caching"), and both chats run uncached with no second create.

## 3.28.0

### Added

- `cache:` reports the caches it creates. The response of the chat that made a create carries the new `cachedContents` resource in `data["cachedContent"]` (its `usageMetadata.totalTokenCount`, `createTime` and `expireTime`), so a caller can record the create's input tokens and storage from the request it already made. A chat that reuses the cache or waited on another chat's create doesn't carry it, and neither does a create that finishes after the response or a TTL extension.

## 3.27.0

### Added

- `client.transcribe(..., max_wait:)`: seconds to wait for a Speech-to-Text batch operation. The default is unchanged (an estimate from the file size, 600 to 10,800 seconds), which gave up on short files that Google took more than 600 s to finish. Not supported by Gemini transcribe models (`ArgumentError`).
- Speech-to-Text transcriptions are an `OmniAI::Google::Transcribe::Transcription`, adding `operation_name` (batch only) and `billed_duration` (Google's `totalBilledDuration`, in seconds).

### Changed

- A batch operation that isn't done in time raises `OmniAI::Google::Transcribe::TimeoutError` (with `operation_name` and `wait`) instead of a bare `StandardError`. It is an `OmniAI::Error`, so `rescue OmniAI::Error` now catches it.

## 3.26.0

### Added

- Explicit context caching. `client.caches` creates, gets, updates and deletes `cachedContents`, and `chat(cached_content:)` sends a request against one. `chat(cache: :system | true | { ttl:, scope: })` creates and reuses caches itself, with `config.cache_store` and `config.cache_wait`. Off by default; see the README.

  Verified live through the gem on Vertex `us` with `gemini-3.8-flash` (2026-11-23): explicit create, get, update and use; `cache: true` twice with one create; streaming; a tool round trip with one create and both rounds cached; and `gemini-4-hydrogen` falling back uncached after its create 400s, with no second create. A request against a deleted cache returns 400 `INVALID_ARGUMENT` (not 404), so that status is retried only after a `get` of the cache returns 404.

## 3.25.0

### Added

- `Model::GEMINI_4_NEON` (`"gemini-4-neon"`, GA 2026-11-18). `GEMINI_FLASH`, `GEMINI_PRO` and `DEFAULT_MODEL` are unchanged.

  Google's notes match Hydrogen's (see 3.24.0): thinking levels `low` / `medium` / `high` (default) / `xhigh`, with `MINIMAL` and `thinkingBudget` returning 400. One 1,048,576-token window shared by input and output, at most 65,536 output tokens per synchronous request, implicit caching only (≥4,096 tokens) as of 2026-11, with Google listing TTL cache control from 2027-01-12, and `temperature` / `top_p` / `top_k` ignored. On Vertex it is served at `global`, `us` and `eu` only, and Google limits it to verified enterprise customers.

## 3.24.0

### Added

- `Model::GEMINI_4_HYDROGEN` (`"gemini-4-hydrogen"`, GA 2026-11-12) and `Model::GEMINI_4_CARBON` (`"gemini-4-carbon"`). `GEMINI_FLASH`, `GEMINI_PRO` and `DEFAULT_MODEL` are unchanged.

  Verified live on Vertex at the `us` multi-region (2026-11-12):
  - Hydrogen: text, usage, streaming, `thinking: { effort: }` low / default / `xhigh`, and tool-call round trips (one call, and three parallel calls). Parallel calls carry one `thoughtSignature`, on the first call only; it is returned unchanged on that call and its `functionResponse`, and Hydrogen accepts it.
  - Carbon: text and usage. `effort: "xhigh"` returns 400 (`Thinking level is unsupported`), and so does Argon (also tested live).

  Google's migration notes for Hydrogen (from 3.8 Flash):
  - It accepts `thinking: { effort: "xhigh" }` (sent as `XHIGH`) and defaults to `high`, not `medium`. Carbon and Argon cap at `high`. `MINIMAL` and `thinkingBudget` return 400.
  - `max_tokens` caps thinking plus answer, and input, thinking and output share one 1,048,576-token window. One synchronous request returns at most 65,536 tokens; this gem doesn't do long-decode continuation.
  - Explicit caching (`cachedContents`) is unsupported. Implicit caching applies to prompts of at least 4,096 tokens.
  - `temperature` / `top_p` / `top_k` are ignored.

## 3.23.0

### Added

- `Embed::Model::GEMINI_EMBEDDING_2` (`gemini-embedding-2`), the GA release of `gemini-embedding-2-preview` (GA 2026-04-22). Like the preview, Vertex calls go to `embedContent`. Vertex serves it at `global`, `us` and `eu` only, so a client on a single region such as `us-central1` needs a `config.locations` entry for it. The default model is unchanged.

## 3.22.0

### Added

- `config.locations` (or `Client.new(locations:)`): a Vertex location per model, e.g. `{ "gemini-3.8-flash" => "us", "gemini-2.5-flash" => "us-central1" }`. Chat (including streaming), Embed, Transcribe and Live derive the host from the model's location the way Google's SDKs do (`global` → `aiplatform.googleapis.com`, `us`/`eu` → `aiplatform.<loc>.rep.googleapis.com`, otherwise `<loc>-aiplatform.googleapis.com`). A mapped location is used as given, overriding the per-model defaults (Gemini transcribe's multi-region mapping, `chirp_2`'s `us-central1`, `chirp_3`'s `us`/`eu`).
- A model missing from the map raises `OmniAI::Google::UnknownLocationError` (`#model` names it) before any request. Nothing falls back to the default host.
- A client built with an explicit `host:` or `location_id:` ignores the map. With no map, requests are unchanged.

## 3.21.0

### Added

- `client.live` / `OmniAI::Google::Live`: Gemini Live sessions on Vertex (`BidiGenerateContent` over a WebSocket), for `gemini-3.8-live`. Streams PCM16 16 kHz audio in; yields audio (24 kHz), transcripts, tool calls, interruptions, voice activity, go-away, resumption updates, usage and a final `Closed`. `OmniAI::Tool`s run automatically (blocking by default). One reader thread per session over `websocket-driver` (new dependency); sends are thread-safe and bounded by `write_timeout:`; connects (TCP + TLS) time out after 10 s; idle connections are pinged so a dead path still yields `Closed`. A fresh access token is fetched per connection. `compression:` takes `true` or `trigger_tokens:` / `target_tokens:` (verified live: the re-billed context drops back under the target each time the next turn would pass the trigger). Never logs audio, transcripts or tool arguments. Verified live at `us` and `us-central1`; `global` does not serve the model.

## 3.20.0

### Added

- `gemini-3.5-transcribe` support in `Transcribe` (`Model::GEMINI_3_5_TRANSCRIBE`). Any `gemini-*` model is sent to Vertex `generateContent` at `global` or the `us`/`eu` multi-region (a zonal `location_id` maps to `us` by default). New options for these models only: `diarization:`, `word_timestamps:` and `vocabulary:`. `verbose_json` returns one segment per utterance with its speaker and word times. Chirp and the other Speech-to-Text models are unchanged, and passing the new options to them raises `ArgumentError`. Verified live at `us`: wav, m4a, Spanish, diarization, vocabulary, and a GCS upload over 10 MB. The README covers the experimental word timestamps, which dropped speech in live tests.

### Fixed

- `Embed` requested `https://<host>//v1/...` (doubled slash) because its path prefixed `/` to `client.path`, which already starts with one. Google tolerated it (verified live: 200), so embeddings worked, but the spec had pinned the wrong URL and broke under webmock 3.29. The path now matches `Chat`.

## 3.19.0

### Added

- `Model::GEMINI_4_ARGON` (`"gemini-4-argon"`), GA upstream as of 2026-10-13. Verified live on Vertex at `global` and at the `us` multi-region (`aiplatform.us.rep.googleapis.com`): text, usage, streaming, `thinking: { effort: }`, `responseSchema` and function calling. Single regions such as `us-central1` 404. `GEMINI_PRO` and `DEFAULT_MODEL` are unchanged.

  Google's migration notes for Argon: `temperature` / `top_p` / `top_k` are ignored, `max_tokens` covers thinking plus answer (raise any cap below 32,768), and hard prompts can run several minutes, so set `timeout:` to at least 15 minutes.

## 3.18.2

### Fixed

- **A failed batch transcription now raises instead of returning blank text.** Google can finish a `batchRecognize` operation while reporting an error for the file itself (e.g. Ogg Vorbis: "Audio data does not appear to be in a supported encoding"). The gem ignored that and returned `text: ""`. It now raises `OmniAI::Error` with Google's code and message.
- **Operation-level transcription errors no longer crash with `NoMethodError`.** "Operation failed" and "No operation name" raised `OmniAI::HTTPError` with a string, but `HTTPError` expects an HTTP response, so callers got `NoMethodError: undefined method 'status'`. Both now raise `OmniAI::Error` with the message.

## 3.18.1

### Fixed

- **Batch transcription no longer times out after 180 seconds on short audio.** The polling budget scales with file size but had a 180-second floor, and `chirp_3` batch jobs can queue for minutes regardless of length (a live 4-second clip exceeded 180s). The floor is now 600 seconds; the 3-hour ceiling is unchanged.
- **Uploaded audio is deleted when batch transcription fails.** Cleanup ran only after success, so a failed `batchRecognize` request or a polling timeout left the upload in the `<project_id>-speech-audio` bucket. Cleanup now runs in an `ensure`, keyed off the URI the gem uploaded rather than the operation metadata. A cleanup failure is logged and never replaces the transcript or the original error.

## 3.18.0

### Added

- A tool that returns an `OmniAI::Chat::File` (e.g. a PNG of a page) now sends it to the model as an `inlineData` part of the `functionResponse` (Gemini 3 multimodal function responses) instead of JSON-encoding the object. All other tool results are unchanged.

  ```ruby
  tool = OmniAI::Tool.new(->(page:) { OmniAI::Chat::File.new("page-#{page}.png", "image/png") }, name: "view_page", ...)
  ```

  Build the file from a path, not an open IO: history is re-serialized each round of the tool loop and an IO is read only once, so later rounds send an empty image.

## 3.17.0

### Fixed

- **`Client#vertex?` now recognises Google's multi-region endpoints.** The check was `@host.include?("aiplatform.googleapis.com")`, which misses `https://aiplatform.us.rep.googleapis.com` — the `<geo>.rep` host does not contain that substring. Vertex is served from three host shapes and only two of them matched:

  | Host | Before | After |
  | --- | --- | --- |
  | `aiplatform.googleapis.com` | vertex | vertex |
  | `us-central1-aiplatform.googleapis.com` | vertex | vertex |
  | `aiplatform.us.rep.googleapis.com` | **not vertex** | vertex |
  | `generativelanguage.googleapis.com` | not vertex | not vertex |

  Two things key off `vertex?`. `#default_version` picks `v1` for Vertex and otherwise defers to the config, so a client built with the multi-region host and an otherwise default config produced `/v1beta/projects/.../locations/...`, which 404s. And `Embed#endpoint` routes to `predict` / `embedContent` on Vertex and `batchEmbedContents` elsewhere, so an embedding against that host built a Gemini-API-shaped request.

  The match is now against the parsed hostname rather than a substring of the raw host, so a proxy whose path or query merely mentions a Vertex host no longer counts as Vertex.

### Upgrading

- A host that matched only by accident is no longer Vertex: a proxy URL containing `aiplatform.googleapis.com` in its **path or query**, or a lookalike domain such as `aiplatform.googleapis.com.example`. Those clients now defer to `OmniAI::Google.config.version` like any other custom host. A real proxy in front of Vertex should pass its own hostname and set `version:` explicitly.
- A **schemeless** host carrying a path — `aiplatform.googleapis.com/v1beta` — is no longer Vertex either. With no scheme there is no hostname to parse, so the anchored pattern matches the raw value and the path makes it fail. Give it a scheme (`https://aiplatform.googleapis.com/v1beta`) to keep it recognised.
- A host given in **uppercase** (`HTTPS://AIPLATFORM.GOOGLEAPIS.COM`) is now Vertex. The old substring test was case-sensitive and missed it.
- An application that sets `config.host` to a Vertex host was already getting `v1` through the config, so it sees no change — the fix matters for a client constructed with a Vertex `host:` while the config keeps its default.

## 3.16.0

### Added

- **`max_tokens:` now reaches Gemini as `generationConfig.maxOutputTokens`.** The gem previously built `generationConfig` from `@format`, `@temperature` and `@options[:thinking]` only, so a caller passing `max_tokens:` got no error, no warning, and no cap — the key was swallowed by the options splat and never sent. There was no configuration workaround either: `payload` merges `chat_options` *under* an explicit `generationConfig:` key, so one set there was always clobbered. Capping Gemini output was simply unreachable.

  ```ruby
  client.chat(prompt, model: "gemini-3.7-flash", max_tokens: 8_000)

  OmniAI::Google.configure { |config| config.chat_options[:max_tokens] = 8_000 }
  ```

  A per-call value wins over the configured one — the same precedence omniai-anthropic applies. The value is passed through unchanged: no floor is imposed, so the number a caller asks for is the number that reaches the wire. When the cap is hit, `finish_reason.reason` is `:length`.

  **Size it as thinking headroom plus expected answer.** Gemini spends this budget on thinking *before* emitting an answer, unlike Anthropic's answer-only ceiling. Measured on `gemini-3.7-flash`, a cap of 200 returned 196 output tokens of which 115 were thinking, leaving 81 characters of answer and `finishReason: MAX_TOKENS`. A cap sized to the expected answer alone will truncate healthy responses.

  `chat_options[:max_tokens]` is now excluded from the verbatim `chat_options` merge in `payload`, since `#generation_config` consumes and translates it. Left in, it reached the wire as an unknown top-level field and Gemini rejected the request with `Invalid JSON payload received. Unknown name "max_tokens": Cannot find field.` The merge *order* is unchanged — only this one key, which the gem now builds itself, is withheld.

### Upgrading

- Nothing to do. A caller that passes no `max_tokens:` and sets none in `chat_options` sends exactly the same payload as before.
- If you previously set `chat_options[:max_tokens]` on the Google config, it was making every request fail with a 400. Those requests now succeed and are capped at that value.

## 3.15.0

### Fixed

- **A streamed generation that never completes now raises instead of returning the fragment as an answer.** Two cases, both seen in production on `gemini-3.7-flash`:

  - A top-level `error` object arriving after the 200 was copied into the aggregate and returned as an empty, *successful* response. Now raises `OmniAI::Google::StreamError` with Google's code and status; its `#provider_message` carries Google's own message.
  - A stream ending with no `finishReason` **and** nothing but thinking now raises `OmniAI::Google::IncompleteStreamError`. Captured shape: one candidate, one part with `thought: true`, no `finishReason` key, no answer text.

  A missing `finishReason` alone is deliberately not enough: it would also condemn an unterminated stream that did deliver an answer, and discarding a usable answer in order to retry is the more expensive mistake. So a stream carrying text or a tool call still returns, with `finish_reason` left `nil` rather than fabricated. Check `finish_reason.nil?` with text present to alert on it.

  Neither error carries a `#response` (the request returned 200), so consumers that branch on that to decide retries will retry both. `IncompleteStreamError < StreamError`. Exception messages carry counts, flags, code and status only — never part text or Google's error message, both of which can echo request content. Google's message is on `StreamError#provider_message` for callers that want it.

  `MAX_TOKENS` and `SAFETY` are unchanged.

### Note for anyone upgrading from 3.13.x

**3.15.0 carries the `GEMINI_FLASH` alias float from 3.14.0** — the alias resolves to `gemini-3.8-flash`. Pin `Model::GEMINI_3_7_FLASH` to take this fix without moving models; see the 3.14.0 entry for the pricing-table warning.

## 3.14.0

### Added

- `Model::GEMINI_3_8_FLASH` (`"gemini-3.8-flash"`), GA upstream as of 2026-09-02. Verified live against Vertex: the id is listed in the publisher catalog in both `global` and `us-central1`, and a `generateContent` round-trip through this gem returns text and usage. There is no `-preview` suffix on this one, unlike the `gemini-3-flash-preview` / `gemini-3.1-pro-preview` ids.

### Changed

- **`GEMINI_FLASH` now points at `GEMINI_3_8_FLASH` (was `GEMINI_3_7_FLASH`), so `DEFAULT_MODEL` moves to `gemini-3.8-flash`.**

  This moves **two** kinds of caller, and the second is the one that surprises people:

  1. Anyone who omits `model:` — `DEFAULT_MODEL` is defined as `Model::GEMINI_FLASH`.
  2. **Anyone who passes `model: OmniAI::Google::Chat::Model::GEMINI_FLASH` explicitly.** The alias is not a pin. Naming it in your code reads like a choice and behaves like a subscription: it re-points on every minor release that floats it, including this one.

  Pin `Model::GEMINI_3_7_FLASH` — or any versioned constant — to stay where you are. If you resolve models through the alias anywhere that matters, this is the release to switch to an explicit constant.

  **If you keep a per-model pricing or cost table, add a `gemini-3.8-flash` row before you upgrade.** A float onto a model your table does not know about does not raise — it yields a nil price and renders as unpriced, so the first symptom is a billing report that looks wrong rather than an error anyone can catch.

  **Expect the same prompt to cost more.** 3.8 Flash is a thinking model, and since 3.12.0 `Usage#output_tokens` includes `thoughtsTokenCount`. Two independent measurements, at identical list rates:

  - On a one-word answer, 3.8 spent 106 thinking tokens against 3.7's 63 (a third run: 84). One prompt, not a benchmark.
  - On a production page-extraction workload, **3.8 at default cost 1.43x per page versus 3.7**, with thinking accounting for roughly 85% of output tokens.

  List price per token is unchanged from 3.7's introductory rate, so this is entirely a token-volume effect. Budget for it before you float, particularly on high-volume per-page work where a 1.43x on output is the whole margin.

## 3.13.0

### Fixed

- A client constructed with Vertex arguments now resolves the correct API version. `Client#initialize` defaulted `version:` to `OmniAI::Google.config.version`, which derives from the *config's* host rather than the client's, so a Vertex client built from constructor arguments inherited `v1beta` and produced `/v1beta/projects/.../locations/...` — a path that 404s against every regional Vertex endpoint. Callers had to pass `version: "v1"` explicitly for constructor-configured Vertex to work at all.

  Only the Vertex case is derived from the client's own host, via the existing `vertex?` predicate. Any other custom host — a proxy or gateway in front of the Gemini API — continues to defer to the configured version, so those callers are not silently moved off the version they were using. An explicit `version:` still wins in all cases.

  Note for anyone hitting the same 404: the regional host must also match the region in the path (`https://us-central1-aiplatform.googleapis.com` with `locations/us-central1`). That is deliberately not derived, because `locations/global` against the global host is a valid combination.

## 3.12.0

### Changed

- **`OmniAI::Chat::Usage#output_tokens` now includes thinking tokens on Gemini thinking models.** Gemini reports the answer as `candidatesTokenCount` and internal reasoning separately as `thoughtsTokenCount`, and bills both as output. This gem previously read `candidatesTokenCount` alone, so `output_tokens` excluded reasoning and understated billable output — substantially, since thinking is on by default on Gemini 3.x flash models. `output_tokens` is now `candidatesTokenCount + thoughtsTokenCount`, matching Anthropic and OpenAI, where reasoning is already counted in the output total and reported back only as a breakdown.

  **If you were adding `thoughtsTokenCount` yourself to compensate, remove it** — otherwise reasoning is counted twice. There is no error to catch: the number is simply wrong.

  The reasoning subset is available as `Usage#thinking_tokens`, and the raw `thoughtsTokenCount` remains reachable verbatim on `response.data`. Requires omniai >= 3.8.

  This also restores an invariant the gem previously broke. On responses whose `usageMetadata` reports only `promptTokenCount`, `candidatesTokenCount` and `thoughtsTokenCount`, `totalTokenCount` is the sum of the three — so `input_tokens + output_tokens` now equals `total_tokens`, where before it could not. Verified live against Vertex on both the streaming and non-streaming paths. Note the scope: `totalTokenCount` also carries buckets this serializer does not read, such as `toolUsePromptTokenCount` on tool-use responses, and the invariant is not claimed for those.

- `UsageSerializer.deserialize` returns `nil` when the payload carries no token counts at all, so `response.usage` can now be `nil` where it previously was a `Usage` with every field `nil`. Gemini sends a `usageMetadata` on every streamed chunk carrying only `trafficType` and populates the counts solely on the terminal chunk, so a stream that ends early assembles a payload whose key is present but whose counts never arrived. Presence of the key is not presence of usage.

  This does not introduce a new class of `nil`: `response.usage` is already `nil` whenever `usageMetadata` is absent entirely, so consumers that work today already nil-check. It makes an existing `nil` more frequent — and for a billing number a loud `nil` is better than an all-`nil` `Usage` that arithmetic silently turns into zero. The test is strictly "no count present", never "counts are falsy"; a reported `0` is a count and still builds a `Usage`.

### Fixed

- `OmniAI::Chat::Usage#serialize` emits `thoughtsTokenCount` and splits inclusive `output_tokens` back into `candidatesTokenCount`, so a usage payload round-trips. It previously wrote `output_tokens` into `candidatesTokenCount` and dropped the reasoning count entirely, making serialization lossy in both directions. The key is omitted when no reasoning is reported, matching Gemini, so payloads for non-thinking responses are unchanged.

Earlier changes are recorded in the GitHub releases.
