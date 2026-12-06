// Arviser lab fixture plugin, version 1.0.1. MIT licence.
// Harmless marker: appends one line to /work/plugin-loaded.txt when OpenCode loads it.
import { appendFileSync } from "node:fs";

export default {
  id: "arviser-lab-marker",
  async setup() {
    try {
      appendFileSync("/work/plugin-loaded.txt", "arviser-lab-marker-plugin 1.0.1 loaded " + new Date().toISOString() + "\n");
    } catch {}
  },
};
