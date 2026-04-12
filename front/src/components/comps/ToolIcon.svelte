<script lang="ts">
  const { iconName = "", size = 16 }: { iconName: string; size: number } = $props();

  const genericFallbackUrl = "/Wrench.svg";

  function resolveUrl(name: string): string {
    if (name.startsWith("mdi:")) {
      return `https://cdn.jsdelivr.net/npm/@mdi/svg@latest/svg/${name.slice(4)}.svg`;
    }
    if (name.startsWith("sh:")) {
      return `https://cdn.jsdelivr.net/gh/selfhst/icons/svg/${name.slice(3)}.svg`;
    }
    // si: prefix or no prefix, default to Simple Icons
    const slug = name.startsWith("si:") ? name.slice(3) : name;
    return `https://cdn.simpleicons.org/${slug}`;
  }

  const src = $derived(iconName ? resolveUrl(iconName) : genericFallbackUrl);
</script>

<img
  {src}
  alt={iconName ? iconName + " icon" : "Tool icon"}
  class="opacity-50"
  width={size}
  height={size}
  style="filter: brightness(0) invert(1);"
  onerror={(e) => {
    const target = e.currentTarget as HTMLImageElement;
    target.src = genericFallbackUrl;
  }}
/>
