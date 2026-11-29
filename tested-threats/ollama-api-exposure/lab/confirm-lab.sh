#!/bin/sh
# Lab only, never for a reader's host. From a neighbour container on the same
# internal network: does the Ollama port answer GET /api/version?
# Prints the HTTP status, or "refused"/"curl-<exit>".
set -u
st="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 10 --connect-timeout 5 "http://$1:11434/api/version" 2>/dev/null)"; rc=$?
case "$rc" in 0) r="$st" ;; 7) r=refused ;; *) r="curl-$rc" ;; esac
echo "confirm: neighbour=$r"
