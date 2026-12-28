// want: hangs

package main

import (
	"context"
	"net/http"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := &http.Client{Transport: rt{}}
	<-ctx.Done()
	c.Get("http://x")
}

type rt struct{}

func (rt) RoundTrip(*http.Request) (*http.Response, error) { select {} }
