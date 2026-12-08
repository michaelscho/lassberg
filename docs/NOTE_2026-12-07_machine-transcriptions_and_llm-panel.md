# Note: machine transcriptions and the browser LLM panel (2026-12-07)

This note is written for a Claude session in another project that wants to reuse or understand
what was built in the Laßberg repository (`/home/micha/github/lassberg`) on 2026-12-07. It has
two parts that are independent of each other. Part A describes how 839 machine transcriptions
were imported and labelled. Part B describes the multi-provider LLM integration of the static
Explore page, which is the part most likely to be reused elsewhere. All paths are relative to the
repository root unless they start with `/`. Nothing described here was committed during the
session, so check `git status` before relying on a file.

## Part A: import of machine transcriptions

### Starting point

`data/Transkriptionen_Production.zip` (36 MB, gitignored) is the delivery of an HTR production run
from 2026-11-28. Kraken segmented the lines and produced a draft, and `gemini-4-argon` recognised
the text. The archive holds 1,061 letter texts in `letters/<doc>.txt` (pages separated by
`=== <doc>_<NNN> ===`), a nested `pagexml.zip` with 3,524 line-aligned PageXML files, a per-page
`alignment_audit.csv` and a `SUMMARY.md`. 1,022 documents are named by register ID, and 839 of
those had no letter file and no transcription note.

### What was implemented

- `scripts/htr/import_production.py` (also `make htr-import`) reads the zip directly, including
  the nested PageXML zip, and is a dry run unless `--write` is given.
- For each of the 839 letters it writes `data/letters/<ID>.xml`. The header comes from the register
  entry. The body is `<div type="original" resp="#kraken #gemini">` with one `<p>` per page, a
  `<pb>` per page and an `<lb>` per line. There is no `<rs>` markup and no normalised, translated
  or summary div. `revisionDesc` holds two `change` entries with `status="draft"`.
- The text comes from the letter `.txt` (Gemini reading order). The PageXML is copied to
  `data/pagexml/<ID>/<ID>_NNN.xml`, and `<lb corresp>` points to a `TextLine` id only when the text
  line equals a PageXML line exactly. This linked 50,760 of 51,539 lines.
- A handwritten page for which Gemini returned nothing is written as
  `<gap reason="not-transcribed" unit="page" quantity="1"/>`. The 13 such pages are parsed from the
  table in `SUMMARY.md`, and they affect 11 of the imported letters.
- The register entry gets `<note type="transcription" subtype="own" ana="unchecked">`, and
  `scan` changes from `none` to `internal` (591 entries). `scripts/sync_letter_status.py --write`
  then derives `@change="preview_transcription"`.
- The script only overwrites files that contain the marker `resp="#kraken #gemini"`, and only with
  `--force`. It skips entries that already carry an `own` note of another quality.
- `build/htr/import_report.tsv` lists every imported letter with QA flags, missing pages and a
  date plausibility value (`date`, `year`, `none`, `undated`), which says whether the register date
  occurs in the text. 707 letters contain the date, and 83 contain neither day nor year.

### Labelling

The user does not want "silver" as a label for these texts. The new `@ana` value is `unchecked`.
The 242 BLB full texts still carry `ana="silver"`, and renaming them was offered but not decided.

- `oxygen-framework/lassberg/xslt/letter-to-html.xsl` shows a red banner "Machine transcription,
  not checked" and a source badge when `div/@resp` contains `#gemini` and the letter is not
  published. It also renders the page gap.
- `oxygen-framework/lassberg/xslt/letters.xsl` shows the badge "Maschinell, ungeprüft" and the
  button "Open Machine Transcription (unchecked)".
- The semantic search results on the Explore page do not mark machine text yet. This is open.

### Search and embeddings

- Words split at a line end are joined for search and embedding text. `=` and `¬` before an `<lb>`
  always join. `-` joins only when the next line starts lower-case and not with "und" or "oder".
  The same function `join_line_splits` exists in `src/build_search_index.py` and
  `scripts/parse_tei.py`, and the two must change together.
