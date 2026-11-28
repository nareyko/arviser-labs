#!/bin/sh
# Lab PKI for the certificate-trust finding. Writes keys and certificates into $1.
# Run inside the pinned nginx image (OpenSSL 3.5.9) with --network none; run-lab.sh does this.
# Nothing here is a real CA. Keys are generated per run and never committed.
#
# Root A is the only root the test client trusts (CAFILE). Root B is a CA nobody trusts.
# Names on the good certificate: the lab host names the tests connect to.
set -eu
d=$1
cd "$d"
SANS="DNS:ngx-cert,DNS:apache-cert,DNS:app-cert,DNS:app-cert-full"

cat > ca.ext <<'EOF'
basicConstraints=critical,CA:true,pathlen:0
keyUsage=critical,keyCertSign,cRLSign
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid
EOF
leafext() { # file san
  cat > "$1" <<EOF
basicConstraints=critical,CA:false
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid
subjectAltName=$2
EOF
}
leafext leaf.ext "$SANS"
leafext wrong.ext "DNS:other.lab.test"

root() { # name subject
  openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj "$2" \
    -addext "basicConstraints=critical,CA:true" -addext "keyUsage=critical,keyCertSign,cRLSign" \
    -keyout "$1.key" -out "$1.pem" 2>/dev/null
}
csr() { # name subject
  openssl req -new -newkey rsa:2048 -nodes -subj "$2" -keyout "$1.key" -out "$1.csr" 2>/dev/null
}
sign() { # name ca ext [dates...]
  n=$1; ca=$2; ext=$3; shift 3
  openssl x509 -req -in "$n.csr" -CA "$ca.pem" -CAkey "$ca.key" -CAcreateserial -extfile "$ext" "$@" -out "$n.pem" 2>/dev/null
}

# Subjects with a comma and spaces, to check that the test compares names correctly.
root rootA "/O=Lab Trust, Inc./CN=Lab Root A"
csr intA "/O=Lab Trust, Inc./CN=Lab Intermediate A"; sign intA rootA ca.ext -days 30
root rootB "/O=Nobody Trusts Me/CN=Lab Root B"
csr intB "/O=Nobody Trusts Me/CN=Lab Intermediate B"; sign intB rootB ca.ext -days 30

# Good leaf from intermediate A. privkey.pem, cert.pem, chain.pem and fullchain.pem follow certbot's names.
csr good "/CN=ngx-cert"; sign good intA leaf.ext -days 30
cp good.key privkey.pem; cp good.pem cert.pem; cp intA.pem chain.pem
cat good.pem intA.pem > fullchain.pem
# Same leaf sent with the wrong intermediate (B), as after a CA rotated its intermediates.
cat good.pem intB.pem > wrong-intermediate.pem
# Expired and not-yet-valid leaves, full chain.
csr expired "/CN=ngx-cert"; sign expired intA leaf.ext -not_before 20200101000000Z -not_after 20210101000000Z
cat expired.pem intA.pem > expired-fullchain.pem
csr notyet "/CN=ngx-cert"; sign notyet intA leaf.ext -not_before 20300101000000Z -not_after 20310101000000Z
cat notyet.pem intA.pem > notyet-fullchain.pem
# Leaf for another name, full chain.
csr wrongname "/CN=other.lab.test"; sign wrongname intA wrong.ext -days 30
cat wrongname.pem intA.pem > wrongname-fullchain.pem
# Leaf from the untrusted CA, full chain.
csr untrusted "/CN=ngx-cert"; sign untrusted intB leaf.ext -days 30
cat untrusted.pem intB.pem > untrusted-fullchain.pem
# The same chain with the untrusted root appended (what nuclei untrusted-root-certificate needs to fire).
cat untrusted.pem intB.pem rootB.pem > untrusted-withroot.pem
# Self-signed leaf with the right names.
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj "/CN=ngx-cert" -addext "subjectAltName=$SANS" \
  -keyout selfsigned.key -out selfsigned.pem 2>/dev/null
# Client trust files: root A only (the normal case), and root A plus intermediate A
# (a client whose store already holds the intermediate; the false-negative case).
cp rootA.pem trust-root.pem
cat rootA.pem intA.pem > trust-root-and-intermediate.pem
rm -f ./*.csr ./*.srl
chmod 644 ./*
