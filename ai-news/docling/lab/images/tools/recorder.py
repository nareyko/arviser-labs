#!/usr/bin/env python3
"""Recording sinkhole for the OpenCode 2.4 lab (Arviser). MIT licence.

Runs inside the lab's internal Docker network. Nothing is forwarded anywhere:
every name resolves to this container, every connection is answered locally
and closed. What is written to the log is the *name or address* the product
tried to reach, never request bodies, paths, headers or TLS payloads.

Listeners
  udp/53, tcp/53  DNS: logs the queried name; answers A with a lab IP
                  (STATIC map below) or with this container's IP; AAAA empty.
  tcp/80 + extra  plain HTTP: logs the Host header value only, answers 502.
  tcp/443 + extra TLS: logs the SNI from the ClientHello only, then closes.
  tcp/3128        forward proxy: logs CONNECT host:port or the absolute-URI
                  host only, answers 403.
  tcp/4873        tiny npm registry for the plugin auto-update check: serves
                  one fixture package from /fixtures; logs package name and
                  version asked for (that is the point of that sub-check).

Log: one JSON object per line in $LOG (default /out/egress.jsonl).
"""
import asyncio, base64, hashlib, json, os, socket, struct, sys, time

LOG = os.environ.get("LOG", "/out/egress.jsonl")
SELF_IP = os.environ.get("SELF_IP", "10.231.24.2")
# name -> IP for lab services; everything else -> SELF_IP
STATIC = dict(x.split("=", 1) for x in os.environ.get("STATIC", "").split(",") if "=" in x)
HTTP_PORTS = [int(p) for p in os.environ.get("HTTP_PORTS", "80,8080,11434,4318").split(",") if p]
TLS_PORTS = [int(p) for p in os.environ.get("TLS_PORTS", "443,8443,4317").split(",") if p]
FIXTURES = os.environ.get("FIXTURES", "/fixtures")
STATE = os.environ.get("STATE", "/state")  # file $STATE/latest picks the registry "latest" version


