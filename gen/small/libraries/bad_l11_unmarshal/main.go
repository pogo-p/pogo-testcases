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
	var x m
	<-ctx.Done()
	_ = json.Unmarshal([]byte("1"), &x)
}

type m struct{}

func (*m) UnmarshalJSON([]byte) error { select {} }
