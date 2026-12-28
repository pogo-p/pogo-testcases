// want: exits

package main

import (
	"context"
	"net/http"
	"os/signal"
	"syscall"
	"time"
)

type stuck struct{}

func (stuck) Read([]byte) (int, error) { select {} }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := &http.Client{Timeout: time.Second}
	<-ctx.Done()
	c.Get("http://localhost")
}
