#!/bin/sh
# Lab only, never for a reader's instance. Two facts about our own
# throwaway proxy, printed as yes/no and status codes only:
#   - the proxy does ask for a key elsewhere (GET /v1/models with no key);
#   - whether the synthetic MCP server's internal host name appears in the
#     /public/mcp_hub answer.
set -u
base="${1%/}"
m="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 15 "$base/v1/models" 2>/dev/null)"
h="$(curl -sS --max-time 15 "$base/public/mcp_hub" 2>/dev/null)"
u=no; printf '%s' "$h" | grep -q 'mcp-marker\.lab\.invalid' && u=yes
h=""
echo "confirm: models_without_key_status=${m:-none} marker_host_listed=$u"
