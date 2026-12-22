package main

import "net"

// twoPorts: the site's port on every address, and the same port on 127.0.0.1 held as well.
// On a Mac (and on Windows) another program may listen on 127.0.0.1 at a port this one
// already has on every address, and then whatever connects to 127.0.0.1 reaches it, not
// us: the link on this Mac, and Cloudflare's tunnel, whose origin is 127.0.0.1 (a stray
// `python3 -m http.server 8765 --bind 127.0.0.1` answered every friend with its own 404).
// Holding 127.0.0.1 too means nothing else can take it while we host.
type twoPorts struct {
	net.Listener              // every address: Accept and Addr are its
	loop         net.Listener // 127.0.0.1
}

func (t *twoPorts) Close() error {
	t.loop.Close()
	return t.Listener.Close()
}

// withLoopback: l, and 127.0.0.1 at its port held beside it where this OS needs that (holdLoopback)
func withLoopback(l net.Listener) (net.Listener, error) {
	loop, err := holdLoopback(l.Addr().(*net.TCPAddr).Port)
	if err != nil {
		l.Close()
		return nil, err
	}
	if loop == nil {
		return l, nil
	}
	return &twoPorts{l, loop}, nil
}