def log(kind, **kw):
    rec = {"utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "kind": kind}
    rec.update(kw)
    with open(LOG, "a") as f:
        f.write(json.dumps(rec, sort_keys=True) + "\n")


# ---------------- DNS ----------------
def dns_parse_name(data, off):
    labels = []
    while True:
        n = data[off]
        if n == 0:
            return ".".join(labels), off + 1
        if n & 0xC0:
            return ".".join(labels), off + 2
        labels.append(data[off + 1: off + 1 + n].decode("ascii", "replace"))
        off += 1 + n


def dns_answer(data, peer, proto):
    if len(data) < 12:
        return None
    tid, flags, qd = struct.unpack(">HHH", data[:6])
    if qd < 1:
        return None
    name, off = dns_parse_name(data, 12)
    qtype, qclass = struct.unpack(">HH", data[off: off + 4])
    question = data[12: off + 4]
    log("dns", proto=proto, client=peer, name=name.lower().rstrip("."), qtype=qtype)
    ans = b""
    ancount = 0
    if qtype == 1:  # A
        ip = STATIC.get(name.lower().rstrip("."), SELF_IP)
        ans = b"\xc0\x0c" + struct.pack(">HHIH", 1, 1, 5, 4) + socket.inet_aton(ip)
        ancount = 1
    hdr = struct.pack(">HHHHHH", tid, 0x8180, 1, ancount, 0, 0)
    return hdr + question + ans


class DNSUDP(asyncio.DatagramProtocol):
    def connection_made(self, t):
        self.t = t

    def datagram_received(self, data, addr):
        try:
            r = dns_answer(data, addr[0], "udp")
            if r:
                self.t.sendto(r, addr)
        except Exception as e:  # never crash the recorder
            log("error", where="dns-udp", err=str(e)[:200])


async def dns_tcp(reader, writer):
    peer = writer.get_extra_info("peername")[0]
    try:
        ln = struct.unpack(">H", await reader.readexactly(2))[0]
        r = dns_answer(await reader.readexactly(ln), peer, "tcp")
        if r:
            writer.write(struct.pack(">H", len(r)) + r)
            await writer.drain()
    except Exception as e:
        log("error", where="dns-tcp", err=str(e)[:200])
    writer.close()


# ---------------- TLS SNI ----------------
def parse_sni(data):
    try:
        if data[0] != 0x16:
            return None
        p = 5 + 4 + 2 + 32  # record hdr, handshake hdr, version, random
        sid = data[p]; p += 1 + sid
        cs = struct.unpack(">H", data[p:p + 2])[0]; p += 2 + cs
        cm = data[p]; p += 1 + cm
        ext_end = p + 2 + struct.unpack(">H", data[p:p + 2])[0]; p += 2
        while p + 4 <= ext_end:
            et, el = struct.unpack(">HH", data[p:p + 4]); p += 4
            if et == 0:
                q = p + 2
                nt, nl = data[q], struct.unpack(">H", data[q + 1:q + 3])[0]
                if nt == 0:
                    return data[q + 3:q + 3 + nl].decode("ascii", "replace")
            p += el
    except Exception:
        return None
    return None


def tls_handler(port):
    async def h(reader, writer):
        peer = writer.get_extra_info("peername")[0]
        try:
            data = await asyncio.wait_for(reader.read(4096), 5)
            sni = parse_sni(data)
            log("tls", client=peer, port=port, sni=sni, tls=bool(data[:1] == b"\x16"))
        except Exception as e:
            log("tls", client=peer, port=port, sni=None, note="no-clienthello:" + type(e).__name__)
        writer.close()
    return h


# ---------------- plain HTTP ----------------
async def read_head(reader):
    head = await asyncio.wait_for(reader.readuntil(b"\r\n\r\n"), 5)
    lines = head.decode("latin-1").split("\r\n")
    host = None
    for l in lines[1:]:
        if l.lower().startswith("host:"):
            host = l.split(":", 1)[1].strip()
    return lines[0], host


def http_handler(port):
    async def h(reader, writer):
        peer = writer.get_extra_info("peername")[0]
        try:
            first, host = await read_head(reader)
            log("http", client=peer, port=port, host=host, method=first.split(" ")[0])
        except Exception as e:
            log("http", client=peer, port=port, host=None, note=type(e).__name__)
        writer.write(b"HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
        await writer.drain(); writer.close()
    return h


async def proxy_handler(reader, writer):
    peer = writer.get_extra_info("peername")[0]
    try:
        first, host = await read_head(reader)
        method, target = first.split(" ")[:2]
        if method.upper() == "CONNECT":
            dest = target
        else:
            dest = target.split("://", 1)[-1].split("/", 1)[0]
        log("proxy", client=peer, method=method, dest=dest)
    except Exception as e:
        log("proxy", client=peer, note=type(e).__name__)
    writer.write(b"HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
    await writer.drain(); writer.close()


# ---------------- tiny npm registry ----------------
def registry_packument(name):
    base = os.path.join(FIXTURES, "plugin")
    try:
        latest = open(os.path.join(STATE, "latest")).read().strip()
    except OSError:
        latest = "1.0.0"
    versions = {}
    for v in sorted(os.listdir(base)):
        if v > latest:
            continue  # versions above "latest" are not published yet
        tgz = os.path.join(base, v, "pkg.tgz")
        if not os.path.exists(tgz):
            continue
        b = open(tgz, "rb").read()
        meta = json.load(open(os.path.join(base, v, "package", "package.json")))
        meta.update({"_id": f"{name}@{v}", "dist": {
            "tarball": f"http://registry.lab:4873/{name}/-/{name}-{v}.tgz",
            "shasum": hashlib.sha1(b).hexdigest(),
            "integrity": "sha512-" + base64.b64encode(hashlib.sha512(b).digest()).decode()}})
        versions[v] = meta
    return {"name": name, "dist-tags": {"latest": latest}, "versions": versions}


async def registry(reader, writer):
    peer = writer.get_extra_info("peername")[0]
    status, body, ctype = 404, b"{}", "application/json"
    try:
        first, host = await read_head(reader)
        path = first.split(" ")[1].split("?")[0]
        name = os.environ.get("PLUGIN_NAME", "arviser-lab-marker-plugin")
        if path.rstrip("/") == "/" + name:
            body = json.dumps(registry_packument(name)).encode(); status = 200
            log("registry", client=peer, what="packument", pkg=name)
        elif path.startswith(f"/{name}/-/{name}-") and path.endswith(".tgz"):
            v = path.rsplit("-", 1)[1][:-4]
            f = os.path.join(FIXTURES, "plugin", v, "pkg.tgz")
            if os.path.exists(f):
                body, status, ctype = open(f, "rb").read(), 200, "application/octet-stream"
            log("registry", client=peer, what="tarball", pkg=name, version=v, served=status == 200)
        else:
            log("registry", client=peer, what="other", pkg=path.strip("/").split("/")[0][:80])
    except Exception as e:
        log("error", where="registry", err=str(e)[:200])
    writer.write(f"HTTP/1.1 {status} X\r\nContent-Type: {ctype}\r\nContent-Length: {len(body)}\r\nConnection: close\r\n\r\n".encode() + body)
    await writer.drain(); writer.close()


async def main():
    loop = asyncio.get_running_loop()
    await loop.create_datagram_endpoint(DNSUDP, local_addr=("0.0.0.0", 53))
    servers = [await asyncio.start_server(dns_tcp, "0.0.0.0", 53),
               await asyncio.start_server(proxy_handler, "0.0.0.0", 3128),
               await asyncio.start_server(registry, "0.0.0.0", 4873)]
    for p in HTTP_PORTS:
        servers.append(await asyncio.start_server(http_handler(p), "0.0.0.0", p))
    for p in TLS_PORTS:
        servers.append(await asyncio.start_server(tls_handler(p), "0.0.0.0", p))
    log("start", self_ip=SELF_IP, static=STATIC, http_ports=HTTP_PORTS, tls_ports=TLS_PORTS)
    print("recorder ready", flush=True)
    await asyncio.gather(*(s.serve_forever() for s in servers))


if __name__ == "__main__":
    asyncio.run(main())
