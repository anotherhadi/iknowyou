<script>
  import { ChevronDown } from "@lucide/svelte";

  let {
    options = [],
    placeholder = "",
    selected = null,
    onselect,
    size = "sm", // "xs" | "sm" | ""
  } = $props();

  let open = $state(false);
  let query = $state("");
  let container;
  let input = $state();

  let filtered = $derived(options.filter((o) =>
    o.toLowerCase().includes(query.toLowerCase())
  ));

  function select(value) {
    onselect?.(value);
    open = false;
    query = "";
  }

  function toggle() {
    open = !open;
    if (open) setTimeout(() => input?.focus(), 0);
  }
</script>

<svelte:window onmousedown={(e) => {
  if (container && !container.contains(e.target)) {
    open = false;
    query = "";
  }
}} />

<div class="relative" bind:this={container}>
  <button
    type="button"
    class="btn btn-ghost btn-{size} gap-1 font-normal"
    onclick={toggle}
  >
    <ChevronDown size={11} />
    {selected ?? placeholder}
  </button>

  {#if open}
    <div
      class="absolute z-50 top-full left-0 mt-1 w-52 bg-base-300 rounded-box shadow-xl border border-base-content/10 flex flex-col"
    >
      <div class="p-2 border-b border-base-content/10">
        <input
          bind:this={input}
          type="text"
          class="input input-bordered input-xs w-full"
          placeholder="Search..."
          bind:value={query}
          onkeydown={(e) => { if (e.key === "Escape") { open = false; query = ""; } }}
        />
      </div>
      <ul class="max-h-48 overflow-y-auto p-1">
        {#if filtered.length === 0}
          <li class="px-3 py-2 text-xs text-base-content/40 text-center">No results</li>
        {:else}
          {#each filtered as option}
            <li>
              <button
                type="button"
                class="w-full text-left px-3 py-1.5 text-sm font-mono rounded-btn transition-colors
                       {option === selected ? 'bg-primary/15 text-primary font-semibold' : 'hover:bg-base-content/10'}"
                onclick={() => select(option)}
              >
                {option}
              </button>
            </li>
          {/each}
        {/if}
      </ul>
    </div>
  {/if}
</div>
