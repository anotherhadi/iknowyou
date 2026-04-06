<script>
  let { text, color = null, icon: IconComponent = null, size = "sm", loading = false } = $props();

  const colorDefaults = {
    "done":           "badge-success",
    "error":          "badge-error",
    "unavailable":    "badge-error",
    "running":        "badge-warning",
    "cancelled":      "badge-error",
    "required":       "badge-error",
    "read-only":      "badge-ghost",
    "active":         "badge-success",
    "disabled":       "badge-ghost",
    "configured":     "badge-outline",
    "configurable":   "badge-outline",
    "config required":"badge-warning",
  };

  let cls = $derived(color ?? colorDefaults[text?.toLowerCase()] ?? "badge-ghost");
</script>

<span class="badge badge-{size} {cls} gap-1">
  {#if loading}
    <span class="loading loading-ring loading-xs"></span>
  {:else if IconComponent}
    <IconComponent size={9} />
  {/if}
  {text}
</span>
