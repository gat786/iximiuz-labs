---
kind: tutorial

title: |-
  Writing Raw HTTPs Requests

description: |-
  This tutorial shows what a raw HTTP request looks like and how to craft different variants of it without using any programming languages or SDKs

categories:
- networking
- linux

tagz:
- http
- tcp
- sockets


createdAt: 2026-12-24
updatedAt: 2026-12-24

# cover: __static__/cover.png

playground:
  name: docker

tasks:
  run_sample_service:
    init: true
    machine: docker-01
    user: laborant
    run: |
      docker run -d \
        -e PORT=9000 \
        -p 9000:9000 \
        ghcr.io/gat786/socat-introduction/python-app:latest

  create_body_file:
    init: true
    machine: docker-01
    user: laborant
    run: |
      cat > body.txt <<EOF
      hello world! this is ganesh here!
      EOF

  verify_socat_listening:
    machine: docker-01
    user: root
    run: |
      ss -Hltnp 'sport = :8181' | grep -q '"socat"'
    hintcheck: |
      if ss -Hltn 'sport = :8181' | grep -q .; then
        echo "Something listens on port 8181, but it is not socat."
      elif pgrep -x socat >/dev/null; then
        echo "The socat process is running, but it does not listen on port 8181."
      fi
      exit 0

  verify_request_captured:
    machine: docker-01
    user: root
    needs:
    - verify_socat_listening
    run: |
      FILE=/home/laborant/request.txt
      [ -s "${FILE}" ] || exit 1
      head -n 1 "${FILE}" | grep -qE '^GET /[^ ]* HTTP/1\.[01]' || exit 1
      grep -qi '^User-Agent: curl/' "${FILE}"
    hintcheck: |
      FILE=/home/laborant/request.txt
      if [ ! -e "${FILE}" ]; then
        echo "The ${FILE} file does not exist yet. Start socat in the home directory and send a request with curl."
      elif [ ! -s "${FILE}" ]; then
        echo "The ${FILE} file is empty. Send a request to port 8181 with curl."
      elif ! head -n 1 "${FILE}" | grep -qE '^GET '; then
        echo "The captured request is not a GET request."
      else
        echo "The captured request does not come from curl."
      fi
      exit 0

---

_This tutorial shows what a raw HTTP request looks like and how to craft different variants of it without using any programming languages or SDKs_

Docs and Reference:
- [Socat Manual](https://man7.org/linux/man-pages/man1/socat.1.html)
- [HTTP Message Exchange Example](https://www.rfc-editor.org/rfc/rfc9110.html#name-example-message-exchange)


HTTP or HyperText Transfer Protocol is a protocol or a system designed on top of Transmission Control Protocl or TCP which enables the modern internet. In simple terms, a linux process opens up a TCP port, binds itself to it and keeps on listening to incoming bytes to that port. Whenever a message is received, it verifies that the message is a proper HTTP Request, and if it is able to understand and parse it, it responds with an HTTP Response.

Programming languages like Python and HTTP frameworks like FastAPI make it so that someone has to never look at what happens underneath and still work with it. In this tutorial we explore what a standard request looks like, send in a raw one without any client and then send a little modified version of that raw request.

Lets begin with trying to understand what a raw version of HTTP Request and Response looks like below -

::image-box
---
:src: ./__static__/http-message-anatomy.svg
---
HTTP Request and Response structure
::

Lets start by opening a TCP socket with [socat](https://man7.org/linux/man-pages/man1/socat.1.html) and using cURL to raise a request to it. Using Socat we can capture the incoming request that cURL generates when we use it.

```
socat TCP-LISTEN:8181,reuseaddr,fork CREATE:request.txt
```

::simple-task
---
:tasks: tasks
:name: verify_socat_listening
---
#active
Waiting for socat to listen on TCP port 8181...

#completed
Socat is listening on port 8181 and is ready to capture requests.
::

Now make a request to that endpoint using curl, and read the request.txt file that socat writes containing raw http request.

```
curl localhost:8181/
```

::simple-task
---
:tasks: tasks
:name: verify_request_captured
---
#active
Waiting for a GET request from curl to appear in the request.txt file...

#completed
The request.txt file holds the raw GET request that curl sent.
::
