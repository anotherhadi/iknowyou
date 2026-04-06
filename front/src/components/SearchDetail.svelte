<script>
  import { onDestroy, onMount } from "svelte";
  import { RefreshCw, ChevronRight, Check, X, AlertTriangle } from "@lucide/svelte";
  import TtyOutput from "@src/components/comps/TtyOutput.svelte";

  let { id = null } = $props();

  let demo = $state(false);
  async function checkDemo() {
    try {
      const res = await fetch("/api/config");
      if (res.ok) {
        const data = await res.json();
        demo = data.demo === true;
      }
    } catch (_) {}
  }
  checkDemo();

  let resolvedId = $state("");

  let search = $state(null);
  let error = $state("");
  let pollTimeout = null;
  let pollDelay = $state(800);
  const POLL_MIN = 800;
  const POLL_MAX = 5000;

  let grouped = $derived(groupByTool(search?.events ?? []));
  let toolProgress = $derived(computeProgress(search?.planned_tools ?? [], grouped));
  let totalResults = $derived(
    (search?.planned_tools ?? []).reduce((sum, t) => sum + (t.result_count ?? 0), 0)
  );

  let sortedEntries = $derived((() => {
    const entries = Object.entries(grouped);
    const hasResults = ([toolName, d]) => {
      const count = search?.planned_tools?.find(t => t.name === toolName)?.result_count ?? null;
      return d.done && (count !== null ? count > 0 : d.output.length > 0);
    };
    const withResults = entries.filter(([n, d]) =>  hasResults([n, d]));
    const running     = entries.filter(([_, d]) => !d.done);
    const noResults   = entries.filter(([n, d]) =>  d.done && !hasResults([n, d]));
    return { withResults, running, noResults };
  })());

  function groupByTool(events) {
    const map = {};
    for (const e of events) {
      if (!map[e.tool]) map[e.tool] = { errors: [], output: "", done: false };
      if (e.type === "output")     map[e.tool].output += e.payload;
      else if (e.type === "error") map[e.tool].errors.push(e.payload);
      else if (e.type === "done")  map[e.tool].done = true;
    }
    return map;
  }

  function computeProgress(planned, grouped) {
    const skipped = planned.filter((t) => t.skipped);
    const active  = planned.filter((t) => !t.skipped);
    const errored = active.filter((t) => {
      const d = grouped[t.name];
      return d?.done && d.errors.length > 0 && d.output.length === 0;
    });
    const done    = active.filter((t) => grouped[t.name]?.done);
    const running = active.filter((t) => !grouped[t.name]?.done);
    const skippedTotal = skipped.length + errored.length;
    return { skipped, active, done, running, errored, skippedTotal };
  }

  async function refresh() {
    try {
      const res = await fetch(`/api/searches/${resolvedId}`);
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      search = await res.json();
      if (search.status !== "running") stopPolling();
    } catch (e) {
      error = e.message;
      stopPolling();
    }
  }

  function scheduleNext() {
    pollTimeout = setTimeout(async () => {
      await refresh();
      if (search?.status === "running") {
        pollDelay = Math.min(pollDelay * 2, POLL_MAX);
        scheduleNext();
      }
    }, pollDelay);
  }

  function startPolling()  { stopPolling(); pollDelay = POLL_MIN; scheduleNext(); }
  function stopPolling()   { if (pollTimeout) { clearTimeout(pollTimeout); pollTimeout = null; } }

  onMount(async () => {
    resolvedId = id ?? window.location.pathname.replace(/^\/search\//, "").replace(/\/$/, "");
    await refresh();
    if (search?.status === "running") startPolling();
  });
  onDestroy(stopPolling);

  let toast = $state(null); // { msg, type }

  async function cancel() {
    stopPolling();
    await fetch(`/api/searches/${resolvedId}`, { method: "DELETE" });
    toast = { msg: "Search cancelled.", type: "alert-warning" };
    setTimeout(() => { window.location.href = "/"; }, 2000);
  }

  function fmtDate(iso) {
    return new Date(iso).toLocaleString(undefined, {
      month: "short", day: "numeric",
      hour: "2-digit", minute: "2-digit", second: "2-digit",
    });
  }

  const STATUS_BADGE = {
    running:   "badge-warning",
    done:      "badge-success",
    cancelled: "badge-error",
  };

</script>

{#if error}
  <div class="alert alert-error gap-3"><AlertTriangle size={18} class="shrink-0" />{error}</div>

{:else if !search}
  <div class="flex justify-center py-16">
    <span class="loading loading-spinner loading-lg"></span>
  </div>

{:else}
  <div class="flex flex-wrap items-start justify-between gap-4 mb-6">
    <div class="min-w-0">
      <div class="flex items-center gap-3 mb-1 flex-wrap">
        <h1 class="font-mono text-xl sm:text-2xl font-bold truncate">{search.target}</h1>
        <span class="badge {STATUS_BADGE[search.status] ?? 'badge-ghost'} shrink-0">
          {#if search.status === "running"}
            <span class="loading loading-ring loading-xs mr-1"></span>
          {/if}
          {search.status}
        </span>
      </div>
      <div class="flex items-center gap-2 flex-wrap text-sm text-base-content/50">
        <span>{search.input_type}</span>
        {#if search.profile}
          <span class="badge badge-outline badge-sm font-semibold">{search.profile}</span>
        {/if}
        <span>· started {fmtDate(search.started_at)}</span>
        {#if search.status !== "running" && totalResults > 0}
          <span>· <span class="text-base-content/70 font-medium">{totalResults} result{totalResults !== 1 ? "s" : ""}</span></span>
        {/if}
      </div>
    </div>
    <div class="flex gap-2 shrink-0">
      <button class="btn btn-sm btn-ghost gap-1" onclick={refresh}>
        <RefreshCw size={14} /> Refresh
      </button>
      {#if search.status === "running"}
        <button class="btn btn-sm btn-error btn-outline gap-1" onclick={cancel}>
          <X size={14} /> Cancel
        </button>
      {/if}
    </div>
  </div>

  {#if search.planned_tools?.length > 0}
    <div class="card bg-base-200 shadow mb-6">
      <div class="card-body p-4 gap-3">

        <div class="flex items-center justify-between flex-wrap gap-2">
          <h2 class="text-xs uppercase tracking-widest text-base-content/50">Tools</h2>
          <div class="flex gap-3 text-sm">
            <span class="text-success font-mono">
              {toolProgress.done.length}/{toolProgress.active.length} done
            </span>
            {#if toolProgress.skippedTotal > 0}
              <span class="text-warning font-mono">
                {toolProgress.skippedTotal} skipped
              </span>
            {/if}
          </div>
        </div>
        <div class="w-full h-2 bg-base-300 rounded-full overflow-hidden flex relative">
          <div class="h-full bg-success    transition-all duration-500" style="width:{toolProgress.active.length > 0 ? (toolProgress.done.length - toolProgress.errored.length) / toolProgress.active.length * 100 : 0}%"></div>
          <div class="h-full bg-warning/70 transition-all duration-500" style="width:{toolProgress.active.length > 0 ? toolProgress.errored.length / toolProgress.active.length * 100 : 0}%"></div>
          {#if search.status === "running"}
            <div class="shimmer absolute inset-0 pointer-events-none"></div>
          {/if}
        </div>

        <details class="group">
          <summary
            class="flex items-center gap-1 cursor-pointer text-xs text-base-content/40
                   hover:text-base-content/70 transition-colors list-none select-none w-fit"
          >
            <ChevronRight size={12} class="transition-transform duration-200 group-open:rotate-90" />
            Show tools
          </summary>
          <div class="flex flex-wrap gap-2 pt-3">
            {#each search.planned_tools as t}
              {@const d = grouped[t.name]}
              {@const isErrored = d?.done && d.errors.length > 0 && d.output.length === 0}
              {#if t.skipped}
                <div class="tooltip" data-tip={t.reason}>
                  <span class="badge badge-warning badge-sm font">{t.name}</span>
                </div>
              {:else if isErrored}
                <div class="tooltip" data-tip={d.errors[0] ?? "error"}>
                  <span class="badge badge-warning badge-sm">{t.name}</span>
                </div>
              {:else if d?.done}
                <a href="/tools/{t.name}" class="badge badge-success badge-sm hover:badge-outline transition-all gap-1">
                  <Check size={10} />{t.name}
                </a>
              {:else if search.status === "running"}
                <a href="/tools/{t.name}" class="badge badge-ghost badge-sm hover:badge-outline transition-all">
                  <span class="loading loading-ring loading-xs mr-1"></span>{t.name}
                </a>
              {:else}
                <a href="/tools/{t.name}" class="badge badge-ghost badge-sm hover:badge-outline transition-all">
                  {t.name}
                </a>
              {/if}
            {/each}
          </div>
        </details>

        {#if demo}
          <p class="text-xs text-base-content/40 italic">Results shown are not exhaustive — demo mode only displays a subset of what the tools can find.</p>
        {/if}

      </div>
    </div>
  {/if}

  {#if Object.keys(grouped).length === 0 && search.status === "running"}
    <p class="text-base-content/40 text-sm text-center py-8">Waiting for results...</p>
  {:else if Object.keys(grouped).length === 0}
    <p class="text-base-content/40 text-sm text-center py-8">No results.</p>
  {:else}
    <div class="flex flex-col gap-4">

      {#each sortedEntries.withResults as [toolName, data]}
        {@render toolCard(toolName, data)}
      {/each}

      {#each sortedEntries.running as [toolName, data]}
        {@render toolCard(toolName, data)}
      {/each}

      {#if sortedEntries.noResults.length > 0}
        <details class="group">
          <summary
            class="flex items-center gap-2 cursor-pointer select-none list-none
                   text-sm text-base-content/40 hover:text-base-content/60 transition-colors"
          >
            <ChevronRight size={14} class="transition-transform duration-200 group-open:rotate-90" />
            No results
            <span class="font-mono text-xs">({sortedEntries.noResults.length})</span>
          </summary>
          <div class="flex flex-col gap-3 pt-3">
            {#each sortedEntries.noResults as [toolName, data]}
              {@render toolCard(toolName, data)}
            {/each}
          </div>
        </details>
      {/if}

    </div>
  {/if}
{/if}

{#snippet toolCard(toolName, data)}
  {@const toolStatus = search.planned_tools?.find((t) => t.name === toolName)}
  {@const resultCount = data.output.length > 0 ? (toolStatus?.result_count ?? null) : null}
  <div class="card bg-base-200 shadow">
    <details class="group" open>
      <summary class="card-body gap-3 p-4 cursor-pointer list-none">
        <div class="flex items-center gap-3 flex-wrap">
          <ChevronRight size={14} class="shrink-0 opacity-40 transition-transform duration-200 group-open:rotate-90" />
          <a href="/tools/{toolName}" class="font-bold hover:underline underline-offset-2" onclick={(e) => e.stopPropagation()}>
            {toolName}
          </a>
          {#if !data.done}
            <span class="badge badge-warning badge-sm">
              <span class="loading loading-ring loading-xs mr-1"></span>running
            </span>
          {:else if data.errors.length > 0 && data.output.length === 0}
            <span class="badge badge-error badge-sm">error</span>
          {:else}
            <span class="badge badge-success badge-sm">done</span>
          {/if}
          <span class="text-xs text-base-content/40 ml-auto">
            {#if resultCount === null}
              output
            {:else}
              {resultCount} result{resultCount !== 1 ? "s" : ""}
            {/if}
            {#if data.errors.length > 0}
              · <span class="text-error">{data.errors.length} error{data.errors.length !== 1 ? "s" : ""}</span>
            {/if}
          </span>
        </div>
      </summary>

      <div class="px-4 pb-4 flex flex-col gap-3">
        {#each data.errors as err}
          <div class="alert alert-error py-2 text-sm gap-2"><AlertTriangle size={14} class="shrink-0" />{err}</div>
        {/each}

        {#if data.output.length > 0}
          <TtyOutput output={data.output} />
        {:else if data.done && data.errors.length === 0}
          <p class="text-sm text-base-content/40">No results.</p>
        {/if}

      </div>
    </details>
  </div>
{/snippet}

{#if toast}
  <div class="toast toast-end toast-bottom z-50">
    <div class="alert {toast.type} shadow-lg">
      <span>{toast.msg}</span>
    </div>
  </div>
{/if}

<style>
  .shimmer {
    background: linear-gradient(
      90deg,
      transparent 0%,
      rgba(255, 255, 255, 0.18) 50%,
      transparent 100%
    );
    animation: shimmer 1.4s ease-in-out infinite;
  }

  @keyframes shimmer {
    from { transform: translateX(-100%); }
    to   { transform: translateX(100%); }
  }
</style>