- `json/search_index.json` was rebuilt, and `make parse embed cluster rdf explore` was run. The
  corpus now has 1,125 full-text letters and 2,650 chunks per embedding model. `make graph` and
  `make sparql` (Docker) were not run.

### Findings worth knowing before reuse

- Agreement with existing edition texts was measured on 183 letters. The median character
  difference is 4.6 % against Transkribus transcriptions and 6.3 % against print texts.
- The larger risk is scan coverage. Some scans hold only part of a letter or a page from another
  document, and no automatic check catches this reliably. The date check is a hint only.
- 239 letters have gaps in their page numbers, mostly because slips and blank pages were filtered
  out upstream. Only the 13 blocked pages are real text losses.

## Part B: multi-provider LLM panel in a static page

### Constraints

The Explore page (`html/explore.html`) is a static site without a bundler or a backend. The user
supplies an API key, which is stored in `localStorage` and sent only to the chosen provider. All
calls are plain `fetch` from the browser, so every provider must accept CORS requests.

### Files

- `js/explore/llm-providers.js`: adapters, model listing, connection test, error explanation.
- `js/explore/graphrag.js`: `initAgentChat()` with the settings panel and chat controls.
- `js/explore/agent.js`: the JSON-action agent loop, its tools and system prompt.
- `html/explore.html` (panel `#panel-graphrag`) and `css/styles.css` (rules from `.llm-settings`).

### Providers

`PROVIDERS` has five entries: `anthropic`, `openai`, `google`, `ollama` and `custom`. Three wire
formats cover them.

- **OpenAI-compatible** (`openai`, `ollama`, `custom`): `POST {base}/chat/completions` and
  `GET {base}/models`. The `Authorization` header is omitted when no key is given, which local
  servers need. `ENDPOINT_PRESETS` suggests base URLs for the custom provider.
- **Anthropic**: `POST {base}/v1/messages` with `x-api-key`, `anthropic-version: 2023-06-01` and
  `anthropic-dangerous-direct-browser-access: true`. No sampling parameters are sent, because
  current Claude models reject them. `max_tokens` is 16000 because thinking counts against it.
  For `claude-fable-5-2`, `claude-fable-5-1`, `claude-opus-5-5`, `claude-opus-5` and
  `claude-sonnet-5-5` the request carries `fallbacks: "default"` with the beta header
  `server-side-fallback-2026-07-01`, and it is retried once without them if the API answers 400
  mentioning fallback or beta. `stop_reason: "refusal"` becomes an error with the category.
- **Google Gemini**: `POST {base}/v1beta/models/{model}:generateContent` with the key in the
  `x-goog-api-key` header. Parts with `thought: true` are dropped. A `promptFeedback.blockReason`
  or a safety finish reason becomes a refusal error.

### Behaviours that were needed in practice

- **Temperature:** OpenAI-compatible calls send `temperature: 0.2` first. A 400 that mentions
  temperature triggers one retry without it, and the model is remembered for the session.
- **Empty content:** Reasoning models behind vLLM, GPUStack or Ollama can return an empty
  `content`. The adapter strips `<think>…</think>`, takes the text after an unclosed block, and
  falls back to `message.reasoning_content` or `message.reasoning`. If nothing remains, the error
  names the non-empty message fields so the cause can be diagnosed.
- **Endpoint input:** `normalizeEndpoint()` strips trailing slashes and a pasted
  `/chat/completions` or `/models`.
- **Model list:** Non-chat models are filtered by name (embedding, reranker, audio, image and
  similar). Anthropic's order is kept, OpenAI is sorted by `created`, Gemini by name.
- **Errors:** `LlmError` carries a `kind` (`network`, `auth`, `not_found`, `rate_limit`,
  `bad_request`, `server`, `refusal`, `empty`, `aborted`, `config`). `explainError()` turns it into
  a sentence the reader can act on. Google answers an invalid key with 400, which is mapped to
  `auth`. A failed `fetch` is reported as unreachable server or CORS.
