package main

import (
	"fmt"
	"net"
)

// holdLoopback: 127.0.0.1 at the site's port, which macOS lets another program take beside our
// every-address port (with SO_REUSEADDR, as Python's http.server sets), quietly taking every
// connection made to 127.0.0.1: so held, and if it's already taken, hosting says so
func holdLoopback(port int) (net.Listener, error) {
	l, err := net.Listen("tcp4", fmt.Sprintf("127.0.0.1:%d", port))
	if err != nil {
		return nil, fmt.Errorf("another program on this Mac is answering on 127.0.0.1:%d, the viewer site's port, and would take friends' visits (Cloudflare's link reaches the site there): quit it, then press Play again", port)
	}
	return l, nil
}
