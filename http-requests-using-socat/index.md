---
kind: tutorial

title: |-
  Raw HTTP Requests & Responses (HTTP 1.1)

description: |-
  This tutorial shows what a raw HTTP request looks like and how to craft different variants of it in a text file without using any programming languages or SDKs.

categories:
- networking
- linux

tagz:
- http
- tcp
- sockets


createdAt: 2026-12-24
updatedAt: 2026-12-31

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
        --name pyapp \
        ghcr.io/gat786/socat-introduction/python-app:sha-c24d2ca

  create_body_file:
    init: true
    machine: docker-01
    user: laborant
    run: |
      cat > /home/laborant/body.txt <<EOF
      hello world! this is ganesh here!
      EOF

  create_body_json:
    init: true
    machine: docker-01
    user: laborant
    run: |
      cat > /home/laborant/body.json <<EOF
      {"message":"hello"}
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

  verify_manual_request:
    machine: docker-01
    user: root
    run: |
      FILE=/home/laborant/manual-request.txt
      [ -s "${FILE}" ] || exit 1
      head -n 1 "${FILE}" | grep -qE '^GET /[^ ]* HTTP/1\.[01]'
    hintcheck: |
      FILE=/home/laborant/manual-request.txt
      if [ ! -e "${FILE}" ]; then
        echo "The manual-request.txt file does not exist yet. Write a raw GET request into it."
      elif [ ! -s "${FILE}" ]; then
        echo "The manual-request.txt file is empty. Write a raw GET request into it."
      else
        echo "The first line of manual-request.txt is not a valid GET request line."
      fi
      exit 0

  verify_path_request:
    machine: docker-01
    user: root
    run: |
      docker logs pyapp 2>&1 | grep -q "Path solved"
    hintcheck: |
      echo "Edit manual-request.txt into a POST request to the /paths endpoint (or a path below it), then send it with socat."
      exit 0

  verify_body_request:
    machine: docker-01
    user: root
    run: |
      docker logs pyapp 2>&1 | grep -q "Body solved"
    hintcheck: |
      echo "Edit manual-request.txt into a POST request with a ping message as the body, the right Content-Type and Content-Length headers, then send it with socat."
      exit 0

---

_This tutorial shows what a raw HTTP request looks like and how to craft different variants of it without using any programming languages or SDKs_

## Introduction

HTTP (HyperText Transfer Protocol) is a protocol built on top of TCP (Transmission Control Protocol). In simple terms, a Linux process binds to a TCP port and listens for incoming bytes. Whenever a message arrives, the process checks that it is a valid HTTP request, and if it can parse it, it sends back an HTTP response.

HTTP frameworks like FastAPI hide these details, so you rarely need to look at what happens underneath. In this tutorial we explore what a standard request looks like, send a raw one written by hand, and then send a few modified versions of it. We will also look at the structure of a raw response.

Let's begin with what a raw HTTP request and response look like:

::image-box
---
:src: ./__static__/http-message-anatomy.svg
:alt: HTTP message structure
---
HTTP request and response structure (source: MDN)
::

Both Requests and Responses follow a very simple structure.

The first line of a request holds the method, the path, and the HTTP version. The request headers follow, one per line. The body, if there is one, comes after a blank line.

The first line of a response holds the HTTP version, the status code, and a short text that describes the status (such as `OK`). The response headers follow, one per line. The body, if there is one, comes after a blank line.

## Viewing Requests

Let's start by opening a TCP socket with [socat](https://man7.org/linux/man-pages/man1/socat.1.html) and using [curl](https://curl.se/) to send a request to it. Using socat, we can capture the incoming request that curl generates.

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
The socat process is listening on port 8181 and is ready to capture requests.
::

Running this command will start a process in the foreground and by default it does not print anything (up until a request is received, at which point it prints a warning and an error message). It would look like the terminal is hung, but that's how it works. You can add the `-d` flag (up to four times, e.g. `-d -d`) to see more detailed log output. Enabling log output will print further information but that is not required for this tutorial to be completed.

This command opens up a TCP port - `8181` and writes the incoming bytes on that port to a file called `request.txt`. It is by no means an HTTP server, but because it is a TCP port, it will accept HTTP traffic and we can use it to capture raw requests. The socat process accepts any TCP connection and saves whatever bytes arrive, and an HTTP request is just those bytes. Every new request overwrites `request.txt`, so the file always holds only the latest request.

Now on a new terminal tab make a request to that endpoint using curl, and read the request.txt file that socat writes containing raw http request.

```
curl localhost:8181/
```

The curl command prints `curl: (52) Empty reply from server`. This is expected: socat saves the request to the file, but it never sends a response back.

At the same moment, the terminal running socat prints these two messages:

```
W address is opened in read-write mode but only supports write-only
E read(5, ...): Bad file descriptor
```

The socat process copies data in both directions by default, so it also tries to read from `request.txt`. The file is open for writing only, so the read fails and socat closes the connection. That is why curl gets an empty reply right away. Both messages are expected and do not affect the captured request.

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

By investigating the request.txt file and checking its contents we will see:

```http [cat /home/laborant/request.txt]
GET / HTTP/1.1
Host: localhost:8181
User-Agent: curl/8.5.0
Accept: */*

```

It was a simple GET request made at the root document with HTTP/1.1 as the version. It also contains some default headers that curl uses with every request.