- **Stop:** `config.signal` is an `AbortSignal` that is passed to every `fetch`.

### Connection test and model choice

The user asked explicitly that no model is chosen automatically. `testConnection(config)` first
lists the models, which proves URL, CORS and key. It sends a one-line chat only when a model is
already chosen. The panel then has three visible states.

1. After "Test connection" without a model the status is amber: "Key and endpoint work. N models
   available. Choose a model."
2. Selecting a model in the dropdown tests exactly that model at once.
3. On success the settings collapse to one line such as "Ollama (local) · gemma4:e4b · connected".

The dropdown has an entry "Other (type a model ID)" for servers without a model list. The model
list, the model, the key and the endpoint are stored per provider under `llm_<name>_<provider>`,
and "Forget key" deletes them. A stored provider that no longer exists falls back to `anthropic`.

### CORS status (preflights checked 2026-12-07)

Anthropic, OpenAI, Google Gemini, OpenRouter, Mistral, Groq, DeepSeek and SAIA (AcademicCloud)
answer the preflight with 200 or 204 and allow the needed headers. SAIA was removed as a provider
entry at the user's request and remains reachable as a custom endpoint. A local Ollama answers
pages served from localhost and returns 403 for other origins unless `OLLAMA_ORIGINS` names them.

The Uni Bern GPUStack (`https://gpustack.unibe.ch/v1`, GPUStack v2.2.3) allows any origin and the
`Authorization` header. The user confirmed on 2026-12-07 that it works with a key. The first model test returned
an empty answer, which led to the reasoning-field fallback described above. After that fix the
chat worked. API keys are created in the
account menu of the web interface.

### Agent changes

- The SPARQL tool adds missing `PREFIX` declarations from `SPARQL_PREFIXES`, because small models
  forget them.
- The system prompt gained a counting example with a `Sent` and a `Received` action, a sentence
  that most full texts are unchecked machine transcriptions, and a rule to write valid JSON with
  typographic quotes.
- `parseAction()` tries `JSON.parse` on the whole reply first. `lenientAnswer()` rescues
  `{"answer": "…"}` replies that are not valid JSON. The usual cause is German quotation that opens
  with „ and closes with a plain ASCII quote, which ends the JSON string early.

### How it was tested

No real Anthropic, OpenAI or Gemini key was used. The checks were as follows.

- Live preflight requests with `curl -X OPTIONS` and an `Origin` header for every endpoint.
- A Node mock server that imitates the three wire formats, including a bad key, a missing model,
  a model that rejects temperature, a refusal, a safety block, an answer in `reasoning_content`
  and a server without a model list. 22 adapter cases pass.
- Playwright from `.venv-infra` drives the real page in headless Chromium against the mock server
  and the local Ollama. A research question to `gemma4:e4b` returned the correct count of 21
  letters from Laßberg to Wackernagel.
- The site is served with `python3 -m http.server 8791 --bind 127.0.0.1` from the repository root.
  Ports 8000 and 8765 were in use on the machine.

### Open points

- A test with real keys for Anthropic, OpenAI and Gemini is missing.
- The agent needs a model with a context window of well over 10,000 tokens, since the prompt has
  several thousand tokens and tool results reach 12,000 characters.
- The decision whether to keep the Anthropic `fallbacks` parameter is with the user.
- The local Ollama (v0.40.17, RTX 3060 with 12 GB) loads models with a context length of 4096
  tokens by default. The agent's system prompt has about 6,600 characters and tool results reach
  12,000 characters, so longer runs exceed that limit and Ollama truncates silently. Setting
  `OLLAMA_CONTEXT_LENGTH` to 16384 or more fixes this at the cost of more memory. Measured with a
  free GPU, `gemma4:e4b` and `qwen3:14b` each load 100 % into VRAM. Two models loaded at once, or
  other GPU work, push part of a model to the CPU (`ollama ps` shows the split).
