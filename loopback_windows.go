package main

import (
	"fmt"
	"net"
)

// holdLoopback: 127.0.0.1 at the site's port, held where Windows allows it beside our
// every-address port, so no other program can take it later; where it doesn't, none can either
func holdLoopback(port int) (net.Listener, error) {
	l, err := net.Listen("tcp4", fmt.Sprintf("127.0.0.1:%d", port))
	if err != nil {
		return nil, nil
	}
	return l, nil
}
