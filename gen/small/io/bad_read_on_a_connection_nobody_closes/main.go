// want: crashes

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
	c, _ := net.Dial("tcp", ":1")
	<-ctx.Done()
	c.Read(nil)
}
