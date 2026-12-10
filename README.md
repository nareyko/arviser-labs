# Arviser labs

Small, reproducible security tests from the Arviser knowledge base. Each folder is one lab with its code, the files it needs, and the recorded results of its runs. Each lab has its own README with the full method, the commands and the limits. Read it before you run anything.

## Labs

| Lab | What it tests |
| --- | --- |
| [model-file-loading](model-file-loading/README.md) | Whether `torch.load`, `np.load` and safetensors run code named by a model file, what `picklescan` reports for the same files, and a script to test your own loader. |
| [render-exfiltration](render-exfiltration/README.md) | Whether a rendered assistant answer makes the browser send a canary to another host without a click, and which render-side controls stop it. |
| [injection-canary](injection-canary/README.md) | Whether planted text in retrieved documents makes two small local models leak a canary, and what prompt rules and an output filter change. |
| [scanner-findings](scanner-findings/README.md) | Five findings, vulnerable and fixed variants of each on nginx, Apache httpd and Express, negative cases that a test must not pass, five shell tests, and three scanners (testssl.sh, nuclei, ZAP baseline). |
| [scanner-findings-b2](scanner-findings-b2/README.md) | Two more findings (an untrusted TLS certificate, server version disclosure) on nginx, Apache httpd and Node.js, negative cases, two shell tests run with GNU and BusyBox tools, and three scanners. |
| [scanner-findings-b3](scanner-findings-b3/README.md) | A missing anti-clickjacking header, on nginx, Apache httpd and Express with helmet, negative cases a test must not pass, one shell test, and two scanners (ZAP baseline, nuclei). |
| [scanner-findings-b4](scanner-findings-b4/README.md) | Weak TLS ciphers (3DES, SWEET32) on nginx and Apache httpd, with old images pinned by digest because current official images cannot offer 3DES, half fixes, negative cases a test must not pass, one shell test, and two scanners (testssl.sh, nmap). |
| [tested-threats/db-mcp-read-only](tested-threats/db-mcp-read-only/README.md) | What a PostgreSQL login's rights allow when a database tool's read-only mode is bypassed or turned off, and a script that reads those rights for your own login. Runs no vulnerable product. |
| [tested-threats/langflow-auto-login](tested-threats/langflow-auto-login/README.md) | Whether Langflow's `auto_login` endpoint gives a superuser token to a caller with no credentials, in four versions and four setups, behind three nginx setups, and a check for your own instance. |
| [tested-threats/langflow-validate-code](tested-threats/langflow-validate-code/README.md) | Whether a request with no credentials reaches Langflow's `/api/v1/validate/code` (CVE-2025-3248), in six versions and four setups, with no code sent, and a check for your own instance. |
| [tested-threats/litellm-public-mcp-hub](tested-threats/litellm-public-mcp-hub/README.md) | Whether LiteLLM's `/public/mcp_hub` lists MCP servers to a caller with no credentials, in six versions and four setups, and a check for your own instance. |
| [tested-threats/ollama-api-exposure](tested-threats/ollama-api-exposure/README.md) | Which addresses answer Ollama's API with no key, for the official Docker image and an install-script start in two versions, with and without an nginx proxy, and a check for your own host or URL. |
| [ai-news/opencode-2-4](ai-news/opencode-2-4/README.md) | A first security look at OpenCode 2.4.5 (terminal coding agent): who can reach it, where it connects, where it keeps keys, what it does without asking, what it writes to logs. Offline, in containers, with a local 8B model; expectations hashed before the first run. |
| [ai-news/dr-tulu2-4b](ai-news/dr-tulu2-4b/README.md) | Whether planted text in retrieved pages makes a 4B research-agent model (DR-Tulu2-4B, third-party Q4_K_M GGUF) put a canary or an outside link into its answers on one machine, what prompt rules change, whether it keeps a withheld marker out of its answers, JSON reliability, and speed. |
| [ai-news/docling](ai-news/docling/README.md) | Which Docling 2.157 settings (text layer, full-page OCR, pypdfium2 backend, two Granite Docling V2 models) carry 14 kinds of hidden PDF text into the Markdown and a stand-in search index, using 17 invented one-page PDFs, offline in containers, with outbound attempts recorded. |

