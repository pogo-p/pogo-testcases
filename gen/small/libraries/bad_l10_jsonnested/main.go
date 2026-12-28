// want: hangs

package main

import (
	"context"
	"encoding/json"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	<-ctx.Done()
	_, _ = json.Marshal(struct{ A []m }{[]m{{}}})
}

type m struct{}

func (m) MarshalJSON() ([]byte, error) { select {} }
