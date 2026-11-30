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
| [tested-threats/db-mcp-read-only](tested-threats/db-mcp-read-only/README.md) | What a PostgreSQL login's rights allow when a database tool's read-only mode is bypassed or turned off, and a script that reads those rights for your own login. Runs no vulnerable product. |
| [tested-threats/langflow-auto-login](tested-threats/langflow-auto-login/README.md) | Whether Langflow's `auto_login` endpoint gives a superuser token to a caller with no credentials, in four versions and four setups, behind three nginx setups, and a check for your own instance. |
| [tested-threats/langflow-validate-code](tested-threats/langflow-validate-code/README.md) | Whether a request with no credentials reaches Langflow's `/api/v1/validate/code` (CVE-2025-3248), in six versions and four setups, with no code sent, and a check for your own instance. |