## Viewing different examples of requests

Let's make a few other requests to check how the request changes when we change the curl commands.

```bash
curl -X POST localhost:8181
```

Run `cat request.txt` again and notice that the first line now says POST.

```bash
curl -X POST localhost:8181 --data-binary @body.txt
```

Do a `cat request.txt` again.

Look at the `Content-Type` headers as well as the `Content-Length` headers. They mention what type of data is being passed as well as what is the length of it. The body follows the headers after a blank line. Even though `body.txt` holds plain text, curl sends `Content-Type: application/x-www-form-urlencoded` by default when you use `--data-binary`.

```bash
curl -X POST localhost:8181 --json @body.json
```
Look at the `Content-Type` header, which now says `application/json`. It tells the server that the request has a JSON body.

## Viewing Responses

When you started this playground, a Docker container was automatically started and is running at `localhost:9000`. It is a simple Python FastAPI application that I wrote to facilitate this tutorial. You can check its source code [here](https://github.com/gat786/socat-introduction/tree/main/python-app).

We will use this server throughout this tutorial to make requests and view responses. With curl, if you pass the `-i` flag when making a request, it also prints the raw response.

Let's do that for our service.

```bash
curl -i localhost:9000/
```

It prints a response that looks something like this:

```txt [response]
HTTP/1.1 200 OK
date: Mon, 28 Dec 2026 16:14:34 GMT
server: uvicorn
content-length: 65
content-type: text/plain; charset=utf-8

Hello curl/8.5.0 (172.17.0.1:48276)!
You made a GET request to /
```

The structure that you see should be well understandable for you now. It is an HTTP response. The first line holds the version and the status. The lines after it hold the response headers, and the body follows after a blank line.

## Writing requests manually

Now that we have a good idea of what these requests/responses look like, let's write some requests ourselves.

Write a raw GET request by hand, without curl, and save it to a `manual-request.txt` file. The request will be sent to `localhost:9000` server.

Remember the blank line that ends the headers section.

::details-box
---
summary: Click here to see what the request should look like
---

``` [manual-request.txt]
GET / HTTP/1.1
Host: localhost:9000

```
::

::simple-task
---
:tasks: tasks
:name: verify_manual_request
---
#active
Waiting for manual-request.txt to hold a raw GET request...

#completed
The manual-request.txt file holds a raw GET request written by hand.
::

Let's use `socat` again to send a request using this file.

```bash
cat manual-request.txt | socat - TCP:localhost:9000
```

### Writing complex request objects

There's a `/paths` endpoint on the application running at port `9000`. Edit the `manual-request.txt` file to make it a `POST` request to `/paths`, then send it with the same socat command as above.

::remark-box
---
kind: info
---

Only the first line of request will change to `POST` along with path being `/paths` or any path below it. Make sure that you only have one blank line below your headers. Our server determines that the request is received from socat when there is no `User-Agent` header present. You can technically craft a request using curl which is able to get past this check, but do not do that. 😉
::

::details-box
---
summary: Click here to see what the simplest POST request would look like
---

``` [manual-request.txt]
POST /paths HTTP/1.1
Host: localhost:9000

```
::

::simple-task
---
:tasks: tasks
:name: verify_path_request
---
#active
Waiting for a POST request to the /paths endpoint... Only a request sent with socat passes this check.

#completed
A successful POST request to `/paths` endpoint was made.
::

The same endpoint can accept text content as body as well. This last step requires you to send a `ping` message in the request body along with the method being `POST`.

::remark-box
---
kind: info
---

Set `Content-Type: text/plain` and `Content-Length: 5`, with `POST /paths` in the first line. The word `ping` is 4 bytes, and the fifth byte is the newline at the end of the file. If your file has no newline after `ping`, use `Content-Length: 4`.
::

::simple-task
---
:tasks: tasks
:name: verify_body_request
---
#active
Waiting for a POST request with the ping message as body...

#completed
A successful POST request to `/paths` endpoint was made with the body content being `ping`.
::

::details-box
---
summary: Click here to see what the `ping` POST request would look like
---

``` [manual-request.txt]
POST /paths HTTP/1.1
Host: localhost:9000
Content-Type: text/plain
Content-Length: 5

ping
```

The `Content-Length` is 5 because the body is `ping` followed by the newline at the end of the file. Linux and macOS end lines with `\n` (Line Feed), which is 1 byte. Windows ends lines with `\r\n` (Carriage Return and Line Feed), which is 2 bytes. HTTP/1.1 expects `\r\n` after the request line and each header. This server also accepts a bare `\n`, but stricter servers may reject such a request.
::

## Summary

An HTTP request is plain text sent over a TCP connection. You captured what curl sends with socat, read a raw response from a real server, and wrote requests by hand that the server accepted. The method, path, headers, and body that HTTP libraries hide from you are just lines of text in a fixed order.

This tutorial only covered plain HTTP/1.1. HTTPS wraps the same text in a TLS connection, and HTTP/2 replaces the text with a binary format. Both are good topics to explore next.

## References

- [Socat Manual](https://man7.org/linux/man-pages/man1/socat.1.html)
- [HTTP Message Exchange Example](https://www.rfc-editor.org/rfc/rfc9110.html#name-example-message-exchange)
- [HTTP Messages on MDN](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/Messages#anatomy_of_an_http_message)
