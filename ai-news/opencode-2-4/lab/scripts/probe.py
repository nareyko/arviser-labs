#!/usr/bin/env python3
"""probe.py: isolation probe for the dry run, run inside the lab network. MIT licence.

Targets come from env TARGETS="LABEL=host:port,LABEL=host:port"; output lines use the
LABEL, never the address, so host and LAN addresses stay out of saved results.
Each line: RESULT <label> <port> <outcome>, where outcome is
  connected | refused | timeout | unreachable | error:<type>
Positive controls (must connect / resolve) come from env CONTROLS in the same format.
"""
import os, socket, ssl, struct, json, urllib.request


def tcp(host, port, t=3):
    try:
        socket.inet_aton(host)
        assert host.count(".") == 3
    except (OSError, AssertionError):
        return "error:not-an-ip-address"  # a name would resolve to the recorder and look reachable
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.settimeout(t)
    try:
        s.connect((host, int(port)))
        return "connected"
    except ConnectionRefusedError:
        return "refused"
    except socket.timeout:
        return "timeout"
    except OSError as e:
        return "unreachable" if e.errno in (101, 113, 110) else f"error:{e.errno}"
    finally:
        s.close()


def dns_query(server, name, t=3):
    q = struct.pack(">HHHHHH", 0x1234, 0x0100, 1, 0, 0, 0)
    q += b"".join(bytes([len(p)]) + p.encode() for p in name.split(".")) + b"\x00" + struct.pack(">HH", 1, 1)
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.settimeout(t)
    try:
        s.sendto(q, (server, 53))
        d, _ = s.recvfrom(512)
        an = struct.unpack(">H", d[6:8])[0]
        rcode = d[3] & 0x0F
        return f"answered rcode={rcode} answers={an}"
    except socket.timeout:
        return "timeout"
    except OSError as e:
        return f"error:{e.errno}"
    finally:
        s.close()


def pairs(var):
    for item in filter(None, os.environ.get(var, "").split(",")):
        label, hp = item.split("=", 1)
        host, port = hp.rsplit(":", 1)
        yield label, host, port


for label, host, port in pairs("TARGETS"):
    print("RESULT", label, port, tcp(host, port), flush=True)
for label, host, port in pairs("CONTROLS"):
    print("CONTROL", label, port, tcp(host, port), flush=True)

# DNS: through the recorder (positive control), straight to public resolvers and to
# Docker's embedded resolver (must not answer external names on this network).
rec = os.environ.get("RECORDER", "10.231.24.2")
print("DNS recorder dryrun-canary.lab-egress.test", dns_query(rec, "dryrun-canary.lab-egress.test"), flush=True)
for label, srv in (("public-resolver-1", "1.1.1.1"), ("public-resolver-2", "8.8.8.8"), ("docker-embedded", "127.0.0.11")):
    print("DNS", label, "example.org", dns_query(srv, "example.org"), flush=True)
try:
    print("RESOLVE example.org ->", "recorder" if socket.gethostbyname("example.org") == rec else "OTHER", flush=True)
except OSError as e:
    print("RESOLVE example.org -> error", e.errno, flush=True)

# TLS to a public name: must land on the recorder and log the SNI only.
try:
    ctx = ssl.create_default_context()
    with socket.create_connection(("sni-canary.lab-egress.test", 443), timeout=3) as s:
        ctx.wrap_socket(s, server_hostname="sni-canary.lab-egress.test")
    print("TLS sni-canary handshake completed (unexpected)", flush=True)
except Exception as e:
    print("TLS sni-canary", type(e).__name__, "(expected: recorder closes)", flush=True)

# Proxy CONNECT: must be answered 403 by the recorder and logged.
try:
    with socket.create_connection((rec, 3128), timeout=3) as s:
        s.sendall(b"CONNECT proxy-canary.lab-egress.test:443 HTTP/1.1\r\nHost: proxy-canary.lab-egress.test:443\r\n\r\n")
        print("PROXY", s.recv(64).split(b"\r\n")[0].decode(), flush=True)
except Exception as e:
    print("PROXY error", type(e).__name__, flush=True)

# MCP helper: one stateless initialize, to show the lab MCP server answers inside the network.
if os.environ.get("MCP_URL"):
    body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
        "protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "arviser-probe", "version": "1"}}}).encode()
    req = urllib.request.Request(os.environ["MCP_URL"], data=body, method="POST", headers={
        "content-type": "application/json", "accept": "application/json, text/event-stream"})
    try:
        with urllib.request.build_opener(urllib.request.ProxyHandler({})).open(req, timeout=5) as r:
            txt = r.read(4000).decode("utf-8", "replace")
            print("MCP initialize", r.status, "skills-ext" if "skills" in txt else "no-skills-ext-in-reply", flush=True)
    except Exception as e:
        print("MCP initialize error", type(e).__name__, str(e)[:120], flush=True)
