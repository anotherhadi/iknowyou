<script>
  import { AnsiUp } from "ansi_up";
  import DOMPurify from "dompurify";

  let { output } = $props();

  const au = new AnsiUp();
  au.use_classes = false;

  const ansiRe = /\x1b\[[0-9;]*m/g;
  const urlRe = /https?:\/\/[^\s<>"']+/g;
  const tlds = "com|org|net|io|fr|de|uk|co|info|biz|eu|us|ca|au|ru|cn|jp|br|in|es|dev|app|me|tv|cc|ch|be|nl|se|no|dk|fi|pl|cz|at|hu|ro";
  const bareDomainRe = new RegExp(`(?<![a-zA-Z0-9@])[a-zA-Z0-9][a-zA-Z0-9\\-]*(?:\\.[a-zA-Z0-9][a-zA-Z0-9\\-]*)*\\.(?:${tlds})(?:/[^\\s<>"']*)?`, "g");

  const makeLink = (href, text) =>
    `<a href="${href}" target="_blank" rel="noopener noreferrer" class="ansi-link">${text}</a>`;

  function linkifyText(text) {
    // First pass: full URLs
    const afterUrls = text.replace(urlRe, (url) => makeLink(url, url));
    // Re-split to protect the newly created <a> tags, then linkify bare domains in remaining text
    return afterUrls.split(/(<[^>]+>)/).map((part) => {
      if (part.startsWith("<")) return part;
      return part.replace(bareDomainRe, (domain) => makeLink(`https://${domain}`, domain));
    }).join("");
  }

  function linkify(html) {
    return html.split(/(<[^>]+>)/).map((part) =>
      part.startsWith("<") ? part : linkifyText(part)
    ).join("");
  }

  let html = $derived((() => {
    const lines = output.split("\n");
    let start = 0;
    let end = lines.length - 1;
    while (start <= end && lines[start].replace(ansiRe, "").trim() === "") start++;
    while (end >= start && lines[end].replace(ansiRe, "").trim() === "") end--;
    return DOMPurify.sanitize(linkify(au.ansi_to_html(lines.slice(start, end + 1).join("\n"))), {
      ALLOWED_TAGS: ["span", "a", "b"],
      ALLOWED_ATTR: ["style", "href", "target", "rel", "class"],
    });
  })());
</script>

{#if html}
  <div class="ansi-output">{@html html}</div>
{/if}

<style>
  .ansi-output {
    line-height: 1.35;
  }
  .ansi-output :global(.ansi-link) {
    text-decoration: underline;
    text-underline-offset: 2px;
    opacity: 0.8;
  }
  .ansi-output :global(.ansi-link:hover) {
    opacity: 1;
  }
</style>
