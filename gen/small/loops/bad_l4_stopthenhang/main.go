// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	m := map[string]*time.Timer{"a": time.NewTimer(time.Hour)}
	m["b"] = time.NewTimer(time.Hour)
	c := make(chan int)
	<-ctx.Done()
	for _, t := range m {
		t.Stop()
	}
	<-c
}
