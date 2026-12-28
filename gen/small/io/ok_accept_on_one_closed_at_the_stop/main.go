// want: exits

package main

import (
	"context"
	"net"
	"os/signal"
	"syscall"
)

type stuck struct{}

func (stuck) Read([]byte) (int, error) { select {} }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	l, err := net.Listen("tcp", ":0")
	if err != nil {
		return
	}
	go func() { <-ctx.Done(); l.Close() }()
	for {
		if _, err := l.Accept(); err != nil {
			return
		}
	}
}
