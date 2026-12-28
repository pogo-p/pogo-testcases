// want: exits

package main

import (
	"context"
	"net"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	ln, _ := net.Listen("tcp", "127.0.0.1:0")
	go func() { <-ctx.Done(); ln.Close() }()
	for {
		if _, err := ln.Accept(); err != nil {
			return
		}
	}
}
