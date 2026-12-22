package main

import (
	"fmt"
	"io"
	"net"
	"net/http"
	"strings"
	"testing"
)

// The site's port is held on 127.0.0.1 too, so a program that binds only there (as
// `python3 -m http.server --bind 127.0.0.1` does, with SO_REUSEADDR, as Go's own
// listeners have) can't quietly take the link on this Mac and Cloudflare's tunnel; and
// one that got there first is said, not served around.
func TestLoopbackIsHeld(t *testing.T) {
	port := freePort()
	l, err := takeSitePort(port)
	if err != nil {
		t.Fatal(err)
	}
	if _, ok := l.(*twoPorts); !ok {
		t.Fatalf("the site's port is %T, not held on 127.0.0.1 too", l)
	}
	if stray, err := net.Listen("tcp4", fmt.Sprintf("127.0.0.1:%d", port)); err == nil {
		stray.Close()
		t.Fatal("another listener took 127.0.0.1 at the site's port while it was held")
	}
	l.Close()

	stray, err := net.Listen("tcp4", fmt.Sprintf("127.0.0.1:%d", port))
	if err != nil {
		t.Fatal(err)
	}
	defer stray.Close()
	if l, err := takeSitePort(port); err == nil {
		l.Close()
		t.Fatal("the site's port was taken with another program on 127.0.0.1 there")
	} else if !strings.Contains(err.Error(), "another program") {
		t.Fatalf("it said %q", err)
	}
}

// Both of twoPorts' addresses answer, through serve
func TestLoopbackAnswers(t *testing.T) {
	h := &Host{HTTPPort: freePort(), key: "k", urls: map[string]string{}}
	h.session(nil, nil)
	if err := h.startWeb(); err != nil {
		t.Fatal(err)
	}
	defer h.server.Close()
	for _, at := range []string{"127.0.0.1", "[::1]"} {
		resp, err := http.Get(fmt.Sprintf("http://%s:%d/k/", at, h.HTTPPort))
		if err != nil {
			t.Fatal(at, err)
		}
		b, _ := io.ReadAll(resp.Body)
		resp.Body.Close()
		if resp.StatusCode != 200 || !strings.Contains(string(b), "<html") {
			t.Fatalf("%s answered %d", at, resp.StatusCode)
		}
	}
}
