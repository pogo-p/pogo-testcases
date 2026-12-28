// want: hangs

package main

import (
	"context"
	"net"
	"net/http"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	l, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return
	}
	c := &http.Client{Timeout: 50 * time.Millisecond}
	c.Timeout = 0
	<-ctx.Done()
	_, _ = c.Get("http://" + l.Addr().String())
}
