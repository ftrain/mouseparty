//go:build !darwin && !windows

package main

import "net"

// holdLoopback: nothing to hold on Linux, which refuses any other listener on a port we
// listen on for every address (without SO_REUSEPORT on both, which Go doesn't set)
func holdLoopback(int) (net.Listener, error) { return nil, nil }