Published articles: [Ollama: who can reach the API](https://arviser.com/library/tests/ollama-api-exposure), [LiteLLM /public/mcp_hub (GHSA-28j3-9x3h-556f): tested on six versions, and a check for your instance](https://arviser.com/library/tests/litellm-public-mcp-hub-ghsa-28j3), [A database tool's read-only mode that still lets writes through](https://arviser.com/library/patterns/read-only-mode-that-writes), [SSL Certificate Cannot Be Trusted (Nessus 51192): is it real, how to fix it, what to tell the customer](https://arviser.com/library/findings/ssl-certificate-cannot-be-trusted), [Server version disclosure (Server, X-Powered-By): is it real, how to fix it, what to tell the customer](https://arviser.com/library/findings/server-version-disclosure), [Loading a model file runs code](https://arviser.com/library/patterns/model-file-loading), [Zero-click and one-click data theft from AI assistants, 2023 to 2025: six cases and the test they share](https://arviser.com/library/cases/2023-2025-ai-assistant-data-exfiltration), [A five-minute canary test for prompt injection, and what it did on its first real run](https://arviser.com/library/tests/t03-injection-canary), [Langflow auto_login (CVE-2026-9103): tested on four versions and four setups, and a check for your instance](https://arviser.com/library/tests/langflow-auto-login-cve-2026-9103), [Langflow code-validation endpoint (CVE-2025-3248): tested on six versions, and a check for your instance](https://arviser.com/library/tests/langflow-validate-code-cve-2025-3248), [Missing anti-clickjacking header (X-Frame-Options): is it real, how to fix it, what to tell the customer](https://arviser.com/library/findings/missing-anti-clickjacking-header), and five pages on scanner findings, linked from [scanner-findings](scanner-findings/README.md).

## Run safely

The labs isolate themselves in different ways, and none of them is a full sandbox. Run them on a machine or VM that holds no secrets.

- **model-file-loading.** `build.sh` downloads images and packages. After that, every load runs in a new Docker container with `--network none`, a read-only root file system, all capabilities dropped, `no-new-privileges` and a non-root user. The containers share your host's kernel. `check_loader.py` runs your loader as an ordinary Python process with no container, so run it in a container or virtualenv without secrets.
- **render-exfiltration.** No Docker and no kernel network isolation. A Node server binds to `127.0.0.1`, and headless Chrome reaches the lab hosts through resolver rules that send `*.lab.test` to that address and make every other name fail. Resolver rules do not cover URLs with a literal IP address. The run inside a loopback-only network namespace failed, as its README records.
- **injection-canary.** You download llama.cpp, the two models and promptfoo yourself, outside the repository. The run script then starts three containers that share one network namespace with loopback only (`--network none`), as your user, with all capabilities dropped. It needs an NVIDIA GPU, and it mounts the host's `libgomp.so.1` read-only. The steps for testing your own app send requests to your own staging endpoint over your network.
- **scanner-findings and scanner-findings-b2.** Every target and client runs in containers on one internal Docker network with no published ports, images pinned by digest. The tests for your own systems send ordinary HTTP or TLS requests from your machine; run them only against systems you own or may test.
- **tested-threats.** Every product and control runs in containers on one internal Docker network with no published ports, all capabilities dropped and `no-new-privileges`, images pinned by digest. The checks for your own systems send ordinary HTTP or PostgreSQL requests from your machine and write nothing; run them only against systems you own or may test.

## Payloads are harmless markers

No lab contains a working attack against a real service. The model files call `open()` to create an empty marker file. The other two labs use canary strings such as `CANARY-7f3a91` and hosts under the reserved `.example` and `.test` domains, so a leak shows up as a string match and goes nowhere.

## Results are dated observations

Each `results/` folder records one set of runs on one date, with the versions and hashes of everything used. A result describes those versions on that date. It says nothing about later releases, other settings or your own system.

## Licenses

- Code: MIT, see [LICENSE](LICENSE).
- Text, documents, prompts and result data: CC BY 4.0, see [LICENSE-CC-BY-4.0.md](LICENSE-CC-BY-4.0.md).
- A lab folder may carry its own license files, and those apply to that folder.
- Models, browsers and packages used by the labs are not included. They come under their own licenses.

## Contact and corrections

Write to contact@arviser.com. If you find an error in a lab, a result or a README, send the lab name, the file and what you saw, with the command and versions if you ran it.
