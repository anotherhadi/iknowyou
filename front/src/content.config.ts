import { defineCollection, z } from "astro:content";
import { glob } from "astro/loaders";

const cheatsheets = defineCollection({
  loader: glob({ pattern: "**/*.md", base: "./src/content/cheatsheets" }),
  schema: z.object({
    title: z.string(),
    description: z.string().optional(),
    order: z.number().optional(),
    tags: z.array(z.string()).optional(),
  }),
});

export const collections = { cheatsheets };
