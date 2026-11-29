# Third-party material in this lab

| Path | What | Licence and owner |
| --- | --- | --- |
| `results/2026-11-29/source/` | Copies of Ollama files at tags v0.40.19 and v0.1.34 (`install.sh`, `Dockerfile`, docs, Go source), named `<tag>__<path>` | MIT, Copyright (c) Ollama; licence text in `results/2026-11-29/source/v0.40.19__LICENSE` |
| `results/2026-11-29/*/logs/*.log` | Output of Ollama and nginx containers (start-up lines, a public key Ollama generated in a throwaway container) | Program output of Ollama (MIT) and nginx (2-clause BSD), unchanged |
| `results/2026-11-29/registry-config/image-env.txt` | Fields from the Docker Hub image configs of `ollama/ollama` | Metadata, quoted |

Everything else: our code under MIT (`../LICENSE`), our text and results under CC BY 4.0.
